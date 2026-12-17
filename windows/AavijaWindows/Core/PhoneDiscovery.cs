using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Zeroconf;

namespace Aavija.Core;

public record PhonePeer(string Id, string Name, string Host, int Port);

public class PhoneDiscovery
{
    // Android advertises this via NsdManager (BonjourAdvertiser.SERVICE_TYPE).
    public const string PhoneServiceType = "_gestureshare._tcp.local.";
    // Android (_gestureshare._tcp) + macOS (_aavija-mac._tcp)
    private static readonly string[] ServiceTypes =
    {
        "_gestureshare._tcp.local.",
        "_gestureshare._tcp.",
        "_aavija-mac._tcp.local.",
        "_aavija-mac._tcp.",
    };

    private readonly object _lock = new();
    private List<PhonePeer> _peers = new();
    private CancellationTokenSource? _loopCts;

    public IReadOnlyList<PhonePeer> Peers
    {
        get { lock (_lock) return _peers.ToList(); }
    }

    public bool IsSearching { get; private set; }
    public event Action? Changed;

    /// <summary>One scan pass (used by the Refresh button).</summary>
    public async Task StartAsync(CancellationToken ct = default)
    {
        IsSearching = true;
        Changed?.Invoke();
        try
        {
            await ScanOnceAsync(ct);
        }
        finally
        {
            IsSearching = false;
            Changed?.Invoke();
        }
    }

    /// <summary>Continuous background scanning so phones appear automatically.</summary>
    public void StartContinuous()
    {
        if (_loopCts is not null) return;
        _loopCts = new CancellationTokenSource();
        var ct = _loopCts.Token;
        _ = Task.Run(async () =>
        {
            while (!ct.IsCancellationRequested)
            {
                try
                {
                    IsSearching = true;
                    Changed?.Invoke();
                    await ScanOnceAsync(ct);
                }
                catch { }
                finally
                {
                    IsSearching = false;
                    Changed?.Invoke();
                }
                try { await Task.Delay(TimeSpan.FromSeconds(4), ct); } catch { break; }
            }
        }, ct);
    }

    private async Task ScanOnceAsync(CancellationToken ct)
    {
        var found = new Dictionary<string, PhonePeer>(StringComparer.OrdinalIgnoreCase);

        foreach (var serviceType in ServiceTypes)
        {
            if (ct.IsCancellationRequested) break;
            try
            {
                IReadOnlyList<IZeroconfHost> results;
                try
                {
                    results = await ZeroconfResolver.ResolveAsync(serviceType, scanTime: TimeSpan.FromSeconds(3), cancellationToken: ct);
                }
                catch
                {
                    results = Array.Empty<IZeroconfHost>();
                }

                foreach (var r in results)
                {
                    var host = r.IPAddress;
                    var addrs = (r.IPAddresses ?? Array.Empty<string>())
                        .Concat(string.IsNullOrWhiteSpace(host) ? Array.Empty<string>() : new[] { host })
                        .Where(a => !string.IsNullOrWhiteSpace(a))
                        .Select(a => a.Trim())
                        .Distinct(StringComparer.OrdinalIgnoreCase)
                        .ToList();

                    foreach (var svc in r.Services.Values)
                    {
                        if (svc.Port <= 9) continue; // skip dummy port 9 advertisements
                        var name = !string.IsNullOrWhiteSpace(r.DisplayName) ? r.DisplayName.Trim()
                            : !string.IsNullOrWhiteSpace(r.Id) ? r.Id.Trim()
                            : (addrs.FirstOrDefault() ?? "Phone");
                        if (name.EndsWith(".local", StringComparison.OrdinalIgnoreCase))
                            name = name[..^".local".Length];
                        // strip service suffix if resolver includes it
                        foreach (var suffix in new[] { "._gestureshare._tcp", "._aavija-mac._tcp" })
                        {
                            var idx = name.IndexOf(suffix, StringComparison.OrdinalIgnoreCase);
                            if (idx > 0) name = name[..idx].TrimEnd('.');
                        }

                        // Pick best address: prefer private IPv4, avoid loopback/link-local.
                        var bestAddr = addrs
                            .OrderByDescending(a => ScoreAddress(a))
                            .FirstOrDefault();
                        if (string.IsNullOrWhiteSpace(bestAddr)) continue;

                        // Stable id by name so saved pairing still matches.
                        var id = name;
                        if (!found.ContainsKey(id) || ScoreAddress(bestAddr) > ScoreAddress(found[id].Host))
                            found[id] = new PhonePeer(id, name, bestAddr, svc.Port);
                    }
                }
            }
            catch { /* try next service type */ }
        }

        // If scan found nothing, keep last-known peers so UI doesn't flicker.
        lock (_lock)
        {
            if (found.Count > 0 || _peers.Count == 0)
            {
                _peers = found.Values
                    .GroupBy(p => $"{p.Host}:{p.Port}", StringComparer.OrdinalIgnoreCase)
                    .Select(g => g.First())
                    .OrderBy(p => p.Name, StringComparer.OrdinalIgnoreCase)
                    .ToList();
            }
        }
    }

    private static int ScoreAddress(string ip)
    {
        if (System.Net.IPAddress.TryParse(ip, out var addr))
        {
            if (addr.AddressFamily == System.Net.Sockets.AddressFamily.InterNetwork)
            {
                var b = addr.GetAddressBytes();
                if (b[0] == 192 && b[1] == 168) return 40;
                if (b[0] == 10) return 39;
                if (b[0] == 172 && b[1] >= 16 && b[1] <= 31) return 38;
                if (b[0] == 169 && b[1] == 254) return 1; // link-local
                if (System.Net.IPAddress.IsLoopback(addr)) return 0;
                return 20;
            }
            if (addr.IsIPv6LinkLocal) return 1;
            if (addr.AddressFamily == System.Net.Sockets.AddressFamily.InterNetworkV6) return 10;
        }
        return 0;
    }

    public void Stop()
    {
        try { _loopCts?.Cancel(); } catch { }
        _loopCts = null;
        IsSearching = false;
        lock (_lock) _peers.Clear();
        Changed?.Invoke();
    }
}
