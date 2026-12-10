using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

namespace Aavija.Core;

/// <summary>
/// Minimal zero-dependency RFC 6762 mDNS responder that advertises this Windows PC
/// as <c>_aavija-win._tcp.local.</c> on multicast 224.0.0.251:5353 so Android phones
/// show it immediately in Aavija's device list.
/// </summary>
public class DesktopAdvertiser : IDisposable
{
    public const string ServiceType = "_aavija-win._tcp.local.";
    private static readonly IPAddress MdnsGroup = IPAddress.Parse("224.0.0.251");
    private const int MdnsPort = 5353;

    private CancellationTokenSource? _cts;
    private UdpClient? _udp;
    private string _instanceName = Environment.MachineName;
    private int _port = 51515;
    private string _id = Environment.MachineName;

    public bool IsAdvertising { get; private set; }
    public event Action<string>? StatusChanged;

    public void Start(string name, int port, string id)
    {
        Stop();
        _instanceName = SanitizeDnsLabel(name);
        _port = port > 0 ? port : 51515;
        _id = string.IsNullOrWhiteSpace(id) ? _instanceName : id;
        _cts = new CancellationTokenSource();

        try
        {
            _udp = new UdpClient();
            _udp.Client.SetSocketOption(SocketOptionLevel.Socket, SocketOptionName.ReuseAddress, true);
            _udp.Client.Bind(new IPEndPoint(IPAddress.Any, MdnsPort));
            _udp.JoinMulticastGroup(MdnsGroup);
            IsAdvertising = true;
            StatusChanged?.Invoke($"Advertising as '{_instanceName}' ({ServiceType})");
            _ = Task.Run(() => AnnounceLoopAsync(_cts.Token));
            _ = Task.Run(() => ListenLoopAsync(_cts.Token));
        }
        catch (Exception ex)
        {
            IsAdvertising = false;
            StatusChanged?.Invoke($"mDNS announce fallback (manual IP available): {ex.Message}");
        }
    }

    public void Stop()
    {
        if (IsAdvertising)
        {
            try { SendGoodbye(); } catch { }
        }
        IsAdvertising = false;
        try { _cts?.Cancel(); } catch { }
        try { _udp?.DropMulticastGroup(MdnsGroup); } catch { }
        try { _udp?.Close(); _udp?.Dispose(); } catch { }
        _udp = null;
    }

    private async Task AnnounceLoopAsync(CancellationToken ct)
    {
        var packet = BuildAnnouncementPacket(ttlSeconds: 120);
        var endpoint = new IPEndPoint(MdnsGroup, MdnsPort);

        // Initial burst per RFC 6762, then periodic refresh.
        int[] delaysMs = { 0, 1000, 2000, 15000 };
        int idx = 0;
        while (!ct.IsCancellationRequested && _udp is not null)
        {
            try
            {
                if (delaysMs[idx] > 0)
                    await Task.Delay(delaysMs[idx], ct);
                if (ct.IsCancellationRequested || _udp is null) break;
                packet = BuildAnnouncementPacket(ttlSeconds: 120);
                await _udp.SendAsync(packet, packet.Length, endpoint);
                if (idx < delaysMs.Length - 1) idx++;
            }
            catch (OperationCanceledException) { break; }
            catch { await Task.Delay(5000, ct); }
        }
    }

    private async Task ListenLoopAsync(CancellationToken ct)
    {
        var endpoint = new IPEndPoint(MdnsGroup, MdnsPort);
        while (!ct.IsCancellationRequested && _udp is not null)
        {
            try
            {
                var result = await _udp.ReceiveAsync(ct);
                if (QueryMentionsUs(result.Buffer))
                {
                    var response = BuildAnnouncementPacket(ttlSeconds: 120);
                    await _udp.SendAsync(response, response.Length, endpoint);
                }
            }
            catch (OperationCanceledException) { break; }
            catch { }
        }
    }

    private void SendGoodbye()
    {
        if (_udp is null) return;
        var packet = BuildAnnouncementPacket(ttlSeconds: 0);
        _udp.Send(packet, packet.Length, new IPEndPoint(MdnsGroup, MdnsPort));
    }

    internal static string SanitizeDnsLabel(string name)
    {
        var cleaned = new string((name ?? "Windows-PC").Trim().Where(c => c >= 32 && c != '.').ToArray());
        if (string.IsNullOrWhiteSpace(cleaned)) cleaned = "Windows-PC";
        return cleaned.Length > 60 ? cleaned[..60] : cleaned;
    }

    private bool QueryMentionsUs(byte[] buffer)
    {
        if (buffer.Length < 12) return false;
        // DNS Flags: bit 15 == 0 means query.
        if ((buffer[2] & 0x80) != 0) return false;
        var text = Encoding.ASCII.GetString(buffer);
        return text.Contains("_aavija-win", StringComparison.OrdinalIgnoreCase)
            || text.Contains("_services", StringComparison.OrdinalIgnoreCase);
    }

