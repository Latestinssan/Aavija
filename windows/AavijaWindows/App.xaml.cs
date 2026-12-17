using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Windows;
using Aavija.Core;

namespace Aavija;

public partial class App : System.Windows.Application
{
    public static bool StartMinimizedToTray { get; private set; }
    public static List<string> InitialSharedFiles { get; private set; } = new();

    private void Application_Startup(object sender, StartupEventArgs e)
    {
        StartMinimizedToTray = e.Args.Any(a =>
            string.Equals(a, "--tray", StringComparison.OrdinalIgnoreCase) ||
            string.Equals(a, "--minimized", StringComparison.OrdinalIgnoreCase));

        var sharedFiles = ParseSharedFileArgs(e.Args);
        if (sharedFiles.Count > 0 && ShareIntegration.TryForwardToRunningInstance(sharedFiles))
        {
            Shutdown();
            return;
        }

        InitialSharedFiles = sharedFiles;

        var window = new MainWindow();
        MainWindow = window;
        if (StartMinimizedToTray || sharedFiles.Count > 0)
        {
            window.WindowState = WindowState.Minimized;
            window.Show();
            window.Hide(); // keep main window quiet in tray when launched via Share
        }
        else
        {
            window.Show();
        }
    }

    private static List<string> ParseSharedFileArgs(string[] args)
    {
        var files = new List<string>();
        foreach (var arg in args)
        {
            if (string.IsNullOrWhiteSpace(arg) || arg.StartsWith("--", StringComparison.Ordinal))
                continue;
            if (File.Exists(arg))
                files.Add(arg);
        }
        return files;
    }
}
