using System;
using System.IO;
using System.Linq;
using System.Net.Security;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Threading;
using System.Threading.Tasks;

namespace Aavija.Core;

public record StagedPayload(string FileName, string? FilePath, byte[]? MemoryBytes, long SizeBytes, bool IsScreenshot);

public class PhoneClient : IDisposable
{
    private readonly PairingStore _store;
    private readonly Func<string> _ourName;
    private readonly Func<string> _downloadFolder;
    private readonly GestureMatcher _matcher = new();
    private readonly GestureReporter _reporter = new(() => Environment.TickCount64);
    private readonly SemaphoreSlim _transferGate = new(1, 1);

    private CancellationTokenSource? _heartbeatCts;
    private CancellationTokenSource? _pollCts;
    private CancellationTokenSource? _pairLoopCts;

    private PhonePeer? _targetPeer;
    private StagedPayload? _staged;
    private bool _gestureModeEnabled;
    private bool _isReachable;

    public PhonePeer? CurrentPeer => _targetPeer;
    public StagedPayload? StagedFile => _staged;
    public bool IsReachable => _isReachable;
    public bool IsGestureModeEnabled => _gestureModeEnabled;
    public bool RemoteGestureGate { get; private set; }

    public event Action<string>? StatusChanged;
    public event Action<string>? GestureDetected;
    public event Action<bool>? ReachabilityChanged;
    public event Action<PhonePeer, string>? AutoPinRequested;
    public event Action<bool, string>? PairingFinished;
    public event Action<StagedPayload?>? StagedFileChanged;
    public event Action? AutoCaptureRequested;
    public event Action<TransferDirection, string, long>? TransferStarted;
    public event Action<string, long, long>? TransferProgress;
    public event Action<TransferRecord>? TransferCompleted;
    public event Action<string, string>? TransferFailed;

    public PhoneClient(PairingStore store, Func<string> ourName, Func<string> downloadFolder)
    {
        _store = store;
        _ourName = ourName;
        _downloadFolder = downloadFolder;
    }

    public void SetTargetPeer(PhonePeer? peer)
    {
        _targetPeer = peer;
    }

    public void SetGestureMode(bool enabled)
    {
        _gestureModeEnabled = enabled;
        if (!enabled)
        {
            _matcher.Reset();
            _reporter.Reset();
        }
    }

    public bool StageFileFromPath(string path, out string? error, bool isScreenshot = false)
    {
        error = null;
        try
        {
            if (!File.Exists(path))
            {
                error = "File does not exist.";
                return false;
            }
            var info = new FileInfo(path);
            if (info.Length > Protocol.MaxFileBytes)
            {
                error = $"File exceeds {Protocol.MaxFileBytes / (1024 * 1024)} MB limit.";
                return false;
            }
            var safeName = Path.GetFileName(path);
            if (!Protocol.IsSafeFilename(safeName))
            {
                error = "Filename contains unsupported characters.";
                return false;
            }

            _staged = new StagedPayload(safeName, path, null, info.Length, isScreenshot);
            StagedFileChanged?.Invoke(_staged);
            StatusChanged?.Invoke($"Holding '{safeName}' ({Protocol.FormatBytes(info.Length)}) — GRAB here, RELEASE on phone within 10s.");
            return true;
        }
        catch (Exception ex)
        {
            error = ex.Message;
            return false;
        }
    }

    public void ClearStagedFile()
    {
        _staged = null;
        StagedFileChanged?.Invoke(null);
    }

    private static async Task<(TcpClient Client, SslStream Stream, string Fingerprint)> ConnectAsync(
        PhonePeer peer,
        CancellationToken ct = default)
    {
        var client = new TcpClient();
        using var timeoutCts = CancellationTokenSource.CreateLinkedTokenSource(ct);
        timeoutCts.CancelAfter(TimeSpan.FromSeconds(8));
        await client.ConnectAsync(peer.Host, peer.Port, timeoutCts.Token);
        var ssl = new SslStream(client.GetStream(), false, (_, _, _, _) => true);
        await ssl.AuthenticateAsClientAsync(peer.Host);
        var cert = new X509Certificate2(ssl.RemoteCertificate!);
        var fp = PairingCrypto.Fingerprint(cert.RawData);
        return (client, ssl, fp);
    }

