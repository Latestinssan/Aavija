using System;
using System.Windows;
using System.Windows.Media;
using System.Windows.Threading;

namespace Aavija;

public enum GestureHudPhase
{
    Open,
    Closed,
    Capturing,
    Sharing,
    Success,
    Failure,
}

public partial class FloatingHudWindow : Window
{
    private readonly DispatcherTimer _hideTimer;

    public FloatingHudWindow()
    {
        InitializeComponent();
        _hideTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2.6) };
        _hideTimer.Tick += (_, _) =>
        {
            _hideTimer.Stop();
            Hide();
        };
    }

    public void ShowPhase(GestureHudPhase phase, string title, string detail, bool autoHide = true)
    {
        _hideTimer.Stop();
        HudPhaseText.Text = title;
        HudDetailText.Text = detail;

        var accent = phase switch
        {
            GestureHudPhase.Closed => System.Windows.Media.Color.FromRgb(0xF5, 0x9E, 0x0B),
            GestureHudPhase.Capturing => System.Windows.Media.Color.FromRgb(0x38, 0xBD, 0xF8),
            GestureHudPhase.Sharing => System.Windows.Media.Color.FromRgb(0x7C, 0x4D, 0xFF),
            GestureHudPhase.Success => System.Windows.Media.Color.FromRgb(0x10, 0xB9, 0x81),
            GestureHudPhase.Failure => System.Windows.Media.Color.FromRgb(0xEF, 0x44, 0x44),
            _ => System.Windows.Media.Color.FromRgb(0x00, 0xE5, 0xFF),
        };

        var brush = new SolidColorBrush(accent);
        EyeRing.BorderBrush = brush;
        OpenEyeOuter.Stroke = brush;
        OpenEyePupil.Fill = brush;

        bool isClosed = phase == GestureHudPhase.Closed;
        OpenEyeOuter.Visibility = isClosed ? Visibility.Collapsed : Visibility.Visible;
        OpenEyePupil.Visibility = isClosed ? Visibility.Collapsed : Visibility.Visible;
        ClosedEyeLid.Visibility = isClosed ? Visibility.Visible : Visibility.Collapsed;

        PositionTopCenter();
        if (!IsVisible) Show();
        if (autoHide) _hideTimer.Start();
    }

    private void PositionTopCenter()
    {
        var area = SystemParameters.WorkArea;
        Left = area.Left + (area.Width - Width) / 2.0;
        Top = area.Top + 14;
    }
}
