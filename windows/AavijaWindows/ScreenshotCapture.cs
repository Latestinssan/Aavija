using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

namespace Aavija;

public record CaptureResult(string FilePath, string Description, long SizeBytes);

public static class ScreenshotCapture
{
    private const int SM_XVIRTUALSCREEN = 76;
    private const int SM_YVIRTUALSCREEN = 77;
    private const int SM_CXVIRTUALSCREEN = 78;
    private const int SM_CYVIRTUALSCREEN = 79;
    private const uint PW_RENDERFULLCONTENT = 0x00000002;

    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll")]
    private static extern bool PrintWindow(IntPtr hwnd, IntPtr hdcBlt, uint nFlags);

    [DllImport("user32.dll")]
    private static extern int GetSystemMetrics(int nIndex);

    [StructLayout(LayoutKind.Sequential)]
    private struct RECT
    {
        public int Left, Top, Right, Bottom;
    }

    public static CaptureResult CaptureScreen(string? outputDir = null)
    {
        int x = GetSystemMetrics(SM_XVIRTUALSCREEN);
        int y = GetSystemMetrics(SM_YVIRTUALSCREEN);
        int width = Math.Max(1, GetSystemMetrics(SM_CXVIRTUALSCREEN));
        int height = Math.Max(1, GetSystemMetrics(SM_CYVIRTUALSCREEN));

        using var bitmap = new Bitmap(width, height, PixelFormat.Format32bppArgb);
        using var graphics = Graphics.FromImage(bitmap);
        graphics.CopyFromScreen(x, y, 0, 0, new Size(width, height), CopyPixelOperation.SourceCopy);
        var path = Save(bitmap, "Aavija-Screen", outputDir);
        return new CaptureResult(path, $"Full Screen ({width}×{height})", new FileInfo(path).Length);
    }

    public static CaptureResult CaptureActiveWindow(string? outputDir = null)
    {
        IntPtr hwnd = GetForegroundWindow();
        if (hwnd == IntPtr.Zero)
            throw new InvalidOperationException("No foreground window is available.");

        if (!GetWindowRect(hwnd, out RECT rect))
            throw new InvalidOperationException("Could not read the foreground window bounds.");

        var titleBuilder = new StringBuilder(256);
        _ = GetWindowText(hwnd, titleBuilder, titleBuilder.Capacity);
        var title = titleBuilder.ToString().Trim();
        if (string.IsNullOrWhiteSpace(title)) title = "Active Window";

        int width = Math.Max(1, rect.Right - rect.Left);
        int height = Math.Max(1, rect.Bottom - rect.Top);

        using var bitmap = new Bitmap(width, height, PixelFormat.Format32bppArgb);
        using var graphics = Graphics.FromImage(bitmap);
        IntPtr hdc = graphics.GetHdc();
        try
        {
            if (!PrintWindow(hwnd, hdc, PW_RENDERFULLCONTENT))
            {
                graphics.ReleaseHdc(hdc);
                hdc = IntPtr.Zero;
                graphics.CopyFromScreen(rect.Left, rect.Top, 0, 0, new Size(width, height), CopyPixelOperation.SourceCopy);
            }
        }
        finally
        {
            if (hdc != IntPtr.Zero)
                graphics.ReleaseHdc(hdc);
        }

        var path = Save(bitmap, "Aavija-Window", outputDir);
        return new CaptureResult(path, $"{title} ({width}×{height})", new FileInfo(path).Length);
    }

    private static string Save(Bitmap bitmap, string prefix, string? outputDir)
    {
        string dir = string.IsNullOrWhiteSpace(outputDir)
            ? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyPictures), "Aavija")
            : outputDir;
        Directory.CreateDirectory(dir);
        string name = $"{prefix}-{DateTime.Now:yyyy-MM-dd-HHmmss-fff}.png";
        string path = Path.Combine(dir, name);
        bitmap.Save(path, ImageFormat.Png);
        return path;
    }
}