    /// <summary>
    /// Polls the selected phone every ~1.8s when unpaired so tapping this Windows PC
    /// inside Aavija on Android pops a 6-digit PIN automatically.
    /// </summary>
    public void StartPollingForPair(PhonePeer peer)
    {
        StopPollingForPair();
        _targetPeer = peer;
        if (_store.Find(peer.Id) is not null) return;

        _pollCts = new CancellationTokenSource();
        var ct = _pollCts.Token;
        _ = Task.Run(async () =>
        {
            while (!ct.IsCancellationRequested)
            {
                try
                {
                    if (_store.Find(peer.Id) is not null) break;
                    var (client, stream, _) = await ConnectAsync(peer, ct);
                    using (client) using (stream)
                    {
                        var salt = Protocol.ParseChallengeSalt(await Protocol.ReadLineExactAsync(stream, ct));
                        if (salt is not null)
                        {
                            await Protocol.WriteLineAsync(stream, Protocol.PollMessage(_ourName()), ct);
                            var action = Protocol.ParsePollAction(await Protocol.ReadLineExactAsync(stream, ct));
                            if (action == "pair")
                            {
                                var pin = RandomNumberGenerator.GetInt32(100000, 1000000).ToString();
                                var reqId = Guid.NewGuid().ToString("N")[..8];
                                StatusChanged?.Invoke($"Phone requested pairing! Enter PIN {pin} on {peer.Name}.");
                                AutoPinRequested?.Invoke(peer, pin);
                                _pollCts?.Cancel();
                                StartPairRetryLoop(peer, pin, reqId);
                                break;
                            }
                        }
                    }
                }
                catch (OperationCanceledException) { break; }
                catch { }
                try { await Task.Delay(1800, ct); } catch { break; }
            }
        }, ct);
    }

    public void StopPollingForPair()
    {
        try { _pollCts?.Cancel(); } catch { }
        _pollCts = null;
    }

    public void StopPairRetryLoop()
    {
        try { _pairLoopCts?.Cancel(); } catch { }
        _pairLoopCts = null;
    }

    /// <summary>
    /// Retries PIN verification every 1.6s until paired, locked out, or cancelled.
    /// On Android, untouched PINs return "no pin entered" (0 attempts burned) until Submit is tapped.
    /// </summary>
    public void StartPairRetryLoop(PhonePeer peer, string pin, string requestId)
    {
        StopPairRetryLoop();
        _pairLoopCts = new CancellationTokenSource();
        var ct = _pairLoopCts.Token;

        _ = Task.Run(async () =>
        {
            var deadline = DateTimeOffset.UtcNow.AddMinutes(3);
            while (!ct.IsCancellationRequested && DateTimeOffset.UtcNow < deadline)
            {
                var (ok, token, verdict) = await PairOnceAsync(peer, pin, requestId, ct);
                if (ok && token is not null)
                {
                    PairingFinished?.Invoke(true, $"Paired with {peer.Name}");
                    StartHeartbeat(peer, token);
                    return;
                }
                if (verdict?.IsLocked == true)
                {
                    var secs = Math.Max(1, verdict.RetryAfterMs / 1000);
                    PairingFinished?.Invoke(false, $"Too many wrong attempts — locked for {secs}s.");
                    return;
                }
                if (verdict?.Reason == "wrong pin")
                {
                    StatusChanged?.Invoke("Wrong PIN entered on phone — try submitting again.");
                }
                try { await Task.Delay(1600, ct); } catch { break; }
            }
            if (!ct.IsCancellationRequested)
                PairingFinished?.Invoke(false, "Pairing timed out — click Pair to retry.");
        }, ct);
    }

