using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Pipes;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.Win32;

namespace Aavija.Core;

/// <summary>
/// Registers Windows File Explorer "Send with Aavija" context menu and
/// handles single-instance NamedPipe forwarding for shared files.
/// </summary>
public static class ShareIntegration
{
    private const string PipeName = "AavijaSharePipe_v1";

    public static void RegisterExplorerContextMenu()
    {
        if (!OperatingSystem.IsWindows()) return;
        try
        {
            var exePath = Environment.ProcessPath;
            if (string.IsNullOrEmpty(exePath)) return;

            using var key = Registry.CurrentUser.CreateSubKey(@"Software\Classes\*\shell\SendWithAavija");
            key.SetValue("", "Send with Aavija");
            key.SetValue("Icon", $"\"{exePath}\",0");

            using var cmd = key.CreateSubKey("command");
            cmd.SetValue("", $"\"{exePath}\" --share \"%1\"");
        }
        catch
        {
            // Best-effort per-user registration
        }
    }

    public static bool TryForwardToRunningInstance(IReadOnlyList<string> filePaths)
    {
        if (filePaths.Count == 0) return false;
        try
        {
            using var client = new NamedPipeClientStream(".", PipeName, PipeDirection.Out);
            client.Connect(450);
            var payload = JsonSerializer.Serialize(filePaths);
            var bytes = Encoding.UTF8.GetBytes(payload);
            client.Write(bytes, 0, bytes.Length);
            client.Flush();
            return true;
        }
        catch
        {
            return false;
        }
    }

    public static void StartPipeServer(Action<List<string>> onFilesReceived, CancellationToken ct)
    {
        _ = Task.Run(async () =>
        {
            while (!ct.IsCancellationRequested)
            {
                try
                {
                    using var server = new NamedPipeServerStream(
                        PipeName,
                        PipeDirection.In,
                        1,
                        PipeTransmissionMode.Byte,
                        PipeOptions.Asynchronous);

                    await server.WaitForConnectionAsync(ct);
                    using var reader = new StreamReader(server, Encoding.UTF8);
                    var json = await reader.ReadToEndAsync(ct);
                    var paths = JsonSerializer.Deserialize<List<string>>(json);
                    if (paths is { Count: > 0 })
                    {
                        onFilesReceived(paths);
                    }
                }
                catch (OperationCanceledException)
                {
                    break;
                }
                catch
                {
                    await Task.Delay(300, ct);
                }
            }
        }, ct);
    }
}
