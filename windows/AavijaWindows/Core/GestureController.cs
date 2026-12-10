using System;
using System.Linq;
using System.Runtime.InteropServices.WindowsRuntime;
using System.Threading;
using System.Threading.Tasks;
using Windows.Graphics.Imaging;
using Windows.Media.Capture;
using Windows.Media.Capture.Frames;
using Windows.Media.MediaProperties;

namespace Aavija.Core;

/// <summary>
/// Native Windows camera gesture detector (no Python / no extra dependencies).
/// Uses Windows MediaFrameReader (WinRT) to read webcam frames and a lightweight
/// skin-mask openness heuristic to detect GRAB (closed fist) / RELEASE (open hand).
/// </summary>
public class GestureController : IDisposable
{
    public event Action<string>? GestureDetected;
    public event Action<string>? StatusChanged;
    public event Action<byte[], int, int>? FrameReady; // BGRA8
    public event Action<string>? LastGestureChanged;

    public string Status { get; private set; } = "Off";
    public bool IsRunning { get; private set; }
    public string? SidecarHint { get; private set; }
    public string LastGesture { get; private set; } = "None";

    private CancellationTokenSource? _cts;
    private MediaCapture? _capture;
    private MediaFrameReader? _reader;

    private int _openFrames;
    private int _closedFrames;
    private string _lastGesture = "NONE";
    private long _lastEmitMs;

    public bool Start()
    {
        Stop();
        _cts = new CancellationTokenSource();
        IsRunning = true;
        Status = "Starting camera…";
        StatusChanged?.Invoke(Status);
        _ = Task.Run(() => RunAsync(_cts.Token));
        return true;
    }

    public void TriggerManualGesture(string kind)
    {
        if (kind is "GRAB" or "RELEASE")
            GestureDetected?.Invoke(kind);
    }

    public void Stop()
    {
        IsRunning = false;
        try { _cts?.Cancel(); } catch { }
        try { _reader?.StopAsync().AsTask().Wait(500); } catch { }
        try { _reader?.Dispose(); } catch { }
        _reader = null;
        try { _capture?.Dispose(); } catch { }
        _capture = null;
        _cts = null;
        Status = "Off";
        StatusChanged?.Invoke(Status);
    }

    private async Task RunAsync(CancellationToken ct)
    {
        try
        {
            _capture = new MediaCapture();
            var settings = new MediaCaptureInitializationSettings
            {
                StreamingCaptureMode = StreamingCaptureMode.Video,
                MemoryPreference = MediaCaptureMemoryPreference.Cpu,
            };
            await _capture.InitializeAsync(settings);

            var frameSource = _capture.FrameSources.Values
                .FirstOrDefault(s => s.Info.SourceKind == MediaFrameSourceKind.Color)
                ?? _capture.FrameSources.Values.FirstOrDefault();

            if (frameSource is null)
            {
                Status = "No camera found. Connect a webcam and try again.";
                SidecarHint = Status;
                StatusChanged?.Invoke(Status);
                return;
            }

            var preferred = frameSource.SupportedFormats
                .OrderByDescending(f => f.VideoFormat.Width)
                .FirstOrDefault(f => string.Equals(f.Subtype, MediaEncodingSubtypes.Bgra8, StringComparison.OrdinalIgnoreCase)
                                  || string.Equals(f.Subtype, MediaEncodingSubtypes.Nv12, StringComparison.OrdinalIgnoreCase))
                ?? frameSource.SupportedFormats.FirstOrDefault();

            if (preferred is not null)
            {
                try { await frameSource.SetFormatAsync(preferred); } catch { }
            }

            string subtype = preferred?.Subtype ?? MediaEncodingSubtypes.Bgra8;
            _reader = await _capture.CreateFrameReaderAsync(frameSource, subtype);
            _reader.FrameArrived += OnFrameArrived;
            var status = await _reader.StartAsync();
            if (status != MediaFrameReaderStartStatus.Success)
            {
                Status = $"Camera could not start ({status}). Check Windows camera privacy settings.";
                SidecarHint = "Settings > Privacy & security > Camera > allow desktop apps.";
                StatusChanged?.Invoke(Status);
                return;
            }

            Status = "Camera Gesture Eye active (native). Open hand = RELEASE, fist = GRAB.";
            SidecarHint = null;
            StatusChanged?.Invoke(Status);

            while (!ct.IsCancellationRequested)
                await Task.Delay(250, ct).ConfigureAwait(false);
        }
        catch (UnauthorizedAccessException)
        {
            Status = "Camera permission denied. Allow camera access in Windows Settings.";
            SidecarHint = "Settings > Privacy & security > Camera > Let desktop apps access your camera.";
            StatusChanged?.Invoke(Status);
        }
        catch (OperationCanceledException) { }
        catch (Exception ex)
        {
            Status = $"Camera unavailable: {ex.Message}";
            SidecarHint = "Check camera privacy settings or close other apps using the camera.";
            StatusChanged?.Invoke(Status);
        }
    }

