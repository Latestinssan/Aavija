using System;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Threading;
using System.Threading.Tasks;

namespace Aavija.Core;

/// <summary>
/// Wire protocol helpers and safety validation for Aavija Wi-Fi transfers.
/// </summary>
public static class Protocol
{
    public const string Platform = "windows";
    public static long MaxFileBytes { get; set; } = 200L * 1024 * 1024;
    public const int MaxHeaderLineBytes = 8192;

    public static string PairMessage(string name, string proofHex, string requestId) =>
        new JsonObject
        {
            ["type"] = "pair",
            ["name"] = name,
            ["proof"] = proofHex,
            ["platform"] = Platform,
            ["requestId"] = requestId,
        }.ToJsonString();

    public static string PollMessage(string name) =>
        new JsonObject
        {
            ["type"] = "poll",
            ["name"] = name,
            ["platform"] = Platform,
        }.ToJsonString();

    public static string AuthMessage(string tokenHex) =>
        new JsonObject
        {
            ["type"] = "auth",
            ["token"] = tokenHex,
            ["platform"] = Platform,
        }.ToJsonString();

    public static string PingMessage(string tokenHex) =>
        new JsonObject
        {
            ["type"] = "ping",
            ["token"] = tokenHex,
            ["platform"] = Platform,
        }.ToJsonString();

    public static string ReceiveRequest() =>
        new JsonObject
        {
            ["type"] = "receive",
            ["platform"] = Platform,
        }.ToJsonString();

    public static string CancelMessage(string requestId) =>
        new JsonObject
        {
            ["type"] = "cancel",
            ["requestId"] = requestId,
            ["platform"] = Platform,
        }.ToJsonString();

    public static string FileHeaderMessage(string filename, long size, string sha256Hex) =>
        new JsonObject
        {
            ["type"] = "file",
            ["filename"] = filename,
            ["size"] = size,
            ["sha256"] = sha256Hex,
        }.ToJsonString();

    public static byte[]? ParseChallengeSalt(string? line)
    {
        if (string.IsNullOrWhiteSpace(line)) return null;
        try
        {
            using var doc = JsonDocument.Parse(line);
            if (!doc.RootElement.TryGetProperty("type", out var t) || t.GetString() != "challenge")
                return null;
            if (!doc.RootElement.TryGetProperty("salt", out var s))
                return null;
            var hex = s.GetString();
            if (string.IsNullOrEmpty(hex)) return null;
            return Convert.FromHexString(hex);
        }
        catch { return null; }
    }

    public static string? ParsePollAction(string? line)
    {
        if (string.IsNullOrWhiteSpace(line)) return null;
        try
        {
            using var doc = JsonDocument.Parse(line);
            if (!doc.RootElement.TryGetProperty("type", out var t) || t.GetString() != "poll")
                return null;
            return doc.RootElement.TryGetProperty("action", out var a) ? a.GetString() : null;
        }
        catch { return null; }
    }

    public record Verdict(string Type, string? TokenHex, string? Reason, long RetryAfterMs)
    {
        public bool IsPaired => Type == "paired";
        public bool IsAuthenticated => Type == "authenticated";
        public bool IsLocked => Type == "locked";
    }

    public static Verdict? ParseVerdict(string? line)
    {
        if (string.IsNullOrWhiteSpace(line)) return null;
        try
        {
            using var doc = JsonDocument.Parse(line);
            if (!doc.RootElement.TryGetProperty("type", out var t)) return null;
            var type = t.GetString();
            if (string.IsNullOrEmpty(type)) return null;
            string? token = doc.RootElement.TryGetProperty("token", out var tk) ? tk.GetString() : null;
            string? reason = doc.RootElement.TryGetProperty("reason", out var r) ? r.GetString() : null;
            long retry = doc.RootElement.TryGetProperty("retryAfterMs", out var x) ? x.GetInt64() : 0;
            return new Verdict(type!, string.IsNullOrEmpty(token) ? null : token, string.IsNullOrEmpty(reason) ? null : reason, retry);
        }
        catch { return null; }
    }

    public record Pong(int Outgoing, bool GestureGate, GestureOffer? Gesture);

    public static Pong? ParsePong(string? line)
    {
        if (string.IsNullOrWhiteSpace(line)) return null;
        try
        {
            using var doc = JsonDocument.Parse(line);
            if (!doc.RootElement.TryGetProperty("type", out var t) || t.GetString() != "pong") return null;
            int outgoing = doc.RootElement.TryGetProperty("outgoing", out var o) ? o.GetInt32() : 0;
            bool gate = doc.RootElement.TryGetProperty("gestureGate", out var g) && g.GetBoolean();
            GestureOffer? offer = null;
            if (doc.RootElement.TryGetProperty("gesture", out var gg) && gg.ValueKind == JsonValueKind.String)
            {
                var kind = gg.GetString();
                if (kind == "grab" || kind == "release")
                {
                    long age = doc.RootElement.TryGetProperty("gestureAgeMs", out var a) ? a.GetInt64() : -1;
                    if (age >= 0 && age <= 10000)
                    {
                        long id = doc.RootElement.TryGetProperty("gestureId", out var i) ? i.GetInt64() : 0;
                        offer = new GestureOffer(kind, id, age);
                    }
                }
            }
            return new Pong(outgoing, gate, offer);
        }
        catch { return null; }
    }

    public record IncomingFileHeader(string Filename, long Size, string Sha256Hex);

