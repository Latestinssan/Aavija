using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;

namespace Aavija.Core;

public record PairedPeer(string Id, string Name, string TokenHex, string Fingerprint, string Host, int Port);

public class PairingStore
{
    private readonly string _path;
    private readonly object _lock = new();
    private readonly List<PairedPeer> _peers = new();

    public string? ActivePeerId { get; set; }

    public PairingStore(string? customPath = null)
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
            _path = Path.Combine(dir, "peers.json");
        }
        Load();
    }

    private void Load()
    {
        if (!File.Exists(_path)) return;
        try
        {
            using var doc = JsonDocument.Parse(File.ReadAllText(_path));
            if (doc.RootElement.TryGetProperty("active", out var act) && act.ValueKind == JsonValueKind.String)
                ActivePeerId = act.GetString();
            if (doc.RootElement.TryGetProperty("peers", out var arr) && arr.ValueKind == JsonValueKind.Array)
            {
                foreach (var p in arr.EnumerateArray())
                {
                    var id = p.TryGetProperty("id", out var idEl) ? idEl.GetString()
                        : p.TryGetProperty("Id", out var idEl2) ? idEl2.GetString() : null;
                    var name = p.TryGetProperty("name", out var nEl) ? nEl.GetString()
                        : p.TryGetProperty("Name", out var nEl2) ? nEl2.GetString() : null;
                    var token = p.TryGetProperty("token", out var tEl) ? tEl.GetString()
                        : p.TryGetProperty("TokenHex", out var tEl2) ? tEl2.GetString() : null;
                    var fp = p.TryGetProperty("fp", out var fEl) ? fEl.GetString()
                        : p.TryGetProperty("Fingerprint", out var fEl2) ? fEl2.GetString() : null;
                    var host = p.TryGetProperty("host", out var hEl) ? hEl.GetString()
                        : p.TryGetProperty("Host", out var hEl2) ? hEl2.GetString() : null;
                    int port = p.TryGetProperty("port", out var pEl) ? pEl.GetInt32()
                        : p.TryGetProperty("Port", out var pEl2) ? pEl2.GetInt32() : 0;

                    if (!string.IsNullOrWhiteSpace(id) && !string.IsNullOrWhiteSpace(token) && !string.IsNullOrWhiteSpace(host))
                        _peers.Add(new PairedPeer(id, name ?? id, token, fp ?? "", host, port));
                }
            }
        }
        catch { }
    }

    public void Save()
    {
        lock (_lock)
        {
            var payload = new
            {
                active = ActivePeerId,
                peers = _peers.Select(p => new
                {
                    id = p.Id,
                    name = p.Name,
                    token = p.TokenHex,
                    fp = p.Fingerprint,
                    host = p.Host,
                    port = p.Port,
                }).ToList(),
            };
            File.WriteAllText(_path, JsonSerializer.Serialize(payload, new JsonSerializerOptions { WriteIndented = true }));
        }
    }

    public IReadOnlyList<PairedPeer> Peers
    {
        get { lock (_lock) return _peers.ToList(); }
    }

    public PairedPeer? ActivePeer
    {
        get
        {
            lock (_lock)
            {
                if (ActivePeerId is not null)
                {
                    var hit = _peers.FirstOrDefault(p => string.Equals(p.Id, ActivePeerId, StringComparison.OrdinalIgnoreCase));
                    if (hit is not null) return hit;
                }
                return _peers.FirstOrDefault();
            }
        }
    }

    public PairedPeer? Find(string id)
    {
        lock (_lock)
            return _peers.FirstOrDefault(p => string.Equals(p.Id, id, StringComparison.OrdinalIgnoreCase));
    }

    public void Upsert(PairedPeer peer)
    {
        lock (_lock)
        {
            _peers.RemoveAll(p => string.Equals(p.Id, peer.Id, StringComparison.OrdinalIgnoreCase));
            _peers.Add(peer);
            ActivePeerId = peer.Id;
        }
        Save();
    }

    public void UpdateEndpoint(string id, string host, int port)
    {
        bool changed = false;
        lock (_lock)
        {
            var idx = _peers.FindIndex(p => string.Equals(p.Id, id, StringComparison.OrdinalIgnoreCase));
            if (idx >= 0 && (_peers[idx].Host != host || _peers[idx].Port != port))
            {
                var cur = _peers[idx];
                _peers[idx] = cur with { Host = host, Port = port };
                changed = true;
            }
        }
        if (changed) Save();
    }

    public void Forget(string id)
    {
        lock (_lock)
        {
            _peers.RemoveAll(p => string.Equals(p.Id, id, StringComparison.OrdinalIgnoreCase));
            if (string.Equals(ActivePeerId, id, StringComparison.OrdinalIgnoreCase))
                ActivePeerId = _peers.FirstOrDefault()?.Id;
        }
        Save();
    }
}
