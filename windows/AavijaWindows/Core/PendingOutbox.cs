using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text.Json;

namespace Aavija.Core;

public class PendingOutbox
{
    public record PreparedFile(string LocalPath, string FileName, long Size, string Sha256);

    public class PendingTransfer
    {
        public string Id { get; set; } = "";
        public string TargetId { get; set; } = "";
        public string TargetName { get; set; } = "";
        public string LocalPath { get; set; } = "";
        public string FileName { get; set; } = "";
        public long Size { get; set; }
        public string Sha256 { get; set; } = "";
        public DateTimeOffset CreatedAtUtc { get; set; }
    }

    private readonly string _rootDir;
    private readonly string _manifestPath;
    private readonly object _lock = new();
    private List<PendingTransfer> _items = new();

    public event Action? Changed;

    public IReadOnlyList<PendingTransfer> Items
    {
        get { lock (_lock) return _items.ToList(); }
    }

    public PendingOutbox()
    {
        _rootDir = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "Aavija",
            "PendingOutbox");
        Directory.CreateDirectory(_rootDir);
        _manifestPath = Path.Combine(_rootDir, "queue.json");
        Load();
    }

    public List<PreparedFile> StageFiles(IEnumerable<string> sourcePaths)
    {
        var result = new List<PreparedFile>();
        foreach (var raw in sourcePaths)
        {
            if (string.IsNullOrWhiteSpace(raw) || !File.Exists(raw)) continue;
            try
            {
                var info = new FileInfo(raw);
                if (info.Length <= 0 || info.Length > Protocol.MaxFileBytes) continue;

                var fileName = Path.GetFileName(raw);
                if (!Protocol.IsSafeFilename(fileName)) continue;

                var batchDir = Path.Combine(_rootDir, Guid.NewGuid().ToString("N"));
                Directory.CreateDirectory(batchDir);
                var dest = Path.Combine(batchDir, fileName);
                File.Copy(raw, dest, overwrite: true);

                string sha;
                using (var fs = File.OpenRead(dest))
                {
                    sha = Convert.ToHexString(SHA256.HashData(fs)).ToLowerInvariant();
                }

                result.Add(new PreparedFile(dest, fileName, info.Length, sha));
            }
            catch
            {
                // Skip unreadable files
            }
        }
        return result;
    }

    public void Enqueue(IEnumerable<PreparedFile> files, string targetId, string targetName)
    {
        lock (_lock)
        {
            foreach (var f in files)
            {
                _items.Add(new PendingTransfer
                {
                    Id = Guid.NewGuid().ToString("N"),
                    TargetId = targetId,
                    TargetName = targetName,
                    LocalPath = f.LocalPath,
                    FileName = f.FileName,
                    Size = f.Size,
                    Sha256 = f.Sha256,
                    CreatedAtUtc = DateTimeOffset.UtcNow,
                });
            }
            SaveLocked();
        }
        Changed?.Invoke();
    }

    public void DiscardStaged(IEnumerable<PreparedFile> files)
    {
        foreach (var f in files)
        {
            TryDeleteStagedFile(f.LocalPath);
        }
    }

    public void MarkDelivered(string id)
    {
        PendingTransfer? removed = null;
        lock (_lock)
        {
            removed = _items.FirstOrDefault(x => x.Id == id);
            if (removed != null)
            {
                _items.Remove(removed);
                SaveLocked();
            }
        }
        if (removed != null)
        {
            TryDeleteStagedFile(removed.LocalPath);
            Changed?.Invoke();
        }
    }

    private void TryDeleteStagedFile(string path)
    {
        try
        {
            if (File.Exists(path)) File.Delete(path);
            var dir = Path.GetDirectoryName(path);
            if (!string.IsNullOrEmpty(dir) &&
                dir.StartsWith(_rootDir, StringComparison.OrdinalIgnoreCase) &&
                Directory.Exists(dir) &&
                !Directory.EnumerateFileSystemEntries(dir).Any())
            {
                Directory.Delete(dir);
            }
        }
        catch { }
    }

    private void Load()
    {
        lock (_lock)
        {
            if (!File.Exists(_manifestPath)) return;
            try
            {
                var json = File.ReadAllText(_manifestPath);
                var list = JsonSerializer.Deserialize<List<PendingTransfer>>(json) ?? new();
                _items = list.Where(x => File.Exists(x.LocalPath)).ToList();
            }
            catch
            {
                _items = new();
            }
        }
    }

    private void SaveLocked()
    {
        try
        {
            var json = JsonSerializer.Serialize(_items, new JsonSerializerOptions { WriteIndented = true });
            File.WriteAllText(_manifestPath, json);
        }
        catch { }
    }
}
