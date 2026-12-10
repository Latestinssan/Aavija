using System;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Security;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;

namespace Aavija.Core;

public class DesktopListener : IDisposable
{
    private readonly ListenerStore _store;
    private readonly Func<string> _downloadFolder;
    private readonly X509Certificate2 _cert;
    private readonly string _fingerprint;
    private TcpListener? _listener;
    private CancellationTokenSource? _cts;

    public int Port { get; private set; }
    public bool IsRunning => _listener is not null;

    public event Action<string>? StatusChanged;
    public event Action<TransferRecord>? FileReceived;
    /// <summary>Raised when a phone asks to pair (poll/pair). UI should show the PIN.</summary>
    public event Action<string, string>? PairPinRequested; // (peerName, pin)

    public DesktopListener(ListenerStore store, Func<string>? downloadFolder = null)
    {
        _store = store;
        _downloadFolder = downloadFolder ?? (() =>
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads", "GestureShare"));

        using var rsa = RSA.Create(2048);
        var req = new CertificateRequest(
            "CN=Aavija",
            rsa,
            HashAlgorithmName.SHA256,
            RSASignaturePadding.Pkcs1);
        _cert = req.CreateSelfSigned(DateTimeOffset.UtcNow.AddDays(-1), DateTimeOffset.UtcNow.AddYears(10));
        _fingerprint = PairingCrypto.Fingerprint(_cert.RawData);
    }

    public void Start(int port = 0)
    {
        Stop();
        _cts = new CancellationTokenSource();
        _listener = new TcpListener(IPAddress.Any, port);
        _listener.Start();
        Port = ((IPEndPoint)_listener.LocalEndpoint).Port;
        StatusChanged?.Invoke($"Listener running on port {Port}");
        _ = Task.Run(() => AcceptLoopAsync(_cts.Token));
    }

    public void Stop()
    {
        try { _cts?.Cancel(); } catch { }
        try { _listener?.Stop(); } catch { }
        _listener = null;
        Port = 0;
    }

    private async Task AcceptLoopAsync(CancellationToken ct)
    {
        while (!ct.IsCancellationRequested && _listener is not null)
        {
            try
            {
                var client = await _listener.AcceptTcpClientAsync(ct);
                _ = Task.Run(() => HandleClientAsync(client, ct), ct);
            }
            catch (OperationCanceledException) { break; }
            catch { }
        }
    }

    private async Task HandleClientAsync(TcpClient client, CancellationToken ct)
    {
        using (client)
        {
            try
            {
                var stream = new SslStream(client.GetStream(), false);
                await stream.AuthenticateAsServerAsync(_cert);
                using (stream)
                {
                    var salt = Guid.NewGuid().ToByteArray();
                    await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "challenge", salt = PairingCrypto.ToHex(salt) }), ct);

                    var line = await Protocol.ReadLineExactAsync(stream, ct);
                    if (string.IsNullOrWhiteSpace(line)) return;

                    using var doc = JsonDocument.Parse(line);
                    var type = doc.RootElement.TryGetProperty("type", out var tp) ? tp.GetString() : null;

                    if (type == "poll")
                    {
                        var name = doc.RootElement.TryGetProperty("name", out var n) ? n.GetString() ?? "Phone" : "Phone";
                        // Reuse the active PIN for its TTL so retries don't invalidate it.
                        var (pin, isNew) = _store.GetOrCreatePin(TimeSpan.FromMinutes(2));
                        if (isNew || !_store.HasValidPin)
                            PairPinRequested?.Invoke(name, pin);
                        StatusChanged?.Invoke($"Pair request from {name} — enter PIN on phone.");
                        await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "poll", action = "pair" }), ct);
                        return;
                    }

                    if (type == "pair")
                    {
                        var name = doc.RootElement.TryGetProperty("name", out var n) ? n.GetString() ?? "Peer" : "Peer";
                        var proofHex = doc.RootElement.TryGetProperty("proof", out var p) ? p.GetString() ?? "" : "";
                        if (!_store.HasValidPin)
                        {
                            // No active PIN: generate one and show it, then ask phone to retry.
                            var (newPin, _) = _store.GetOrCreatePin(TimeSpan.FromMinutes(2));
                            PairPinRequested?.Invoke(name, newPin);
                            await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "rejected", reason = "no pin entered" }), ct);
                            return;
                        }
                        var pin = _store.Pin!;
                        byte[] proof;
                        try { proof = PairingCrypto.FromHex(proofHex); }
                        catch
                        {
                            await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "rejected", reason = "proof not hex" }), ct);
                            return;
                        }
                        // Must match Android/Mac: salt + fingerprint string bytes (UTF-8), not hex-decoded.
                        var combinedSalt = salt.Concat(System.Text.Encoding.UTF8.GetBytes(_fingerprint)).ToArray();
                        var expected = PairingCrypto.ComputeProof(pin, combinedSalt);
                        if (!CryptographicOperations.FixedTimeEquals(expected, proof))
                        {
                            await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "rejected", reason = "wrong pin" }), ct);
                            return;
                        }
                        var token = _store.MintToken(name);
                        _store.ClearPin(); // consume PIN after successful pairing
                        await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "paired", token }), ct);
                        StatusChanged?.Invoke($"Paired with {name} ✓");
                        return;
                    }

                    if (type == "auth")
                    {
                        var tokenHex = doc.RootElement.TryGetProperty("token", out var t) ? t.GetString() ?? "" : "";
                        if (!_store.IsPairedToken(tokenHex))
                        {
                            await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "rejected", reason = "unknown token" }), ct);
                            return;
                        }
                        await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "authenticated" }), ct);

                        var next = await Protocol.ReadLineExactAsync(stream, ct);
                        var (header, isIdle, error) = Protocol.ParseIncomingHeader(next);
                        if (isIdle || string.IsNullOrWhiteSpace(next))
                        {
                            await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "idle" }), ct);
                            return;
                        }
                        if (header is null)
                        {
                            await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "failed", reason = error ?? "bad header" }), ct);
                            return;
                        }

                        var dir = _downloadFolder();
                        Directory.CreateDirectory(dir);
                        var partPath = Path.Combine(dir, $".{Guid.NewGuid():N}.part");
                        string gotHash;
                        try
                        {
                            await using (var fs = File.Create(partPath))
                            {
                                gotHash = await Protocol.ReceiveToFileWithSha256Async(stream, fs, header.Size, ct: ct);
                            }
                            if (gotHash.Equals(header.Sha256Hex, StringComparison.OrdinalIgnoreCase))
                            {
                                var finalPath = Protocol.EnsureUniquePath(dir, header.Filename);
                                File.Move(partPath, finalPath);
                                await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "received" }), ct);
                                StatusChanged?.Invoke($"Received {Path.GetFileName(finalPath)} ✓");
                                FileReceived?.Invoke(new TransferRecord(
                                    Guid.NewGuid().ToString("N"),
                                    TransferDirection.Received,
                                    Path.GetFileName(finalPath),
                                    header.Size,
                                    _store.PairedName ?? "LAN Peer",
                                    finalPath,
                                    DateTimeOffset.UtcNow,
                                    true));
                            }
                            else
                            {
                                try { File.Delete(partPath); } catch { }
                                await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "failed", reason = "hash mismatch" }), ct);
                            }
                        }
                        catch
                        {
                            try { File.Delete(partPath); } catch { }
                            throw;
                        }
                        return;
                    }

                    if (type == "ping")
                    {
                        await Protocol.WriteLineAsync(stream, JsonSerializer.Serialize(new { type = "pong", outgoing = 0, gestureGate = false }), ct);
                    }
                }
            }
            catch (Exception ex)
            {
                StatusChanged?.Invoke($"Listener error: {ex.Message}");
            }
        }
    }

    public void Dispose() => Stop();
}
