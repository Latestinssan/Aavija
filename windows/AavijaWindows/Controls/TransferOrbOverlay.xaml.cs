using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media.Animation;
using Aavija.Core;

namespace Aavija.Controls;

public partial class TransferOrbOverlay : System.Windows.Controls.UserControl
{
    private Storyboard? _storyboard;

    public TransferOrbOverlay()
    {
        InitializeComponent();
        _storyboard = Resources["OrbSpinStoryboard"] as Storyboard;
    }

    public void ShowTransfer(TransferDirection direction, string fileName, long totalBytes)
    {
        GujaratiTitleText.Text = direction == TransferDirection.Sent ? "જતું છે" : "આવતું છે";
        FileNameText.Text = fileName;
        TransferProgressBar.Value = 0;
        BytesText.Text = totalBytes > 0
            ? $"0 B / {Protocol.FormatBytes(totalBytes)}"
            : "Encrypted TLS tunnel…";

        Visibility = Visibility.Visible;
        _storyboard?.Begin(this, true);
    }

    public void UpdateProgress(long bytesDone, long totalBytes)
    {
        double pct = totalBytes > 0 ? Math.Clamp((double)bytesDone * 100.0 / totalBytes, 0, 100) : 50;
        TransferProgressBar.Value = pct;
        BytesText.Text = $"{Protocol.FormatBytes(bytesDone)} / {Protocol.FormatBytes(totalBytes)}  ({pct:F0}%)";
    }

    public void HideOverlay()
    {
        _storyboard?.Stop(this);
        Visibility = Visibility.Collapsed;
    }
}
