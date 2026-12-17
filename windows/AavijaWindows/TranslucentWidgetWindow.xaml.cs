using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;
using Aavija.Core;
using MediaBrush = System.Windows.Media.Brush;
using MediaColor = System.Windows.Media.Color;

namespace Aavija;

public partial class TranslucentWidgetWindow : Window
{
    public class WidgetRow
    {
        public string Arrow { get; init; } = "↓";
        public string FileName { get; init; } = "";
        public string PeerName { get; init; } = "";
        public string StatusText { get; init; } = "";
        public MediaBrush BadgeBg { get; init; } = new SolidColorBrush(MediaColor.FromArgb(40, 52, 211, 153));
        public MediaBrush BadgeFg { get; init; } = new SolidColorBrush(MediaColor.FromRgb(0x34, 0xD3, 0x99));
    }

    private readonly Action<List<string>> _onFilesDropped;

    public TranslucentWidgetWindow(Action<List<string>> onFilesDropped)
    {
        InitializeComponent();
        _onFilesDropped = onFilesDropped;

        var area = SystemParameters.WorkArea;
        Left = area.Right - Width - 20;
        Top = area.Top + 20;
    }

    public void Refresh(
        IReadOnlyList<PhonePeer> onlinePeers,
        IReadOnlyList<TransferRecord> history,
        int queuedCount)
    {
        StatusDot.Fill = onlinePeers.Count > 0
            ? new SolidColorBrush(MediaColor.FromRgb(0x34, 0xD3, 0x99))
            : new SolidColorBrush(MediaColor.FromRgb(0xFB, 0xBF, 0x24));

        DropLabel.Text = onlinePeers.Count > 0
            ? $"Drop file(s) to send to {onlinePeers[0].Name}"
            : "Drop file(s) to queue or send";

        if (queuedCount > 0)
        {
            QueueLabel.Text = $"{queuedCount} queued for offline delivery";
            QueueLabel.Visibility = Visibility.Visible;
        }
        else
        {
            QueueLabel.Visibility = Visibility.Collapsed;
        }

        var rows = history.Take(3).Select(r =>
        {
            var available = r.Succeeded && !string.IsNullOrWhiteSpace(r.FilePath) && File.Exists(r.FilePath);
            var status = !r.Succeeded ? "Failed" : (available ? "Available" : "Deleted / Moved");
            var fg = available
                ? MediaColor.FromRgb(0x34, 0xD3, 0x99)
                : MediaColor.FromRgb(0xFB, 0xBF, 0x24);
            var bg = available
                ? MediaColor.FromArgb(42, 52, 211, 153)
                : MediaColor.FromArgb(42, 251, 191, 36);

            return new WidgetRow
            {
                Arrow = r.Direction == TransferDirection.Sent ? "↑" : "↓",
                FileName = r.FileName,
                PeerName = r.PeerName,
                StatusText = status,
                BadgeBg = new SolidColorBrush(bg),
                BadgeFg = new SolidColorBrush(fg),
            };
        }).ToList();

        RecentList.ItemsSource = rows;
        EmptyText.Visibility = rows.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
    }

    private void Window_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
    {
        if (e.ButtonState == MouseButtonState.Pressed)
            DragMove();
    }

    private void Window_DragOver(object sender, System.Windows.DragEventArgs e)
    {
        e.Effects = e.Data.GetDataPresent(System.Windows.DataFormats.FileDrop)
            ? System.Windows.DragDropEffects.Copy
            : System.Windows.DragDropEffects.None;
        e.Handled = true;
    }

    private void Window_Drop(object sender, System.Windows.DragEventArgs e)
    {
        if (e.Data.GetData(System.Windows.DataFormats.FileDrop) is string[] files && files.Length > 0)
        {
            _onFilesDropped(files.Where(File.Exists).ToList());
        }
    }

    private void Close_Click(object sender, RoutedEventArgs e) => Hide();
}
