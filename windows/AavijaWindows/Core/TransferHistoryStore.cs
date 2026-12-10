using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;

namespace Aavija.Core;

public enum TransferDirection
{
    Sent,
    Received,
}

public record TransferRecord(
    string Id,
    TransferDirection Direction,
    string FileName,
    long SizeBytes,
    string PeerName,
    string FilePath,
    DateTimeOffset Timestamp,
    bool Succeeded,
    string? Note = null)
{
    public string FormattedSize => Protocol.FormatBytes(SizeBytes);
    public string FormattedTime => Timestamp.ToLocalTime().ToString("MMM d, HH:mm");
    public string DirectionLabel => Direction == TransferDirection.Sent ? "Sent" : "Received";
    public bool IsImage
    {
        get
        {
            var ext = Path.GetExtension(FileName).ToLowerInvariant();
            return ext is ".png" or ".jpg" or ".jpeg" or ".webp" or ".bmp" or ".gif";
        }
    }
}

public class TransferHistoryStore
{
    private readonly string _path;
    private readonly object _lock = new();
    private readonly List<TransferRecord> _items = new();
    private const int MaxRecords = 50;

    public event Action? Changed;

    public TransferHistoryStore(string? customPath = null)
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
            _path = Path.Combine(dir, "history.json");
        }
        Load();
    }

    public IReadOnlyList<TransferRecord> Items
    {
        get { lock (_lock) return _items.ToList(); }
    }

    public void Add(TransferRecord record)
    {
        lock (_lock)
        {
            _items.Insert(0, record);
            if (_items.Count > MaxRecords)
                _items.RemoveRange(MaxRecords, _items.Count - MaxRecords);
        }
        Save();
        Changed?.Invoke();
    }

    public void Clear()
    {
        lock (_lock) _items.Clear();
        Save();
        Changed?.Invoke();
    }

    private void Load()
    {
        if (!File.Exists(_path)) return;
        try
        {
            var loaded = JsonSerializer.Deserialize<List<TransferRecord>>(File.ReadAllText(_path));
            if (loaded is not null)
                _items.AddRange(loaded.Take(MaxRecords));
        }
        catch { }
    }

    private void Save()
    {
        lock (_lock)
        {
            var json = JsonSerializer.Serialize(_items, new JsonSerializerOptions { WriteIndented = true });
            File.WriteAllText(_path, json);
        }
    }
}
