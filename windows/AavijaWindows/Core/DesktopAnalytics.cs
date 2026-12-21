using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Threading;

namespace Aavija.Core;

/// <summary>
/// Minimal GA4 Measurement Protocol analytics for the Windows desktop app.
/// Privacy: never sends filenames, paths, contents, contacts, emails, account IDs,
/// SSIDs, or precise location. Local config is optional; placeholder/missing config no-ops.
/// </summary>
public static class DesktopAnalytics
{
    private const int MaxQueue = 500;
    private const int MaxKeyLength = 40;
    private const int MaxValueLength = 100;
    private static readonly object Gate = new();
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(8) };
    private static readonly string StorageDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Aavija");
    private static readonly string QueuePath = Path.Combine(StorageDir, "analytics_queue.json");
    private static readonly string ConfigPath = Path.Combine(AppContext.BaseDirectory, "AnalyticsConfig.local.json");

    private static AnalyticsConfig? _config;
    private static bool _initialized;
    private static bool _enabled = true;
    private static string _clientId = "";
    private static readonly List<QueuedEvent> _queue = new();
    private static DispatcherTimer? _flushTimer;
    private static bool _appOpenSent;
    private static bool _sessionActive;
    private static string _sessionId = "";
    private static DateTimeOffset _sessionStartedAt;
    private static long _activeMsAccumulated;
    private static long _activeSegmentStartedMs;
    private static bool _sessionHadSuccessfulTransfer;
    private static string _sessionInternetState = "unknown";
    private static int _flushInFlight;

    private sealed class AnalyticsConfig
    {
        [JsonPropertyName("measurementId")] public string? MeasurementId { get; set; }
        /// <summary>Firebase app ID for Firebase-backed properties; preferred when set.</summary>
        [JsonPropertyName("firebaseAppId")] public string? FirebaseAppId { get; set; }
        [JsonPropertyName("apiSecret")] public string? ApiSecret { get; set; }
        [JsonPropertyName("debugMode")] public bool? DebugMode { get; set; }
    }

    private sealed class QueueState
    {
        [JsonPropertyName("clientId")] public string? ClientId { get; set; }
        [JsonPropertyName("queue")] public List<QueuedEvent>? Queue { get; set; }
    }

    private sealed class QueuedEvent
    {
        [JsonPropertyName("name")] public string Name { get; set; } = "";
        [JsonPropertyName("params")] public Dictionary<string, object> Params { get; set; } = new();
    }

    public sealed class TransferToken
    {
        internal string EventId { get; init; } = "";
        internal string TransferId { get; init; } = "";
        internal string Direction { get; init; } = "unknown";
        internal string SourcePlatform { get; init; } = "unknown";
        internal string DestinationPlatform { get; init; } = "unknown";
        internal string FileCategory { get; init; } = "other";
        internal string FileSizeBucket { get; init; } = "unknown";
        internal long StartedMs { get; init; }
    }

    public static void Initialize(bool usageAnalyticsEnabled)
    {
        lock (Gate)
        {
            if (_initialized) return;
            _initialized = true;
            _enabled = usageAnalyticsEnabled;
            Directory.CreateDirectory(StorageDir);
            _config = LoadConfig();
            LoadQueueState();
            if (!_enabled)
            {
                _queue.Clear();
                SaveQueueState();
            }
        }

        if (IsConfiguredAndEnabled())
        {
            StartFlushTimer();
            _ = FlushAsync();
        }
    }

    public static void SetEnabled(bool enabled)
    {
        bool shouldFlush = false;
        lock (Gate)
        {
            _enabled = enabled;
            if (!_enabled)
            {
                _queue.Clear();
                SaveQueueState();
                StopFlushTimer_NoLock();
            }
            else if (_initialized && IsConfiguredAndEnabled_NoLock())
            {
                shouldFlush = true;
            }
        }
        if (enabled && shouldFlush)
        {
            StartFlushTimer();
            _ = FlushAsync();
        }
    }

    public static void RecordAppOpen(string launchType)
    {
        if (!IsConfiguredAndEnabled()) return;
        lock (Gate)
        {
            if (_appOpenSent) return;
            _appOpenSent = true;
        }
        Enqueue("aavija_app_open", new Dictionary<string, object?>
        {
            ["launch_type"] = NormalizeEnum(launchType),
            ["internet_available"] = InternetAvailable(),
            ["local_wifi_available"] = LocalWifiAvailable(),
        });
        _ = FlushAsync();
    }

    public static void SessionStarted(string? launchType = null)
    {
        if (!IsConfiguredAndEnabled()) return;
        lock (Gate)
        {
            if (_sessionActive) return;
            _sessionActive = true;
            _sessionId = DateTimeOffset.UtcNow.ToUnixTimeSeconds().ToString();
            _sessionStartedAt = DateTimeOffset.UtcNow;
            _activeMsAccumulated = 0;
            _activeSegmentStartedMs = 0;
            _sessionHadSuccessfulTransfer = false;
            _sessionInternetState = InternetAvailable() == "true" ? "available" : "unavailable";
        }
        Enqueue("aavija_session_started", new Dictionary<string, object?>
        {
            ["launch_type"] = NormalizeEnum(launchType ?? "unknown"),
            ["internet_available"] = InternetAvailable(),
            ["local_wifi_available"] = LocalWifiAvailable(),
        });
        // Session start counts as foreground start when window is active.
        NotifyForegroundActive(IsForegroundActive());
        _ = FlushAsync();
    }

    public static void NotifyForegroundActive(bool isActive)
    {
        if (!IsConfiguredAndEnabled()) return;
        lock (Gate)
        {
            if (!_sessionActive) return;
            var now = Environment.TickCount64;
            if (isActive)
            {
                if (_activeSegmentStartedMs == 0) _activeSegmentStartedMs = now;
            }
            else
            {
                if (_activeSegmentStartedMs != 0)
                {
                    _activeMsAccumulated += Math.Max(0, now - _activeSegmentStartedMs);
                    _activeSegmentStartedMs = 0;
                }
            }
        }
    }

    public static void SessionEnded(string reason)
    {
        if (!IsConfiguredAndEnabled())
        {
            ResetSessionState();
            return;
        }

        long activeSeconds;
        bool hadSuccess;
        string internetState;
        bool shouldSend;
        lock (Gate)
        {
            if (!_sessionActive) return;
            shouldSend = true;
            NotifyForegroundActive_NoLock(false);
            activeSeconds = Math.Max(0, _activeMsAccumulated / 1000);
            hadSuccess = _sessionHadSuccessfulTransfer;
            internetState = _sessionInternetState;
            _sessionActive = false;
            _sessionId = "";
            _activeSegmentStartedMs = 0;
            _activeMsAccumulated = 0;
        }

        if (shouldSend)
        {
            Enqueue("aavija_session_ended", new Dictionary<string, object?>
            {
                // Measurement Protocol needs engagement time to attribute
                // active time; this is foreground time only.
                ["engagement_time_msec"] = activeSeconds * 1000,
                ["session_end_reason"] = NormalizeEnum(reason),
                ["session_duration_seconds"] = activeSeconds,
                ["session_duration_bucket"] = DurationBucketSeconds(activeSeconds),
                ["had_successful_transfer"] = hadSuccess ? "true" : "false",
                ["session_internet_state"] = NormalizeEnum(internetState),
                ["primarily_offline"] = internetState == "unavailable" ? "true" : "false",
                ["internet_available"] = InternetAvailable(),
                ["local_wifi_available"] = LocalWifiAvailable(),
            });
            _ = FlushAsync();
        }
    }

    public static TransferToken? TransferStarted(string direction, string? sourcePlatform, string? destinationPlatform, string? fileNameOrPath, long sizeBytes)
    {
        if (!IsConfiguredAndEnabled()) return null;
        // Peer platform may be unknown during early discovery; default to Android (current phone platform) per product context.
        var src = NormalizePlatform(sourcePlatform, direction == "received" ? "android" : "windows");
        var dst = NormalizePlatform(destinationPlatform, direction == "sent" ? "android" : "windows");
        var token = new TransferToken
        {
            EventId = Guid.NewGuid().ToString("N"),
            TransferId = Guid.NewGuid().ToString("N"),
            Direction = NormalizeEnum(direction),
            SourcePlatform = src,
            DestinationPlatform = dst,
            FileCategory = FileCategoryFromName(fileNameOrPath),
            FileSizeBucket = FileSizeBucket(sizeBytes),
            StartedMs = Environment.TickCount64,
        };

        Enqueue("aavija_transfer_started", new Dictionary<string, object?>
        {
            ["event_id"] = token.EventId,
            ["transfer_id"] = token.TransferId,
            ["transfer_direction"] = token.Direction,
            ["source_platform"] = token.SourcePlatform,
            ["destination_platform"] = token.DestinationPlatform,
            ["file_category"] = token.FileCategory,
            ["file_size_bucket"] = token.FileSizeBucket,
            ["transfer_method"] = "local_wifi_tls",
            ["internet_available"] = InternetAvailable(),
            ["local_wifi_available"] = LocalWifiAvailable(),
        });
        _ = FlushAsync();
        return token;
    }

    public static void TransferSucceeded(TransferToken? token, string? confirmation = null)
    {
        if (token is null || !IsConfiguredAndEnabled()) return;
        lock (Gate) { _sessionHadSuccessfulTransfer = true; }
        Enqueue("aavija_transfer_success", new Dictionary<string, object?>
        {
            ["event_id"] = token.EventId,
            ["transfer_id"] = token.TransferId,
            ["transfer_direction"] = token.Direction,
            ["source_platform"] = token.SourcePlatform,
            ["destination_platform"] = token.DestinationPlatform,
            ["file_category"] = token.FileCategory,
            ["file_size_bucket"] = token.FileSizeBucket,
            ["transfer_duration_bucket"] = DurationBucketMs(Environment.TickCount64 - token.StartedMs),
            ["transfer_method"] = "local_wifi_tls",
            ["confirmation"] = NormalizeEnum(confirmation ?? "hash_verified"),
            ["internet_available"] = InternetAvailable(),
            ["local_wifi_available"] = LocalWifiAvailable(),
        });
        _ = FlushAsync();
    }

    public static void TransferFailed(TransferToken? token)
    {
        if (token is null || !IsConfiguredAndEnabled()) return;
        Enqueue("aavija_transfer_failed", new Dictionary<string, object?>
        {
            ["event_id"] = token.EventId,
            ["transfer_id"] = token.TransferId,
            ["transfer_direction"] = token.Direction,
            ["source_platform"] = token.SourcePlatform,
            ["destination_platform"] = token.DestinationPlatform,
            ["file_category"] = token.FileCategory,
            ["file_size_bucket"] = token.FileSizeBucket,
            ["transfer_duration_bucket"] = DurationBucketMs(Environment.TickCount64 - token.StartedMs),
            ["transfer_method"] = "local_wifi_tls",
            ["internet_available"] = InternetAvailable(),
            ["local_wifi_available"] = LocalWifiAvailable(),
        });
        _ = FlushAsync();
    }

    public static void TransferCancelled(TransferToken? token)
    {
        if (token is null || !IsConfiguredAndEnabled()) return;
        Enqueue("aavija_transfer_cancelled", new Dictionary<string, object?>
        {
            ["event_id"] = token.EventId,
            ["transfer_id"] = token.TransferId,
            ["transfer_direction"] = token.Direction,
            ["source_platform"] = token.SourcePlatform,
            ["destination_platform"] = token.DestinationPlatform,
            ["file_category"] = token.FileCategory,
            ["file_size_bucket"] = token.FileSizeBucket,
            ["transfer_duration_bucket"] = DurationBucketMs(Environment.TickCount64 - token.StartedMs),
            ["transfer_method"] = "local_wifi_tls",
            ["internet_available"] = InternetAvailable(),
            ["local_wifi_available"] = LocalWifiAvailable(),
        });
        _ = FlushAsync();
    }

    public static Task FlushAsync() => FlushInternalAsync();

    private static async Task FlushInternalAsync()
    {
        if (!IsConfiguredAndEnabled()) return;
        if (Interlocked.CompareExchange(ref _flushInFlight, 1, 0) != 0) return;
        try
        {
            while (true)
            {
                QueuedEvent? next;
                string clientId;
                AnalyticsConfig config;
                lock (Gate)
                {
                    if (!_enabled || _config is null || !ConfigIsValid(_config) || _queue.Count == 0) return;
                    next = _queue[0];
                    clientId = _clientId;
                    config = _config;
                }

                bool sent = await PostEventAsync(config, clientId, next).ConfigureAwait(false);
                if (!sent) return;

                lock (Gate)
                {
                    if (_queue.Count > 0 && ReferenceEquals(_queue[0], next))
                        _queue.RemoveAt(0);
                    else
                        _queue.RemoveAll(e => string.Equals(e.Params.TryGetValue("event_id", out var id) ? id?.ToString() : null,
                            next.Params.TryGetValue("event_id", out var id2) ? id2?.ToString() : null, StringComparison.Ordinal));
                    SaveQueueState();
                    if (_queue.Count == 0) return;
                }
            }
        }
        catch
        {
            // Never throw into UI/transfer paths.
        }
        finally
        {
            Interlocked.Exchange(ref _flushInFlight, 0);
        }
    }

    private static async Task<bool> PostEventAsync(AnalyticsConfig config, string clientId, QueuedEvent evt)
    {
        try
        {
            var appParam = IsRealValue(config.FirebaseAppId)
                ? $"firebase_app_id={Uri.EscapeDataString(config.FirebaseAppId!)}"
                : $"measurement_id={Uri.EscapeDataString(config.MeasurementId!)}";
            var url = $"https://www.google-analytics.com/mp/collect?{appParam}&api_secret={Uri.EscapeDataString(config.ApiSecret!)}";
            var payload = new
            {
                client_id = clientId,
                events = new[]
                {
                    new { name = evt.Name, @params = evt.Params }
                }
            };
            var json = JsonSerializer.Serialize(payload);
            using var content = new StringContent(json, Encoding.UTF8, "application/json");
            using var resp = await Http.PostAsync(url, content).ConfigureAwait(false);
            return resp.IsSuccessStatusCode; // remove only on 2xx
        }
        catch
        {
            return false;
        }
    }

    private static void Enqueue(string name, Dictionary<string, object?> rawParams)
    {
        try
        {
            lock (Gate)
            {
                if (!_enabled || _config is null || !ConfigIsValid(_config)) return;
                var withContext = new Dictionary<string, object?>(rawParams)
                {
                    // `platform` is a reserved GA4 parameter; this custom
                    // dimension is what the stats report groups by.
                    ["app_platform"] = "windows",
                };
                if (!string.IsNullOrEmpty(_sessionId)) withContext["session_id"] = _sessionId;
                if (_config.DebugMode == true) withContext["debug_mode"] = "1";
                var evt = new QueuedEvent
                {
                    Name = SanitizeName(name),
                    Params = BuildParams(withContext)
                };
                if (!evt.Params.ContainsKey("event_id"))
                    evt.Params["event_id"] = Guid.NewGuid().ToString("N");
                _queue.Add(evt);
                if (_queue.Count > MaxQueue)
                    _queue.RemoveRange(0, _queue.Count - MaxQueue);
                SaveQueueState();
            }
        }
        catch
        {
            // no-op
        }
    }

    private static Dictionary<string, object> BuildParams(Dictionary<string, object?> raw)
    {
        var p = new Dictionary<string, object>(StringComparer.Ordinal)
        {
            ["app_version"] = AppVersion(),
            ["platform"] = "windows",
            ["os_version"] = OsVersion(),
        };
        foreach (var kv in raw)
        {
            if (kv.Value is null) continue;
            var key = SanitizeKey(kv.Key);
            if (string.IsNullOrEmpty(key)) continue;
            p[key] = SanitizeValue(kv.Value);
            if (p.Count >= 25) break; // GA4 event param limit safety
        }
        return p;
    }

    private static string SanitizeName(string name)
    {
        if (string.IsNullOrWhiteSpace(name)) return "unknown_event";
        var chars = name.Trim().ToLowerInvariant().Select(c => char.IsLetterOrDigit(c) || c == '_' ? c : '_').ToArray();
        var cleaned = new string(chars);
        if (cleaned.Length > MaxKeyLength) cleaned = cleaned[..MaxKeyLength];
        return string.IsNullOrEmpty(cleaned) ? "unknown_event" : cleaned;
    }

    private static string SanitizeKey(string key) => SanitizeName(key);

    private static object SanitizeValue(object value)
    {
        switch (value)
        {
            case bool b: return b ? "true" : "false";
            case int or long or short or byte:
                return Convert.ToInt64(value);
            case double d:
                if (double.IsNaN(d) || double.IsInfinity(d)) return "unknown";
                return Math.Round(d, 3);
            case float f:
                if (float.IsNaN(f) || float.IsInfinity(f)) return "unknown";
                return Math.Round(f, 3);
            default:
                var s = value.ToString() ?? "";
                s = s.Replace('\n', ' ').Replace('\r', ' ').Trim();
                if (s.Length > MaxValueLength) s = s[..MaxValueLength];
                return s;
        }
    }

    private static string NormalizeEnum(string? value)
    {
        var s = string.IsNullOrWhiteSpace(value) ? "unknown" : value.Trim().ToLowerInvariant();
        s = new string(s.Select(c => char.IsLetterOrDigit(c) || c == '_' ? c : '_').ToArray());
        return string.IsNullOrEmpty(s) ? "unknown" : (s.Length > MaxValueLength ? s[..MaxValueLength] : s);
    }

    private static string NormalizePlatform(string? platform, string fallback)
    {
        var p = NormalizeEnum(platform);
        return p is "windows" or "android" or "mac" or "linux" or "ios" ? p : fallback;
    }

    private static string FileCategoryFromName(string? nameOrPath)
    {
        var ext = "";
        try { ext = Path.GetExtension(nameOrPath ?? "")?.ToLowerInvariant() ?? ""; } catch { ext = ""; }
        return ext switch
        {
            ".jpg" or ".jpeg" or ".png" or ".gif" or ".webp" or ".bmp" or ".heic" or ".heif" => "photo",
            ".mp4" or ".mov" or ".mkv" or ".avi" or ".webm" or ".m4v" => "video",
            ".pdf" or ".txt" or ".doc" or ".docx" or ".xls" or ".xlsx" or ".ppt" or ".pptx" or ".csv" or ".rtf" => "document",
            _ => "other"
        };
    }

    private static string FileSizeBucket(long bytes)
    {
        if (bytes < 0) return "unknown";
        if (bytes < 1024L * 1024L) return "lt_1mb";
        if (bytes < 10L * 1024L * 1024L) return "1_10mb";
        if (bytes < 100L * 1024L * 1024L) return "10_100mb";
        return "ge_100mb";
    }

    private static string DurationBucketMs(long ms)
    {
        if (ms < 0) return "unknown";
        var sec = ms / 1000.0;
        if (sec < 5) return "lt_5s";
        if (sec < 30) return "5_30s";
        if (sec < 120) return "30_120s";
        return "ge_120s";
    }

    private static string DurationBucketSeconds(long seconds)
    {
        if (seconds < 0) return "unknown";
        if (seconds < 10) return "lt_10s";
        if (seconds < 60) return "10_60s";
        if (seconds < 300) return "1_5m";
        if (seconds < 900) return "5_15m";
        return "ge_15m";
    }

    private static string InternetAvailable() => System.Net.NetworkInformation.NetworkInterface.GetIsNetworkAvailable() ? "true" : "false";

    private static string LocalWifiAvailable()
    {
        try
        {
            return System.Net.NetworkInformation.NetworkInterface.GetAllNetworkInterfaces()
                .Any(n => n.OperationalStatus == System.Net.NetworkInformation.OperationalStatus.Up &&
                          n.NetworkInterfaceType == System.Net.NetworkInformation.NetworkInterfaceType.Wireless80211)
                ? "true" : "false";
        }
        catch { return "unknown"; }
    }

    private static string AppVersion()
    {
        try { return Assembly.GetEntryAssembly()?.GetName().Version?.ToString() ?? "unknown"; }
        catch { return "unknown"; }
    }

    private static string OsVersion()
    {
        try { return Environment.OSVersion.VersionString; } catch { return "windows"; }
    }

    private static bool IsForegroundActive()
    {
        try
        {
            var app = System.Windows.Application.Current;
            var win = app?.MainWindow;
            return win?.IsActive == true;
        }
        catch { return false; }
    }

    private static bool IsConfiguredAndEnabled()
    {
        lock (Gate) return IsConfiguredAndEnabled_NoLock();
    }

    private static bool IsConfiguredAndEnabled_NoLock()
    {
        return _initialized && _enabled && _config is not null && ConfigIsValid(_config);
    }

    private static bool ConfigIsValid(AnalyticsConfig cfg)
    {
        return IsRealValue(cfg.ApiSecret)
            && (IsRealValue(cfg.FirebaseAppId) || IsRealValue(cfg.MeasurementId));
    }

    private static bool IsRealValue(string? value)
    {
        if (string.IsNullOrWhiteSpace(value)) return false;
        var v = value.Trim();
        if (v.Contains("REPLACE", StringComparison.OrdinalIgnoreCase)) return false;
        if (v.Contains("YOUR_", StringComparison.OrdinalIgnoreCase)) return false;
        return true;
    }

    private static AnalyticsConfig? LoadConfig()
    {
        try
        {
            if (!File.Exists(ConfigPath)) return null;
            var json = File.ReadAllText(ConfigPath);
            return JsonSerializer.Deserialize<AnalyticsConfig>(json);
        }
        catch { return null; }
    }

    private static void LoadQueueState()
    {
        try
        {
            if (File.Exists(QueuePath))
            {
                var json = File.ReadAllText(QueuePath);
                var state = JsonSerializer.Deserialize<QueueState>(json);
                if (!string.IsNullOrWhiteSpace(state?.ClientId))
                    _clientId = state!.ClientId!;
                if (state?.Queue is not null)
                {
                    foreach (var evt in state.Queue.Where(e => !string.IsNullOrWhiteSpace(e.Name)))
                    {
                        _queue.Add(evt);
                        if (_queue.Count >= MaxQueue) break;
                    }
                }
            }
        }
        catch
        {
            // Corrupt queue should not break app; start fresh.
            _queue.Clear();
        }

        if (string.IsNullOrWhiteSpace(_clientId))
            _clientId = Guid.NewGuid().ToString("N");
        SaveQueueState();
    }

    private static void SaveQueueState()
    {
        try
        {
            Directory.CreateDirectory(StorageDir);
            var state = new QueueState
            {
                ClientId = _clientId,
                Queue = _queue.Take(MaxQueue).ToList()
            };
            var json = JsonSerializer.Serialize(state);
            var tmp = QueuePath + ".tmp";
            File.WriteAllText(tmp, json);
            File.Move(tmp, QueuePath, overwrite: true);
        }
        catch
        {
            // never block
        }
    }

    private static void StartFlushTimer()
    {
        var dispatcher = System.Windows.Application.Current?.Dispatcher;
        if (dispatcher is null) return;
        dispatcher.Invoke(() =>
        {
            if (_flushTimer is not null) return;
            _flushTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(30) };
            _flushTimer.Tick += (_, _) => _ = FlushAsync();
            _flushTimer.Start();
        });
    }

    private static void StopFlushTimer_NoLock()
    {
        var dispatcher = System.Windows.Application.Current?.Dispatcher;
        if (dispatcher is null) return;
        dispatcher.Invoke(() =>
        {
            if (_flushTimer is null) return;
            _flushTimer.Stop();
            _flushTimer = null;
        });
    }

    private static void ResetSessionState()
    {
        lock (Gate)
        {
            _sessionActive = false;
            _sessionId = "";
            _activeSegmentStartedMs = 0;
            _activeMsAccumulated = 0;
            _sessionHadSuccessfulTransfer = false;
        }
    }

    private static void NotifyForegroundActive_NoLock(bool isActive)
    {
        var now = Environment.TickCount64;
        if (isActive)
        {
            if (_activeSegmentStartedMs == 0) _activeSegmentStartedMs = now;
        }
        else
        {
            if (_activeSegmentStartedMs != 0)
            {
                _activeMsAccumulated += Math.Max(0, now - _activeSegmentStartedMs);
                _activeSegmentStartedMs = 0;
            }
        }
    }
}
