using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Threading;
using System.Threading.Tasks;

namespace Aavija.Core;

/// <summary>
/// Optional Google sign-in for the Windows app.
///
/// There is no native Google/Firebase SDK in this project, so this uses the
/// standard installed-app flow: authorization code + PKCE in the system
/// browser, a loopback redirect, then a Firebase Auth REST exchange. It is
/// entirely optional; when AuthConfig.local.json is missing or still contains
/// placeholders, every call safely reports "unavailable".
///
/// Sign-in identity is never sent to analytics.
/// </summary>
public static class DesktopAuthService
{
    public sealed record AuthUser(string Email, string LocalId, string DisplayName, string IdToken);

    private sealed class AuthConfig
    {
        [JsonPropertyName("firebaseApiKey")] public string? FirebaseApiKey { get; set; }
        [JsonPropertyName("googleClientId")] public string? GoogleClientId { get; set; }
        [JsonPropertyName("googleClientSecret")] public string? GoogleClientSecret { get; set; }
        [JsonPropertyName("redirectUri")] public string? RedirectUri { get; set; }
    }

    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromMinutes(2) };
    private static readonly string ConfigDir = Path.Combine(AppContext.BaseDirectory);
    private static readonly string ConfigPath = Path.Combine(ConfigDir, "AuthConfig.local.json");
    private static readonly string ExamplePath = Path.Combine(ConfigDir, "AuthConfig.example.json");
    private static readonly string UserPath = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Aavija", "auth_user.json");

    private static AuthConfig? _config;
    private static bool _loaded;

    public static AuthUser? CurrentUser { get; private set; }

    public static event Action? Changed;

    private static AuthConfig? Config
    {
        get
        {
            if (_loaded) return _config;
            _loaded = true;
            _config = LoadJson<AuthConfig>(ConfigPath) ?? LoadJson<AuthConfig>(ExamplePath);
            CurrentUser = LoadJson<AuthUser>(UserPath);
            return _config;
        }
    }

    public static bool IsConfigured =>
        IsReal(Config?.FirebaseApiKey) && IsReal(Config?.GoogleClientId) &&
        !string.IsNullOrWhiteSpace(Config?.RedirectUri);

    /// <summary>Runs the browser sign-in. Returns null when unavailable or cancelled.</summary>
    public static async Task<AuthUser?> SignInAsync(CancellationToken ct = default)
    {
        var cfg = Config;
        if (cfg is null || !IsConfigured) return null;

        var redirect = cfg.RedirectUri!;
        var prefix = redirect.EndsWith('/') ? redirect : redirect + "/";
        using var listener = new HttpListener();
        listener.Prefixes.Add(prefix);
        try { listener.Start(); } catch { return null; }

        var verifier = Base64Url(RandomNumberGenerator.GetBytes(48));
        var challenge = Base64Url(SHA256.HashData(Encoding.ASCII.GetBytes(verifier)));
        var state = Base64Url(RandomNumberGenerator.GetBytes(16));

        var authUrl =
            "https://accounts.google.com/o/oauth2/v2/auth" +
            "?response_type=code" +
            "&client_id=" + Uri.EscapeDataString(cfg.GoogleClientId!) +
            "&redirect_uri=" + Uri.EscapeDataString(redirect) +
            "&scope=" + Uri.EscapeDataString("openid email profile") +
            "&code_challenge=" + challenge +
            "&code_challenge_method=S256" +
            "&state=" + state +
            "&prompt=select_account";

        try { Process.Start(new ProcessStartInfo(authUrl) { UseShellExecute = true }); }
        catch { return null; }

        var contextTask = listener.GetContextAsync();
        var completed = await Task.WhenAny(contextTask, Task.Delay(Timeout.Infinite, ct));
        if (completed != contextTask) return null;
        var context = await contextTask;

        var query = context.Request.QueryString;
        var code = query["code"];
        var returnedState = query["state"];
        await WriteBrowserPage(context.Response,
            code is not null && returnedState == state
                ? "You're signed in. You can close this tab and return to Aavija."
                : "Sign-in was cancelled. You can close this tab.");

        if (code is null || returnedState != state) return null;

        // Exchange the authorization code for Google tokens.
        var tokenForm = new Dictionary<string, string>
        {
            ["code"] = code,
            ["client_id"] = cfg.GoogleClientId!,
            ["redirect_uri"] = redirect,
            ["grant_type"] = "authorization_code",
            ["code_verifier"] = verifier,
        };
        if (IsReal(cfg.GoogleClientSecret)) tokenForm["client_secret"] = cfg.GoogleClientSecret!;

        using var tokenResp = await Http.PostAsync(
            "https://oauth2.googleapis.com/token", new FormUrlEncodedContent(tokenForm), ct);
        if (!tokenResp.IsSuccessStatusCode) return null;
        using var tokenJson = JsonDocument.Parse(await tokenResp.Content.ReadAsStringAsync(ct));
        if (!tokenJson.RootElement.TryGetProperty("id_token", out var idTokenEl)) return null;
        var idToken = idTokenEl.GetString();
        if (string.IsNullOrWhiteSpace(idToken)) return null;

        // Exchange the Google ID token with Firebase Auth.
        var firebaseUrl =
            "https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=" +
            Uri.EscapeDataString(cfg.FirebaseApiKey!);
        var payload = JsonSerializer.Serialize(new
        {
            postBody = $"id_token={idToken}&providerId=google.com",
            requestUri = redirect,
            returnSecureToken = true,
        });
        using var fbResp = await Http.PostAsync(
            firebaseUrl, new StringContent(payload, Encoding.UTF8, "application/json"), ct);
        if (!fbResp.IsSuccessStatusCode) return null;
        using var fbJson = JsonDocument.Parse(await fbResp.Content.ReadAsStringAsync(ct));
        var root = fbJson.RootElement;
        var user = new AuthUser(
            Email: Str(root, "email") ?? "",
            LocalId: Str(root, "localId") ?? "",
            DisplayName: Str(root, "displayName") ?? "",
            IdToken: Str(root, "idToken") ?? idToken);

        CurrentUser = user;
        SaveJson(UserPath, user);
        Changed?.Invoke();
        return user;
    }

    public static void SignOut()
    {
        CurrentUser = null;
        try { if (File.Exists(UserPath)) File.Delete(UserPath); } catch { }
        Changed?.Invoke();
    }

    private static string? Str(JsonElement el, string name) =>
        el.TryGetProperty(name, out var v) ? v.GetString() : null;

    private static async Task WriteBrowserPage(HttpListenerResponse response, string message)
    {
        var html = $"<!doctype html><meta charset=\"utf-8\"><title>Aavija</title>" +
                   $"<body style=\"font-family:system-ui;padding:48px;text-align:center\"><h2>{WebUtility.HtmlEncode(message)}</h2></body>";
        var bytes = Encoding.UTF8.GetBytes(html);
        response.ContentType = "text/html; charset=utf-8";
        response.ContentLength64 = bytes.Length;
        await response.OutputStream.WriteAsync(bytes);
        response.Close();
    }

    private static string Base64Url(byte[] bytes) =>
        Convert.ToBase64String(bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_');

    private static bool IsReal(string? value) =>
        !string.IsNullOrWhiteSpace(value) &&
        !value.Contains("REPLACE", StringComparison.OrdinalIgnoreCase) &&
        !value.Contains("YOUR_", StringComparison.OrdinalIgnoreCase);

    private static T? LoadJson<T>(string path) where T : class
    {
        try
        {
            if (!File.Exists(path)) return null;
            return JsonSerializer.Deserialize<T>(File.ReadAllText(path));
        }
        catch { return null; }
    }

    private static void SaveJson<T>(string path, T value)
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            File.WriteAllText(path, JsonSerializer.Serialize(value, new JsonSerializerOptions { WriteIndented = true }));
        }
        catch { }
    }
}
