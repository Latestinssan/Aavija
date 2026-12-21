using System;
using System.IO;
using System.Text.Json;

namespace Aavija.Core;

public enum ScreenshotMode
{
    EntireScreen,
    ActiveApp,
}

public class AppSettings
{
    public string DownloadFolder { get; set; } =
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads", "GestureShare");

    public string ScreenshotFolder { get; set; } =
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyPictures), "Aavija");

    public ScreenshotMode ScreenshotMode { get; set; } = ScreenshotMode.EntireScreen;
    public bool SoundEffectsEnabled { get; set; } = true;
    public bool NotificationsEnabled { get; set; } = true;
    public bool AutoDiscoveryEnabled { get; set; } = true;
    public bool ScreenCaptureEnabled { get; set; } = true;
    public string GestureSensitivity { get; set; } = "Balanced";
    public int MaxFileSizeMb { get; set; } = 200;
    public long MaxFileBytes => MaxFileSizeMb <= 0 ? long.MaxValue : (long)MaxFileSizeMb * 1024L * 1024L;
    public bool ShowFloatingEyeHud { get; set; } = true;
    public bool MinimizeToTrayOnClose { get; set; } = true;
    public bool AutoOpenReceivedImages { get; set; } = false;
    public bool AutoStartGestureMode { get; set; } = false;
    public bool GestureModeFollowsHold { get; set; } = true;
    public bool HasSeenSetupGuide { get; set; } = false;
    public bool CameraPermissionGranted { get; set; } = false;

    /// <summary>Opt-out for pseudonymous usage analytics. No file data is ever collected.</summary>
    public bool UsageAnalyticsEnabled { get; set; } = true;
}

public class AppSettingsStore
{
    private readonly string _path;
    private readonly object _lock = new();

    public AppSettings Settings { get; private set; }

    public AppSettingsStore(string? customPath = null)
    {
        if (!string.IsNullOrWhiteSpace(customPath))
        {
            Directory.CreateDirectory(Path.GetDirectoryName(customPath)!);
            _path = customPath;
        }
        else
        {
            var dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Aavija");
            Directory.CreateDirectory(dir);
            _path = Path.Combine(dir, "settings.json");
        }
        Settings = Load();
        Protocol.MaxFileBytes = Settings.MaxFileBytes;
    }

    private AppSettings Load()
    {
        if (!File.Exists(_path)) return new AppSettings();
        try
        {
            var loaded = JsonSerializer.Deserialize<AppSettings>(File.ReadAllText(_path));
            return loaded ?? new AppSettings();
        }
        catch
        {
            return new AppSettings();
        }
    }

    public void Save()
    {
        Protocol.MaxFileBytes = Settings.MaxFileBytes;
        lock (_lock)
        {
            var json = JsonSerializer.Serialize(Settings, new JsonSerializerOptions { WriteIndented = true });
            File.WriteAllText(_path, json);
        }
    }
}