    private void OnFrameArrived(MediaFrameReader sender, MediaFrameArrivedEventArgs args)
    {
        if (!IsRunning) return;
        using var frame = sender.TryAcquireLatestFrame();
        var vmf = frame?.VideoMediaFrame;
        var sb = vmf?.SoftwareBitmap;
        if (sb is null) return;

        SoftwareBitmap converted = sb;
        bool disposeConverted = false;
        if (sb.BitmapPixelFormat != BitmapPixelFormat.Bgra8 || sb.BitmapAlphaMode != BitmapAlphaMode.Premultiplied)
        {
            converted = SoftwareBitmap.Convert(sb, BitmapPixelFormat.Bgra8, BitmapAlphaMode.Premultiplied);
            disposeConverted = true;
        }

        try
        {
            int w = converted.PixelWidth;
            int h = converted.PixelHeight;
            var buf = new Windows.Storage.Streams.Buffer((uint)(w * h * 4));
            converted.CopyToBuffer(buf);
            var bytes = buf.ToArray();
            // downscale for preview to keep UI light
            try
            {
                int pw = 320;
                int ph = Math.Max(1, (int)(h * (pw / (double)w)));
                var preview = DownscaleBgra(bytes, w, h, pw, ph);
                FrameReady?.Invoke(preview, pw, ph);
            }
            catch { }
            var gesture = DetectGesture(bytes, w, h);
            HandleGesture(gesture);
        }
        catch { }
        finally
        {
            if (disposeConverted) converted.Dispose();
        }
    }

    /// <summary>
    /// Simple real-camera gesture heuristic (no external ML dependency):
    /// detects skin-like pixels, computes mask centroid/spread. A compact dense blob
    /// (fist) vs a spread hand (open palm / RELEASE).
    /// </summary>
    private static string DetectGesture(byte[] bgra, int width, int height)
    {
        int stepX = Math.Max(1, width / 160);
        int stepY = Math.Max(1, height / 120);
        int skin = 0, total = 0;
        int minX = width, maxX = 0, minY = height, maxY = 0;

        for (int y = 0; y < height; y += stepY)
        {
            int row = y * width * 4;
            for (int x = 0; x < width; x += stepX)
            {
                int i = row + x * 4;
                if (i + 2 >= bgra.Length) break;
                byte b = bgra[i]; byte g = bgra[i + 1]; byte r = bgra[i + 2];
                total++;
                if (!IsSkin(r, g, b)) continue;
                skin++;
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (y < minY) minY = y;
                if (y > maxY) maxY = y;
            }
        }

        if (total == 0) return "NONE";
        double skinRatio = (double)skin / total;
        if (skin < 80 || skinRatio < 0.01) return "NONE";

        double bw = Math.Max(1, maxX - minX);
        double bh = Math.Max(1, maxY - minY);
        double bboxArea = bw * bh;
        double fill = skin / (bboxArea / (stepX * stepY)); // how solid the bbox is
        double aspect = bw / bh;

        bool looksOpen = (fill < 0.55 && bboxArea > (width * height * 0.03)) || (aspect > 1.15 && fill < 0.62);
        bool looksClosed = fill > 0.48 && aspect < 1.35;

        if (looksOpen && !looksClosed) return "RELEASE";
        if (looksClosed && !looksOpen) return "GRAB";
        return fill < 0.50 ? "RELEASE" : "GRAB";
    }

    private static bool IsSkin(byte r, byte g, byte b)
    {
        if (r < 45 || g < 25 || b < 15) return false;
        int max = Math.Max(r, Math.Max(g, b));
        int min = Math.Min(r, Math.Min(g, b));
        if (max - min < 15) return false;
        if (r <= g || r <= b) return false;
        if (r - g < 10) return false;
        double y = 0.299 * r + 0.587 * g + 0.114 * b;
        double cr = (r - y) * 0.713 + 128;
        double cb = (b - y) * 0.564 + 128;
        return cr >= 133 && cr <= 180 && cb >= 77 && cb <= 127;
    }

    private void HandleGesture(string gesture)
    {
        if (gesture == "NONE")
        {
            _openFrames = 0; _closedFrames = 0;
            return;
        }
        if (gesture == "RELEASE") { _openFrames++; _closedFrames = 0; }
        else if (gesture == "GRAB") { _closedFrames++; _openFrames = 0; }

        const int needed = 4;
        string? emit = null;
        if (_openFrames >= needed && _lastGesture != "RELEASE") emit = "RELEASE";
        if (_closedFrames >= needed && _lastGesture != "GRAB") emit = "GRAB";

        if (emit is null) return;
        var now = Environment.TickCount64;
        if (now - _lastEmitMs < 700) return;
        _lastEmitMs = now;
        _lastGesture = emit;
        _openFrames = 0; _closedFrames = 0;
        LastGesture = emit == "GRAB" ? "GRAB ✊" : "RELEASE 🖐";
        LastGestureChanged?.Invoke(LastGesture);
        GestureDetected?.Invoke(emit);
    }

    private static byte[] DownscaleBgra(byte[] src, int sw, int sh, int dw, int dh)
    {
        var dst = new byte[dw * dh * 4];
        for (int y = 0; y < dh; y++)
        {
            int sy = Math.Min(sh - 1, y * sh / dh);
            for (int x = 0; x < dw; x++)
            {
                int sx = Math.Min(sw - 1, x * sw / dw);
                int si = (sy * sw + sx) * 4;
                int di = (y * dw + x) * 4;
                dst[di] = src[si];
                dst[di + 1] = src[si + 1];
                dst[di + 2] = src[si + 2];
                dst[di + 3] = 255;
            }
        }
        return dst;
    }

    public void Dispose() => Stop();
}
