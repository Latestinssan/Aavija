using System.Linq;
using System.Windows;

namespace Aavija;

public partial class App : System.Windows.Application
{
    public static bool StartMinimizedToTray { get; private set; }

    private void Application_Startup(object sender, StartupEventArgs e)
    {
        StartMinimizedToTray = e.Args.Any(a =>
            string.Equals(a, "--tray", System.StringComparison.OrdinalIgnoreCase) ||
            string.Equals(a, "--minimized", System.StringComparison.OrdinalIgnoreCase));

        var window = new MainWindow();
        MainWindow = window;
        if (StartMinimizedToTray)
        {
            window.WindowState = WindowState.Minimized;
            window.Show();
            window.Hide(); // start in tray quietly
        }
        else
        {
            window.Show();
        }
    }
}
