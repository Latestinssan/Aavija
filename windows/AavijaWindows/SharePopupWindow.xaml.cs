using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Media;
using Aavija.Core;
using MediaBrush = System.Windows.Media.Brush;
using MediaBrushes = System.Windows.Media.Brushes;

namespace Aavija;

public partial class SharePopupWindow : Window
{
    public class DeviceTargetRow
    {
        public string Id { get; init; } = "";
        public string Name { get; init; } = "";
        public bool Online { get; init; }
        public bool Paired { get; init; }
        public string Subtitle => Online
            ? "Online • Click to send"
            : "Offline • Sends automatically when online";
        public MediaBrush StatusBrush => Online
            ? new SolidColorBrush(System.Windows.Media.Color.FromRgb(0x34, 0xD3, 0x99))
            : new SolidColorBrush(System.Windows.Media.Color.FromRgb(0xFB, 0xBF, 0x24));
    }

    private readonly IReadOnlyList<PendingOutbox.PreparedFile> _files;
    private readonly Action<DeviceTargetRow> _onSelected;
    private readonly Action _onCancelled;
    private bool _completed;

    public SharePopupWindow(
        IReadOnlyList<PendingOutbox.PreparedFile> files,
        IReadOnlyList<PhonePeer> onlinePeers,
        IReadOnlyList<PairedPeer> pairedPeers,
        Action<DeviceTargetRow> onSelected,
        Action onCancelled)
    {
        InitializeComponent();
        _files = files;
        _onSelected = onSelected;
        _onCancelled = onCancelled;

        var totalBytes = files.Sum(f => f.Size);
        FileSummaryText.Text = files.Count == 1
            ? $"{files[0].FileName} ({Protocol.FormatBytes(totalBytes)})"
            : $"{files.Count} files ({Protocol.FormatBytes(totalBytes)})";

        UpdateDevices(onlinePeers, pairedPeers);

        Closed += (_, _) =>
        {
            if (!_completed) _onCancelled();
        };
    }

    public void UpdateDevices(IReadOnlyList<PhonePeer> onlinePeers, IReadOnlyList<PairedPeer> pairedPeers)
    {
        var rows = new List<DeviceTargetRow>();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        foreach (var peer in onlinePeers)
        {
            var isPaired = pairedPeers.Any(p => string.Equals(p.Id, peer.Id, StringComparison.OrdinalIgnoreCase));
            rows.Add(new DeviceTargetRow
            {
                Id = peer.Id,
                Name = peer.Name,
                Online = true,
                Paired = isPaired,
            });
            seen.Add(peer.Id);
        }

        foreach (var paired in pairedPeers)
        {
            if (seen.Contains(paired.Id)) continue;
            rows.Add(new DeviceTargetRow
            {
                Id = paired.Id,
                Name = paired.Name,
                Online = false,
                Paired = true,
            });
        }

        rows = rows
            .OrderByDescending(r => r.Online)
            .ThenByDescending(r => r.Paired)
            .ToList();

        DeviceList.ItemsSource = rows;
        EmptyStateText.Visibility = rows.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
    }

    private void DeviceRow_Click(object sender, RoutedEventArgs e)
    {
        if (sender is System.Windows.Controls.Button btn && btn.Tag is DeviceTargetRow row)
        {
            _completed = true;
            _onSelected(row);
            Close();
        }
    }

    private void Cancel_Click(object sender, RoutedEventArgs e)
    {
        _completed = true;
        _onCancelled();
        Close();
    }
}