    public async Task<(bool Ok, string? Token, Protocol.Verdict? Verdict)> PairOnceAsync(
        PhonePeer peer,
        string pin,
        string requestId,
        CancellationToken ct = default)
    {
        try
        {
            var (client, stream, fp) = await ConnectAsync(peer, ct);
            using (client) using (stream)
            {
                var salt = Protocol.ParseChallengeSalt(await Protocol.ReadLineExactAsync(stream, ct));
                if (salt is null) return (false, null, null);
                // Must match Android/Mac: salt + fingerprint string bytes (UTF-8), not hex-decoded.
                var combined = salt.Concat(System.Text.Encoding.UTF8.GetBytes(fp)).ToArray();
                var proof = PairingCrypto.ComputeProof(pin, combined);
                await Protocol.WriteLineAsync(stream, Protocol.PairMessage(_ourName(), PairingCrypto.ToHex(proof), requestId), ct);
                var verdict = Protocol.ParseVerdict(await Protocol.ReadLineExactAsync(stream, ct));
                if (verdict?.IsPaired == true && verdict.TokenHex is not null)
                {
                    _store.Upsert(new PairedPeer(peer.Id, peer.Name, verdict.TokenHex, fp, peer.Host, peer.Port));
                    StatusChanged?.Invoke($"Paired with {peer.Name} ✓");
                    return (true, verdict.TokenHex, verdict);
                }
                return (false, null, verdict);
            }
        }
        catch (Exception ex)
        {
            StatusChanged?.Invoke($"Pairing error: {ex.Message}");
            return (false, null, null);
        }
    }

    public void OnLocalGesture(string kind)
    {
        var k = kind == "GRAB" ? GestureMatcher.Kind.Grab : GestureMatcher.Kind.Release;
        var action = _matcher.OnLocal(k, Environment.TickCount64);
        if (k == GestureMatcher.Kind.Grab)
        {
            _reporter.Record(GestureEventType.Grab);
            if (_staged is null)
            {
                AutoCaptureRequested?.Invoke();
            }
        }
        else
        {
            _reporter.Record(GestureEventType.Release);
        }

        if (_targetPeer is null) return;
        if (action == GestureMatcher.Action.PullFromPeer)
            _ = Task.Run(() => PullFileAsync(_targetPeer, _downloadFolder()));
        else if (action == GestureMatcher.Action.SendToPeer)
            _ = Task.Run(() => PushQueuedAsync(_targetPeer));
    }

    private void HandleRemoteGesture(PhonePeer peer, Protocol.Pong pong)
    {
        RemoteGestureGate = pong.GestureGate;
        if (pong.Gesture is null) return;
        var isNew = _matcher.IsNew(pong.Gesture);
        var action = _matcher.OnRemote(pong.Gesture, Environment.TickCount64);
        if (isNew)
            GestureDetected?.Invoke($"Phone {pong.Gesture.Type.ToUpperInvariant()}");

        if (action == GestureMatcher.Action.PullFromPeer)
            _ = Task.Run(() => PullFileAsync(peer, _downloadFolder()));
        else if (action == GestureMatcher.Action.SendToPeer)
            _ = Task.Run(() => PushQueuedAsync(peer));
    }

    public async Task PushQueuedAsync(PhonePeer peer)
    {
        var staged = _staged;
        if (staged is null)
        {
            StatusChanged?.Invoke("Gesture matched, but no file or screenshot was held.");
            return;
        }
        if (staged.FilePath is not null && File.Exists(staged.FilePath))
        {
            var sent = await PushFileAsync(peer, staged.FilePath);
            if (sent) ClearStagedFile();
        }
        else if (staged.MemoryBytes is not null)
        {
            var sent = await PushBytesAsync(peer, staged.FileName, staged.MemoryBytes);
            if (sent) ClearStagedFile();
        }
    }

    public void StartHeartbeat(PhonePeer peer, string tokenHex)
    {
        StopHeartbeat();
        StopPollingForPair();
        _targetPeer = peer;
        _heartbeatCts = new CancellationTokenSource();
        var ct = _heartbeatCts.Token;

        _ = Task.Run(async () =>
        {
            while (!ct.IsCancellationRequested)
            {
                bool reachableNow = false;
                try
                {
                    var (client, stream, _) = await ConnectAsync(peer, ct);
                    using (client) using (stream)
                    {
                        var salt = Protocol.ParseChallengeSalt(await Protocol.ReadLineExactAsync(stream, ct));
                        if (salt is not null)
                        {
                            await Protocol.WriteLineAsync(stream, Protocol.PingMessage(tokenHex), ct);
                            var pong = Protocol.ParsePong(await Protocol.ReadLineExactAsync(stream, ct));
                            if (pong is not null)
                            {
                                reachableNow = true;
                                HandleRemoteGesture(peer, pong);
                                if (pong.Outgoing > 0 && !pong.GestureGate)
                                {
                                    _ = Task.Run(() => PullFileAsync(peer, _downloadFolder()), ct);
                                }
                            }
                        }
                    }
                }
                catch (OperationCanceledException) { break; }
                catch { reachableNow = false; }

                if (reachableNow != _isReachable)
                {
                    _isReachable = reachableNow;
                    ReachabilityChanged?.Invoke(reachableNow);
                }

                int delayMs = (_gestureModeEnabled || RemoteGestureGate) ? 1500 : 3000;
                try { await Task.Delay(delayMs, ct); } catch { break; }
            }
        }, ct);
    }

