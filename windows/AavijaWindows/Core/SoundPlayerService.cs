using System;
using System.IO;
using System.Media;
using System.Threading.Tasks;

namespace Aavija.Core;

/// <summary>
/// Plays Aavija's bundled feedback WAV effects on Windows without crashing
/// when audio hardware is unavailable or sounds are muted in Settings.
/// </summary>
public class SoundPlayerService
{
    private readonly Func<bool> _isEnabled;
    private readonly string _soundsDir;

    public SoundPlayerService(Func<bool> isEnabled)
    {
        _isEnabled = isEnabled;
        _soundsDir = Path.Combine(AppContext.BaseDirectory, "Assets", "Sounds");
    }

    public void PlayScreenshot() => Play("capture.wav");
    public void PlayTransferStart() => Play("transfer_start.wav");
    public void PlayTransferComplete() => Play("transfer_complete.wav");
    public void PlayEyesClose() => Play("eyes_close.wav");
    public void PlayEyesOpen() => Play("eyes_open.wav");

    private void Play(string fileName)
    {
        if (!_isEnabled()) return;
        if (!OperatingSystem.IsWindows()) return;

        var fullPath = Path.Combine(_soundsDir, fileName);
        if (!File.Exists(fullPath)) return;

        _ = Task.Run(() =>
        {
            try
            {
                using var player = new SoundPlayer(fullPath);
                player.Play();
            }
            catch { }
        });
    }
}
