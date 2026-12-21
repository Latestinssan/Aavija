using System;
using System.Diagnostics;
using System.Threading;
using System.Threading.Tasks;

namespace Aavija.Core;

internal static class WinGetUpdater
{
    internal const string StoreId = "9PHCR9F31J06";
    internal const string StoreUrl = "ms-windows-store://pdp/?productid=9PHCR9F31J06";

    internal static async Task<bool> CheckAsync()
    {
        var start = new ProcessStartInfo
        {
            FileName = "winget.exe",
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };
        foreach (var arg in new[] { "list", "--id", StoreId, "--exact", "--source", "msstore",
            "--upgrade-available", "--accept-source-agreements", "--disable-interactivity" })
            start.ArgumentList.Add(arg);

        using var process = Process.Start(start) ?? throw new InvalidOperationException("WinGet could not start.");
        var output = process.StandardOutput.ReadToEndAsync();
        var errors = process.StandardError.ReadToEndAsync();
        using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(90));
        try
        {
            await process.WaitForExitAsync(timeout.Token);
        }
        catch (OperationCanceledException)
        {
            try { process.Kill(entireProcessTree: true); } catch { }
            throw new TimeoutException("WinGet took too long to respond.");
        }
        var result = await output;
        var error = await errors;
        if (process.ExitCode == unchecked((int)0x8A150014)) return false;
        if (process.ExitCode != 0)
            throw new InvalidOperationException(string.IsNullOrWhiteSpace(error)
                ? $"WinGet returned error 0x{process.ExitCode:X8}."
                : error.Trim());
        return result.Contains(StoreId, StringComparison.OrdinalIgnoreCase);
    }

    internal static void StartUpgrade()
    {
        // Keep the terminal open so Windows can display agreements and errors.
        var start = new ProcessStartInfo
        {
            FileName = "cmd.exe",
            UseShellExecute = true
        };
        start.ArgumentList.Add("/k");
        start.ArgumentList.Add($"winget upgrade --id {StoreId} --exact --source msstore");
        using var process = Process.Start(start)
            ?? throw new InvalidOperationException("Could not open the update terminal.");
    }
}