    public void StopHeartbeat()
    {
        try { _heartbeatCts?.Cancel(); } catch { }
        _heartbeatCts = null;
        if (_isReachable)
        {
            _isReachable = false;
            ReachabilityChanged?.Invoke(false);
        }
    }

    public Task<bool> PushFileAsync(PhonePeer peer, string filePath) =>
        PushInternalAsync(peer, Path.GetFileName(filePath), filePath, null);

    public Task<bool> PushBytesAsync(PhonePeer peer, string fileName, byte[] bytes) =>
        PushInternalAsync(peer, fileName, null, bytes);

    private async Task<bool> PushInternalAsync(PhonePeer peer, string fileName, string? filePath, byte[]? memoryBytes)
    {
        var saved = _store.Find(peer.Id);
        if (saved is null)
        {
            StatusChanged?.Invoke("Not paired with this phone.");
            return false;
        }
        if (!Protocol.IsSafeFilename(fileName))
        {
            StatusChanged?.Invoke($"Refused unsafe filename: {fileName}");
            return false;
        }

        await _transferGate.WaitAsync();
        try
        {
            long totalSize;
            string sha;
            if (filePath is not null)
            {
                var info = new FileInfo(filePath);
                totalSize = info.Length;
                if (totalSize > Protocol.MaxFileBytes)
                {
                    StatusChanged?.Invoke($"File too large (max {Protocol.MaxFileBytes / (1024 * 1024)} MB).");
                    return false;
                }
                await using var fsHash = File.OpenRead(filePath);
                sha = PairingCrypto.ToHex(await SHA256.HashDataAsync(fsHash));
            }
            else
            {
                totalSize = memoryBytes!.Length;
                if (totalSize > Protocol.MaxFileBytes)
                {
                    StatusChanged?.Invoke($"File too large (max {Protocol.MaxFileBytes / (1024 * 1024)} MB).");
                    return false;
                }
                sha = PairingCrypto.ToHex(SHA256.HashData(memoryBytes));
            }

            TransferStarted?.Invoke(TransferDirection.Sent, fileName, totalSize);
            StatusChanged?.Invoke($"Sending {fileName} ({Protocol.FormatBytes(totalSize)})…");

            var (client, stream, _) = await ConnectAsync(peer);
            using (client) using (stream)
            {
                await Protocol.ReadLineExactAsync(stream); // challenge
                await Protocol.WriteLineAsync(stream, Protocol.AuthMessage(saved.TokenHex));
                var auth = Protocol.ParseVerdict(await Protocol.ReadLineExactAsync(stream));
                if (auth?.IsAuthenticated != true)
                {
                    var reason = auth?.Reason ?? "auth failed";
                    TransferFailed?.Invoke(fileName, reason);
                    StatusChanged?.Invoke($"Send rejected: {reason}");
                    return false;
                }

                await Protocol.WriteLineAsync(stream, Protocol.FileHeaderMessage(fileName, totalSize, sha));

                long sent = 0;
                if (filePath is not null)
                {
                    var buf = new byte[64 * 1024];
                    await using var fs = File.OpenRead(filePath);
                    int n;
                    while ((n = await fs.ReadAsync(buf)) > 0)
                    {
                        await stream.WriteAsync(buf.AsMemory(0, n));
                        sent += n;
                        TransferProgress?.Invoke(fileName, sent, totalSize);
                    }
                }
                else
                {
                    int offset = 0;
                    while (offset < memoryBytes!.Length)
                    {
                        int chunk = Math.Min(64 * 1024, memoryBytes.Length - offset);
                        await stream.WriteAsync(memoryBytes.AsMemory(offset, chunk));
                        offset += chunk;
                        TransferProgress?.Invoke(fileName, offset, totalSize);
                    }
                }
                await stream.FlushAsync();

                var reply = Protocol.ParseVerdict(await Protocol.ReadLineExactAsync(stream));
                if (reply?.Type == "received")
                {
                    var record = new TransferRecord(
                        Guid.NewGuid().ToString("N"),
                        TransferDirection.Sent,
                        fileName,
                        totalSize,
                        peer.Name,
                        filePath ?? "",
                        DateTimeOffset.UtcNow,
                        true);
                    TransferCompleted?.Invoke(record);
                    StatusChanged?.Invoke($"Sent {fileName} ✓");
                    return true;
                }

                var failReason = reply?.Reason ?? "peer rejected file";
                TransferFailed?.Invoke(fileName, failReason);
                StatusChanged?.Invoke($"Send failed: {failReason}");
                return false;
            }
        }
        catch (Exception ex)
        {
            TransferFailed?.Invoke(fileName, ex.Message);
            StatusChanged?.Invoke($"Send error: {ex.Message}");
            return false;
        }
        finally
        {
            _transferGate.Release();
        }
    }

