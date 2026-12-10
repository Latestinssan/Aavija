using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;
using System.Text.Json;

namespace Aavija.Core;

public class ListenerStore
{
    private readonly string _path;
    private readonly Dictionary<string, string> _tokens = new(); // tokenHex -> clientName
    private string? _pairedName;
    private string? _pin;
    private DateTimeOffset _pinExpiresUtc = DateTimeOffset.MinValue;

    public string? Pin { get => _pin; set => _pin = value; }
    public bool HasValidPin => !string.IsNullOrEmpty(_pin) && _pin.Length == 6 && DateTimeOffset.UtcNow < _pinExpiresUtc;

    /// <summary>Generate a new PIN only when there is no active one. Returns (pin, isNew).</summary>
    public (string pin, bool isNew) GetOrCreatePin(TimeSpan? ttl = null)
    {
        if (HasValidPin) return (_pin!, false);
        _pin = RandomNumberGenerator.GetInt32(100000, 1000000).ToString();
        _pinExpiresUtc = DateTimeOffset.UtcNow.Add(ttl ?? TimeSpan.FromMinutes(2));
        return (_pin, true);
    }

    public void ClearPin()
    {
        _pin = null;
        _pinExpiresUtc = DateTimeOffset.MinValue;
    }

    public ListenerStore()
    {
        var dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Aavija");
        Directory.CreateDirectory(dir);
        _path = Path.Combine(dir, "listener.json");
        Load();
    }

    private void Load()
    {
        if (!File.Exists(_path)) return;
        try
        {
            using var doc = JsonDocument.Parse(File.ReadAllText(_path));
            _pairedName = doc.RootElement.TryGetProperty("pairedName", out var pn) ? pn.GetString() : null;
            if (doc.RootElement.TryGetProperty("tokens", out var toks))
            {
                foreach (var p in toks.EnumerateObject())
                    _tokens[p.Name] = p.Value.GetString() ?? "";
            }
        }
        catch { }
    }

    public void Save()
    {
        var obj = new { pairedName = _pairedName, tokens = _tokens };
        File.WriteAllText(_path, JsonSerializer.Serialize(obj));
    }

    public bool IsPairedToken(string tokenHex) => _tokens.ContainsKey(tokenHex);

    public string MintToken(string clientName)
    {
        var token = PairingCrypto.ToHex(PairingCrypto.RandomToken());
        _tokens[token] = clientName;
        _pairedName = clientName;
        Save();
        return token;
    }

    public string? PairedName => _pairedName;
}