    /// <summary>
    /// Rejects empty names, path traversal segments, slashes, control chars, and invalid Windows path characters.
    /// </summary>
    public static bool IsSafeFilename(string? name)
    {
        if (string.IsNullOrWhiteSpace(name)) return false;
        if (name == "." || name == ".." || name.Contains("..", StringComparison.Ordinal)) return false;
        if (name.Contains('/') || name.Contains('\\')) return false;
        foreach (char c in name)
        {
            if (c < 0x20 || c == '<' || c == '>' || c == ':' || c == '"' || c == '|' || c == '?' || c == '*')
                return false;
        }
        return name.Length <= 240;
    }

    public static (IncomingFileHeader? Header, bool IsIdle, string? ErrorReason) ParseIncomingHeader(string? line)
    {
        if (string.IsNullOrWhiteSpace(line)) return (null, false, "empty header");
        try
        {
            using var doc = JsonDocument.Parse(line);
            var root = doc.RootElement;
            var type = root.TryGetProperty("type", out var t) ? t.GetString() : null;
            if (type == "idle") return (null, true, null);
            if (type != "file") return (null, false, $"unexpected header type '{type}'");

            var filename = root.TryGetProperty("filename", out var fn) ? fn.GetString() : null;
            if (!IsSafeFilename(filename)) return (null, false, "unsafe filename");

            if (!root.TryGetProperty("size", out var szEl) || !szEl.TryGetInt64(out var size))
                return (null, false, "invalid file size");
            if (size < 0 || size > MaxFileBytes)
                return (null, false, $"file exceeds {MaxFileBytes / (1024 * 1024)} MB cap");

            var sha = root.TryGetProperty("sha256", out var sh) ? sh.GetString() : null;
            if (string.IsNullOrEmpty(sha) || sha.Length != 64)
                return (null, false, "invalid sha256");
            try { _ = Convert.FromHexString(sha); }
            catch { return (null, false, "sha256 not hex"); }

            return (new IncomingFileHeader(filename!, size, sha!), false, null);
        }
        catch
        {
            return (null, false, "malformed header");
        }
    }

    /// <summary>
    /// Reads a UTF-8 newline-delimited JSON header without consuming any bytes past '\n',
    /// preserving stream framing for immediately following binary file payloads.
    /// </summary>
    public static async Task<string?> ReadLineExactAsync(Stream stream, CancellationToken ct = default)
    {
        var ms = new MemoryStream(256);
        var buf = new byte[1];
        while (true)
        {
            int n = await stream.ReadAsync(buf.AsMemory(0, 1), ct);
            if (n == 0)
                return ms.Length == 0 ? null : Encoding.UTF8.GetString(ms.GetBuffer(), 0, (int)ms.Length).TrimEnd('\r');
            if (buf[0] == (byte)'\n')
                return Encoding.UTF8.GetString(ms.GetBuffer(), 0, (int)ms.Length).TrimEnd('\r');
            ms.WriteByte(buf[0]);
            if (ms.Length > MaxHeaderLineBytes)
                return null;
        }
    }

    public static Task WriteLineAsync(Stream stream, string line, CancellationToken ct = default)
    {
        var bytes = Encoding.UTF8.GetBytes(line + "\n");
        return stream.WriteAsync(bytes.AsMemory(), ct).AsTask();
    }

    /// <summary>
    /// Streams an exact byte count to disk using 64 KB chunks while computing SHA-256 incrementally.
    /// </summary>
    public static async Task<string> ReceiveToFileWithSha256Async(
        Stream source,
        Stream destination,
        long totalBytes,
        Action<long>? onProgress = null,
        CancellationToken ct = default)
    {
        using var hasher = IncrementalHash.CreateHash(HashAlgorithmName.SHA256);
        var buffer = new byte[64 * 1024];
        long remaining = totalBytes;
        long received = 0;
        while (remaining > 0)
        {
            int toRead = (int)Math.Min(buffer.Length, remaining);
            int read = await source.ReadAsync(buffer.AsMemory(0, toRead), ct);
            if (read == 0)
                throw new IOException("Unexpected end of stream before payload completed.");
            hasher.AppendData(buffer, 0, read);
            await destination.WriteAsync(buffer.AsMemory(0, read), ct);
            remaining -= read;
            received += read;
            onProgress?.Invoke(received);
        }
        return Convert.ToHexString(hasher.GetHashAndReset()).ToLowerInvariant();
    }

    public static string EnsureUniquePath(string directory, string filename)
    {
        Directory.CreateDirectory(directory);
        var target = Path.Combine(directory, filename);
        if (!File.Exists(target)) return target;

        var stem = Path.GetFileNameWithoutExtension(filename);
        var ext = Path.GetExtension(filename);
        for (int i = 1; i < 10000; i++)
        {
            var candidate = Path.Combine(directory, $"{stem} ({i}){ext}");
            if (!File.Exists(candidate)) return candidate;
        }
        return Path.Combine(directory, $"{stem}-{Guid.NewGuid():N}{ext}");
    }

    public static string FormatBytes(long bytes)
    {
        if (bytes < 1024) return $"{bytes} B";
        if (bytes < 1024 * 1024) return $"{bytes / 1024.0:F1} KB";
        if (bytes < 1024L * 1024 * 1024) return $"{bytes / (1024.0 * 1024.0):F1} MB";
        return $"{bytes / (1024.0 * 1024.0 * 1024.0):F2} GB";
    }
}

public record GestureOffer(string Type, long Id, long AgeMs);