    public async Task<string?> PullFileAsync(PhonePeer peer, string saveDir)
    {
        var saved = _store.Find(peer.Id);
        if (saved is null)
        {
            StatusChanged?.Invoke("Not paired with this phone.");
            return null;
        }

        if (!await _transferGate.WaitAsync(0))
            return null; // avoid overlapping pulls on rapid heartbeats

        string? tempPart = null;
        try
        {
            var (client, stream, _) = await ConnectAsync(peer);
            using (client) using (stream)
            {
                await Protocol.ReadLineExactAsync(stream); // challenge
                await Protocol.WriteLineAsync(stream, Protocol.AuthMessage(saved.TokenHex));
                var auth = Protocol.ParseVerdict(await Protocol.ReadLineExactAsync(stream));
                if (auth?.IsAuthenticated != true)
                {
                    StatusChanged?.Invoke("Auth failed.");
                    return null;
                }

                await Protocol.WriteLineAsync(stream, Protocol.ReceiveRequest());
                var headerLine = await Protocol.ReadLineExactAsync(stream);
                var (header, isIdle, error) = Protocol.ParseIncomingHeader(headerLine);
                if (isIdle)
                {
                    StatusChanged?.Invoke("Nothing queued on the phone.");
                    return null;
                }
                if (header is null)
                {
                    StatusChanged?.Invoke($"Refused incoming file: {error}");
                    return null;
                }

                TransferStarted?.Invoke(TransferDirection.Received, header.Filename, header.Size);
                StatusChanged?.Invoke($"Receiving {header.Filename} ({Protocol.FormatBytes(header.Size)})…");

                Directory.CreateDirectory(saveDir);
                tempPart = Path.Combine(saveDir, $".{Guid.NewGuid():N}.part");
                string gotHash;
                await using (var fs = File.Create(tempPart))
                {
                    gotHash = await Protocol.ReceiveToFileWithSha256Async(
                        stream,
                        fs,
                        header.Size,
                        done => TransferProgress?.Invoke(header.Filename, done, header.Size));
                }

                if (!gotHash.Equals(header.Sha256Hex, StringComparison.OrdinalIgnoreCase))
                {
                    try { File.Delete(tempPart); } catch { }
                    TransferFailed?.Invoke(header.Filename, "SHA-256 mismatch");
                    StatusChanged?.Invoke("Hash mismatch — file discarded.");
                    return null;
                }

                var finalPath = Protocol.EnsureUniquePath(saveDir, header.Filename);
                File.Move(tempPart, finalPath);
                tempPart = null;

                var record = new TransferRecord(
                    Guid.NewGuid().ToString("N"),
                    TransferDirection.Received,
                    Path.GetFileName(finalPath),
                    header.Size,
                    peer.Name,
                    finalPath,
                    DateTimeOffset.UtcNow,
                    true);
                TransferCompleted?.Invoke(record);
                StatusChanged?.Invoke($"Received {Path.GetFileName(finalPath)} ✓");
                return finalPath;
            }
        }
        catch (Exception ex)
        {
            if (tempPart is not null)
            {
                try { File.Delete(tempPart); } catch { }
            }
            TransferFailed?.Invoke("Incoming file", ex.Message);
            StatusChanged?.Invoke($"Receive error: {ex.Message}");
            return null;
        }
        finally
        {
            _transferGate.Release();
        }
    }

    public void Dispose()
    {
        StopHeartbeat();
        StopPollingForPair();
        StopPairRetryLoop();
        _transferGate.Dispose();
    }
}