    internal byte[] BuildAnnouncementPacket(uint ttlSeconds)
    {
        var hostLabel = SanitizeDnsLabel(Environment.MachineName) + ".local.";
        var fullServiceName = $"{_instanceName}.{ServiceType}";
        var localIps = GetLocalIPv4Addresses();

        using var ms = new MemoryStream();
        void WriteU16(ushort v) { ms.WriteByte((byte)(v >> 8)); ms.WriteByte((byte)(v & 0xFF)); }
        void WriteU32(uint v)
        {
            ms.WriteByte((byte)((v >> 24) & 0xFF));
            ms.WriteByte((byte)((v >> 16) & 0xFF));
            ms.WriteByte((byte)((v >> 8) & 0xFF));
            ms.WriteByte((byte)(v & 0xFF));
        }

        void WriteName(string fqdn)
        {
            foreach (var part in fqdn.TrimEnd('.').Split('.'))
            {
                var bytes = Encoding.UTF8.GetBytes(part);
                if (bytes.Length == 0 || bytes.Length > 63) continue;
                ms.WriteByte((byte)bytes.Length);
                ms.Write(bytes, 0, bytes.Length);
            }
            ms.WriteByte(0);
        }

        byte[] EncodeName(string fqdn)
        {
            using var tmp = new MemoryStream();
            foreach (var part in fqdn.TrimEnd('.').Split('.'))
            {
                var bytes = Encoding.UTF8.GetBytes(part);
                if (bytes.Length == 0 || bytes.Length > 63) continue;
                tmp.WriteByte((byte)bytes.Length);
                tmp.Write(bytes, 0, bytes.Length);
            }
            tmp.WriteByte(0);
            return tmp.ToArray();
        }

        ushort answerCount = (ushort)(3 + localIps.Count);
        // Header: ID=0, Flags=0x8400 (Response + Authoritative)
        WriteU16(0);
        WriteU16(0x8400);
        WriteU16(0);
        WriteU16(answerCount);
        WriteU16(0);
        WriteU16(0);

        // 1. PTR: _aavija-win._tcp.local. -> <instance>._aavija-win._tcp.local.
        var ptrData = EncodeName(fullServiceName);
        WriteName(ServiceType);
        WriteU16(12); // PTR
        WriteU16(1);  // IN
        WriteU32(ttlSeconds);
        WriteU16((ushort)ptrData.Length);
        ms.Write(ptrData, 0, ptrData.Length);

        // 2. SRV: <instance>._aavija-win._tcp.local. -> host:port
        var targetName = EncodeName(hostLabel);
        WriteName(fullServiceName);
        WriteU16(33);     // SRV
        WriteU16(0x8001); // IN + cache flush
        WriteU32(ttlSeconds);
        WriteU16((ushort)(6 + targetName.Length));
        WriteU16(0); // Priority
        WriteU16(0); // Weight
        WriteU16((ushort)_port);
        ms.Write(targetName, 0, targetName.Length);

        // 3. TXT: platform=windows & id=<id>
        var kv1 = Encoding.UTF8.GetBytes("platform=windows");
        var kv2 = Encoding.UTF8.GetBytes($"id={_id}");
        WriteName(fullServiceName);
        WriteU16(16);     // TXT
        WriteU16(0x8001); // IN + cache flush
        WriteU32(ttlSeconds);
        WriteU16((ushort)(1 + kv1.Length + 1 + kv2.Length));
        ms.WriteByte((byte)kv1.Length);
        ms.Write(kv1, 0, kv1.Length);
        ms.WriteByte((byte)kv2.Length);
        ms.Write(kv2, 0, kv2.Length);

        // 4. A record(s)
        foreach (var ip in localIps)
        {
            var addr = ip.GetAddressBytes();
            WriteName(hostLabel);
            WriteU16(1);      // A
            WriteU16(0x8001); // IN + cache flush
            WriteU32(ttlSeconds);
            WriteU16(4);
            ms.Write(addr, 0, 4);
        }

        return ms.ToArray();
    }

    private static List<IPAddress> GetLocalIPv4Addresses()
    {
        var list = new List<IPAddress>();
        try
        {
            foreach (var ni in NetworkInterface.GetAllNetworkInterfaces())
            {
                if (ni.OperationalStatus != OperationalStatus.Up) continue;
                if (ni.NetworkInterfaceType == NetworkInterfaceType.Loopback) continue;
                foreach (var ua in ni.GetIPProperties().UnicastAddresses)
                {
                    if (ua.Address.AddressFamily == AddressFamily.InterNetwork && !IPAddress.IsLoopback(ua.Address))
                        list.Add(ua.Address);
                }
            }
        }
        catch { }
        if (list.Count == 0)
            list.Add(IPAddress.Loopback);
        return list.Take(4).ToList();
    }

    public void Dispose() => Stop();
}
