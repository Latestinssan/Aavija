using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Aavija.Core;
using WinForms = System.Windows.Forms;

namespace Aavija;

public partial class MainWindow : Window
{
    private readonly AppSettingsStore _settingsStore = new();
    private DesktopAnalytics.TransferToken? _activeAnalytics;
    private readonly PairingStore _store = new();
    private readonly ListenerStore _listenerStore = new();
    private readonly TransferHistoryStore _historyStore = new();
    private readonly PhoneDiscovery _discovery = new();
    private readonly DesktopAdvertiser _advertiser = new();
    private readonly GestureController _gesture = new();
    private readonly PhoneClient _client;
    private readonly SoundPlayerService _sound;
    private readonly PendingOutbox _outbox = new();
    private readonly CancellationTokenSource _pipeCts = new();
    private readonly DispatcherTimer _outboxTimer = new() { Interval = TimeSpan.FromSeconds(2.5) };
    private bool _isDrainingOutbox;
    private SharePopupWindow? _activeSharePopup;
    private TranslucentWidgetWindow? _desktopWidget;
    private DesktopListener? _listener;
    private FloatingHudWindow? _hud;
    private WinForms.NotifyIcon? _trayIcon;

    private readonly DispatcherTimer _discoveryTimer = new() { Interval = TimeSpan.FromSeconds(18) };
    private List<PhonePeer> _discoveredPeers = new();
    private bool _suppressUiEvents;
    private bool _isExplicitExit;
    private string _currentPin = "";
    private DateTimeOffset _pinExpiresUtc = DateTimeOffset.MinValue;
    private int _guideStep;
    private readonly (string Title, string Body, string Action)[] _guidePages =
    {
        ("Come here.", "Aavija brings files to you over your local Wi-Fi.", "Begin"),
        ("Find your phone.", "Put both devices on the same Wi-Fi, then open Aavija on your phone.", "Next"),
        ("Sign in with Google (optional).", "Skip if you prefer. Signing in only links your account for optional cloud features; local Wi-Fi transfers and pairing never need it.", "Continue"),
        ("Confirm the PIN.", "Choose this PC on your phone. Enter the one-time PIN shown here to pair securely.", "Next"),
        ("Share with a gesture.", "Enable Gesture Eye when you want it. A fist grabs; an open palm releases within ten seconds.", "Finish setup"),
    };

    private AppSettings Settings => _settingsStore.Settings;

    public MainWindow()
    {
        InitializeComponent();

        UpdateGuidePage();
        if (Settings.HasSeenSetupGuide) GuideFlowCard.Visibility = Visibility.Collapsed;
        Loaded += (_, _) => StartGuideParticleAnimation();

        _sound = new SoundPlayerService(() => Settings.SoundEffectsEnabled);
        _client = new PhoneClient(_store, () => Environment.MachineName, () => Settings.DownloadFolder);

        WireCoreEvents();
        SetupTrayIcon();
        PreviewKeyDown += MainWindow_PreviewKeyDown;
        Loaded += MainWindow_Loaded;
        Closing += MainWindow_Closing;
    }

    private void WireCoreEvents()
    {
        _client.StatusChanged += msg => Dispatcher.Invoke(() => SetStatus(msg));
        _client.ReachabilityChanged += _ => Dispatcher.Invoke(RefreshConnectionBanner);
        _client.AutoPinRequested += (peer, pin) => Dispatcher.Invoke(() =>
        {
            // Keep one active PIN for its TTL to avoid multiple codes/incorrect retries.
            if (PinBannerCard.Visibility == Visibility.Visible && !string.IsNullOrEmpty(_currentPin) && DateTimeOffset.UtcNow < _pinExpiresUtc)
            {
                PinBox.Text = _currentPin;
                _client.StartPairRetryLoop(peer, _currentPin, Guid.NewGuid().ToString("N")[..8]);
                SetStatus($"Enter this code on {peer.Name}: {_currentPin}");
                ShowNavigationView(NavDevices);
                return;
            }
            _pinExpiresUtc = DateTimeOffset.UtcNow.AddMinutes(2);
            PinBox.Text = pin;
            ShowPinBanner(pin, $"Phone '{peer.Name}' tapped this PC — enter this PIN on your phone and press Submit.");
            _client.StartPairRetryLoop(peer, pin, Guid.NewGuid().ToString("N")[..8]);
            ShowNavigationView(NavDevices);
        });
        _client.PairingFinished += (ok, msg) => Dispatcher.Invoke(() =>
        {
            SetStatus(msg);
            if (ok)
            {
                HidePinBanner();
                RefreshSavedPeers();
                RefreshConnectionBanner();
                _sound.PlayTransferComplete();
            }
        });
        _client.StagedFileChanged += staged => Dispatcher.Invoke(() => RefreshStagedCard(staged));
        _client.AutoCaptureRequested += () => Dispatcher.Invoke(() =>
        {
            if (Settings.ScreenCaptureEnabled) CaptureForGestureAuto();
        });
        _client.TransferStarted += (dir, name, total) => Dispatcher.Invoke(() =>
        {
            _sound.PlayTransferStart();
            _activeAnalytics = DesktopAnalytics.TransferStarted(
                dir == TransferDirection.Sent ? "sent" : "received",
                dir == TransferDirection.Sent ? "windows" : "android",
                dir == TransferDirection.Sent ? "android" : "windows",
                name,
                total);
            TransferOrb.ShowTransfer(dir, name, total);
            ShowHud(GestureHudPhase.Sharing, dir == TransferDirection.Sent ? "જતું છે • Sending" : "આવતું છે • Receiving", name, autoHide: false);
        });
        _client.TransferProgress += (_, done, total) => Dispatcher.Invoke(() =>
        {
            TransferOrb.UpdateProgress(done, total);
        });
        _client.TransferCompleted += record => Dispatcher.Invoke(() =>
        {
            // Confirmed success: peer verified the hash / acknowledged the write.
            DesktopAnalytics.TransferSucceeded(_activeAnalytics, record.Direction == TransferDirection.Received ? "receiver_commit" : "receiver_verdict");
            _activeAnalytics = null;
            TransferOrb.HideOverlay();
            _sound.PlayTransferComplete();
            _historyStore.Add(record);
            ShowHud(GestureHudPhase.Success, $"{record.DirectionLabel} ✓", record.FileName);
            if (record.Direction == TransferDirection.Received)
            {
                _trayIcon?.ShowBalloonTip(3500, "Aavija • File Received", $"Saved {record.FileName}", WinForms.ToolTipIcon.Info);
                if (record.IsImage && Settings.AutoOpenReceivedImages)
                    TryOpenPath(record.FilePath);
            }
            else if (record.Direction == TransferDirection.Sent)
            {
                _trayIcon?.ShowBalloonTip(2800, "Aavija • File Sent", $"Sent {record.FileName} to {record.PeerName}", WinForms.ToolTipIcon.Info);
            }
        });
        _client.TransferFailed += (name, reason) => Dispatcher.Invoke(() =>
        {
            DesktopAnalytics.TransferFailed(_activeAnalytics);
            _activeAnalytics = null;
            TransferOrb.HideOverlay();
            ShowHud(GestureHudPhase.Failure, "Transfer failed", $"{name}: {reason}");
            _trayIcon?.ShowBalloonTip(3500, "Aavija • Transfer Failed", $"{name}: {reason}", WinForms.ToolTipIcon.Error);
        });
        _client.GestureDetected += g => Dispatcher.Invoke(() =>
        {
            LastGestureText.Text = $"Last gesture: {g}";
            GestureStatusText.Text = g;
            if (g.Contains("GRAB", StringComparison.OrdinalIgnoreCase))
            {
                _sound.PlayEyesClose();
                ShowHud(GestureHudPhase.Closed, "Phone GRAB", "Opening PC hand to pull…");
            }
            else if (g.Contains("RELEASE", StringComparison.OrdinalIgnoreCase))
            {
                _sound.PlayEyesOpen();
                ShowHud(GestureHudPhase.Open, "Phone RELEASE", "Beaming matched item…");
            }
        });

        _gesture.GestureDetected += g => Dispatcher.Invoke(() =>
        {
            GestureStatusText.Text = $"Local: {g} • {DateTime.Now:HH:mm:ss}";
            LastGestureText.Text = $"Last gesture: {(g == "GRAB" ? "GRAB ✊" : "RELEASE 🖐")}";
            if (g == "GRAB")
            {
                _sound.PlayEyesClose();
                ShowHud(GestureHudPhase.Closed, "PC GRAB detected", "Hold steady — RELEASE on phone within 10s");
            }
            else
            {
                _sound.PlayEyesOpen();
                ShowHud(GestureHudPhase.Open, "PC RELEASE detected", "Listening for phone match");
            }
            _client.OnLocalGesture(g);
        });
        _gesture.FrameReady += (bgra, w, h) => Dispatcher.Invoke(() => UpdateCameraPreview(bgra, w, h));
        _gesture.StatusChanged += st => Dispatcher.Invoke(() => { GestureStatusText.Text = st; });
        _gesture.StatusChanged += status => Dispatcher.Invoke(() =>
        {
            GestureStatusText.Text = status;
            GestureHintText.Text = _gesture.SidecarHint ?? "";
            GestureHintText.Visibility = string.IsNullOrWhiteSpace(_gesture.SidecarHint)
                ? Visibility.Collapsed
                : Visibility.Visible;
            RefreshGestureUi();
        });

        _historyStore.Changed += () => Dispatcher.Invoke(RefreshHistoryUi);
    }

    private async void MainWindow_Loaded(object sender, RoutedEventArgs e)
    {
        LoadSettingsIntoUi();
        RefreshHistoryUi();
        RefreshSavedPeers();
        if (SetupGuideBanner is not null)
            SetupGuideBanner.Visibility = Settings.HasSeenSetupGuide || _store.ActivePeer is not null
                ? Visibility.Collapsed : Visibility.Visible;

        // Start incoming TLS listener + make this PC discoverable automatically
        StartIncomingListenerAndAdvertiser(regeneratePin: false);

        // Resume heartbeat for saved paired phone on launch
        var active = _store.ActivePeer;
        if (active is not null)
        {
            var peer = new PhonePeer(active.Id, active.Name, active.Host, active.Port);
            HostBox.Text = active.Host;
            PortBox.Text = active.Port.ToString();
            _client.SetTargetPeer(peer);
            _client.StartHeartbeat(peer, active.TokenHex);
        }

        if (Settings.AutoStartGestureMode)
            StartGestureMode();

        RefreshConnectionBanner();
        RefreshGestureUi();

        _discoveryTimer.Tick += async (_, _) => await RefreshDiscoveryAsync(silent: true);
        _discoveryTimer.Start();
        _discovery.StartContinuous();

        ShareIntegration.RegisterExplorerContextMenu();
        ShareIntegration.StartPipeServer(paths => Dispatcher.Invoke(() => HandleIncomingSharedPaths(paths)), _pipeCts.Token);

        _outboxTimer.Tick += async (_, _) => await ProcessPendingOutboxAsync();
        _outboxTimer.Start();

        await RefreshDiscoveryAsync(silent: false);

        if (App.InitialSharedFiles.Count > 0)
        {
            HandleIncomingSharedPaths(App.InitialSharedFiles);
            App.InitialSharedFiles.Clear();
        }
        else if (_outbox.Items.Count > 0)
        {
            _ = ProcessPendingOutboxAsync();
        }
    }

    private void MainWindow_Closing(object? sender, System.ComponentModel.CancelEventArgs e)
    {
        if (!_isExplicitExit && Settings.MinimizeToTrayOnClose)
        {
            e.Cancel = true;
            Hide();
            _trayIcon?.ShowBalloonTip(1800, "Aavija is still running", "Click the tray icon anytime to send files or adjust Gesture Eye.", WinForms.ToolTipIcon.Info);
            return;
        }

        CleanupBeforeExit();
    }

    private void CleanupBeforeExit()
    {
        DesktopAnalytics.SessionEnded("process_terminated");
        _pipeCts.Cancel();
        _outboxTimer.Stop();
        _discoveryTimer.Stop();
        _discovery.Stop();
        _gesture.Dispose();
        _client.Dispose();
        _advertiser.Dispose();
        _listener?.Dispose();
        if (_hud is not null)
        {
            try { _hud.Close(); } catch { }
            _hud = null;
        }
        if (_desktopWidget is not null)
        {
            try { _desktopWidget.Close(); } catch { }
            _desktopWidget = null;
        }
        if (_trayIcon is not null)
        {
            _trayIcon.Visible = false;
            _trayIcon.Dispose();
            _trayIcon = null;
        }
    }

    // ==================== SYSTEM TRAY ====================

    private void SetupTrayIcon()
    {
        try
        {
            Icon? icon = null;
            try
            {
                var streamInfo = System.Windows.Application.GetResourceStream(
                    new Uri("pack://application:,,,/Assets/app.ico", UriKind.Absolute));
                if (streamInfo is not null)
                    icon = new Icon(streamInfo.Stream);
            }
            catch { }

            if (icon is null)
            {
                var icoPath = Path.Combine(AppContext.BaseDirectory, "Assets", "app.ico");
                icon = File.Exists(icoPath) ? new Icon(icoPath) : SystemIcons.Application;
            }

            var menu = new WinForms.ContextMenuStrip();
            menu.Items.Add("Open Aavija", null, (_, _) => Dispatcher.Invoke(RestoreFromTray));
            menu.Items.Add("Send File…", null, (_, _) => Dispatcher.Invoke(() => { RestoreFromTray(); Push_Click(this, new RoutedEventArgs()); }));
            menu.Items.Add("Capture Screen & Hold", null, (_, _) => Dispatcher.Invoke(CaptureForGestureAuto));
            menu.Items.Add("Toggle Gesture Eye", null, (_, _) => Dispatcher.Invoke(() =>
            {
                if (_gesture.IsRunning) StopGestureMode();
                else StartGestureMode();
            }));
            menu.Items.Add("Toggle Floating Widget", null, (_, _) => Dispatcher.Invoke(ToggleDesktopWidget));
            menu.Items.Add("Open Downloads Folder", null, (_, _) => Dispatcher.Invoke(() => TryOpenPath(Settings.DownloadFolder, createDir: true)));
            menu.Items.Add(new WinForms.ToolStripSeparator());
            menu.Items.Add("Quit Aavija", null, (_, _) => Dispatcher.Invoke(ForceQuit));

            _trayIcon = new WinForms.NotifyIcon
            {
                Icon = icon,
                Text = "Aavija — Gesture AirDrop over Wi-Fi",
                ContextMenuStrip = menu,
                Visible = true,
            };
            _trayIcon.DoubleClick += (_, _) => Dispatcher.Invoke(RestoreFromTray);
        }
        catch { }
    }

    private void RestoreFromTray()
    {
        Show();
        if (WindowState == WindowState.Minimized)
            WindowState = WindowState.Normal;
        Activate();
    }

    private void ForceQuit()
    {
        _isExplicitExit = true;
        Close();
        System.Windows.Application.Current.Shutdown();
    }

    // ==================== CHROME & NAVIGATION ====================

    private void TrayHide_Click(object sender, RoutedEventArgs e) => Hide();
    private void Minimize_Click(object sender, RoutedEventArgs e) => WindowState = WindowState.Minimized;
    private void MaximizeRestore_Click(object sender, RoutedEventArgs e) =>
        WindowState = WindowState == WindowState.Maximized ? WindowState.Normal : WindowState.Maximized;
    private void Close_Click(object sender, RoutedEventArgs e) => Close();

    private void Nav_Checked(object sender, RoutedEventArgs e)
    {
        if (ViewHome is null) return;
        ShowNavigationView(sender as System.Windows.Controls.RadioButton);
    }

    private void ShowNavigationView(System.Windows.Controls.RadioButton? nav)
    {
        if (nav is null) return;
        nav.IsChecked = true;
        ViewHome.Visibility = nav == NavHome ? Visibility.Visible : Visibility.Collapsed;
        ViewDevices.Visibility = nav == NavDevices ? Visibility.Visible : Visibility.Collapsed;
        ViewGesture.Visibility = nav == NavGesture ? Visibility.Visible : Visibility.Collapsed;
        ViewActivity.Visibility = nav == NavActivity ? Visibility.Visible : Visibility.Collapsed;
        ViewSettings.Visibility = nav == NavSettings ? Visibility.Visible : Visibility.Collapsed;
        ViewSetup.Visibility = nav == NavSetup ? Visibility.Visible : Visibility.Collapsed;
    }

    private void GoDevices_Click(object sender, RoutedEventArgs e) => ShowNavigationView(NavDevices);
    private void GoActivity_Click(object sender, RoutedEventArgs e) => ShowNavigationView(NavActivity);
    private void GoSetup_Click(object sender, RoutedEventArgs e) => ShowNavigationView(NavSetup);
    private void GoGesture_Click(object sender, RoutedEventArgs e) => ShowNavigationView(NavGesture);

    private void UpdateGuidePage()
    {
        if (GuideTitle is null) return;
        var page = _guidePages[_guideStep];
        GuideProgress.Text = $"{_guideStep + 1} / {_guidePages.Length}";
        GuideTitle.Text = page.Title;
        GuideBody.Text = page.Body;
        GuideNextButton.Content = page.Action;
        GuideBackButton.Visibility = _guideStep == 0 ? Visibility.Collapsed : Visibility.Visible;

        var onSignInPage = page.Title.StartsWith("Sign in", StringComparison.Ordinal);
        GuideSignInButton.Visibility = onSignInPage ? Visibility.Visible : Visibility.Collapsed;
        GuideSignInStatus.Visibility = onSignInPage ? Visibility.Visible : Visibility.Collapsed;
        if (onSignInPage)
        {
            GuideSignInButton.Content = DesktopAuthService.CurrentUser is null ? "Sign in with Google" : "Sign out";
            GuideSignInStatus.Text = DesktopAuthService.CurrentUser is { } user
                ? $"Signed in as {user.Email}. This is optional and never sent to analytics."
                : DesktopAuthService.IsConfigured
                    ? "Optional. Continue without signing in if you prefer."
                    : "Google sign-in is not configured in this build. You can continue without it.";
        }
    }

    private async void GuideSignIn_Click(object sender, RoutedEventArgs e)
    {
        if (DesktopAuthService.CurrentUser is not null)
        {
            DesktopAuthService.SignOut();
            UpdateGuidePage();
            return;
        }
        GuideSignInButton.IsEnabled = false;
        GuideSignInStatus.Text = "Waiting for your browser…";
        try
        {
            await DesktopAuthService.SignInAsync();
        }
        finally
        {
            GuideSignInButton.IsEnabled = true;
            UpdateGuidePage();
        }
    }

    private void GuideNext_Click(object sender, RoutedEventArgs e)
    {
        if (_guideStep == _guidePages.Length - 1)
        {
            Settings.HasSeenSetupGuide = true;
            _settingsStore.Save();
            GuideFlowCard.Visibility = Visibility.Collapsed;
            return;
        }
        _guideStep++;
        UpdateGuidePage();
    }

    private void GuideBack_Click(object sender, RoutedEventArgs e)
    {
        _guideStep = Math.Max(0, _guideStep - 1);
        UpdateGuidePage();
    }

    private void GuideSkip_Click(object sender, RoutedEventArgs e)
    {
        Settings.HasSeenSetupGuide = true;
        _settingsStore.Save();
        GuideFlowCard.Visibility = Visibility.Collapsed;
        ShowNavigationView(NavHome);
    }

    private void StartGuideParticleAnimation()
    {
        var animation = new System.Windows.Media.Animation.DoubleAnimation(-8, 8, TimeSpan.FromSeconds(4))
        {
            AutoReverse = true,
            RepeatBehavior = System.Windows.Media.Animation.RepeatBehavior.Forever,
        };
        GuideParticles.BeginAnimation(System.Windows.Media.TranslateTransform.XProperty, animation);
    }

    private void DismissSetupBanner_Click(object sender, RoutedEventArgs e)
    {
        Settings.HasSeenSetupGuide = true;
        _settingsStore.Save();
        if (SetupGuideBanner is not null) SetupGuideBanner.Visibility = Visibility.Collapsed;
    }

    private void MainWindow_PreviewKeyDown(object sender, System.Windows.Input.KeyEventArgs e)
    {
        if (Keyboard.Modifiers == ModifierKeys.Control && e.Key == Key.O)
        {
            e.Handled = true;
            Push_Click(sender, new RoutedEventArgs());
        }
        else if (Keyboard.Modifiers == (ModifierKeys.Control | ModifierKeys.Shift) && e.Key == Key.V)
        {
            e.Handled = true;
            SendClipboard_Click(sender, new RoutedEventArgs());
        }
        else if (Keyboard.Modifiers == (ModifierKeys.Control | ModifierKeys.Shift) && e.Key == Key.S)
        {
            e.Handled = true;
            CaptureScreen_Click(sender, new RoutedEventArgs());
        }
        else if (Keyboard.Modifiers == (ModifierKeys.Control | ModifierKeys.Shift) && e.Key == Key.W)
        {
            e.Handled = true;
            CaptureActiveWindow_Click(sender, new RoutedEventArgs());
        }
        else if (e.Key == Key.F5)
        {
            e.Handled = true;
            _ = RefreshDiscoveryAsync(silent: false);
        }
    }

    // ==================== DRAG & DROP ====================

    private void Window_PreviewDragEnter(object sender, System.Windows.DragEventArgs e)
    {
        UpdateDragEffects(e, showCurtain: true);
    }

    private void Window_PreviewDragOver(object sender, System.Windows.DragEventArgs e)
    {
        UpdateDragEffects(e, showCurtain: false);
    }

    private void UpdateDragEffects(System.Windows.DragEventArgs e, bool showCurtain)
    {
        if (e.Data.GetDataPresent(System.Windows.DataFormats.FileDrop))
        {
            e.Effects = System.Windows.DragDropEffects.Copy;
            e.Handled = true;
            if (showCurtain)
            {
                bool holdMode = DropModeHoldRadio.IsChecked == true;
                DragCurtainSubText.Text = holdMode
                    ? "Release to hold file in hand for Gesture Mode"
                    : "Release to send immediately to your phone";
                DragCurtain.Visibility = Visibility.Visible;
            }
        }
        else
        {
            e.Effects = System.Windows.DragDropEffects.None;
            e.Handled = true;
        }
    }

    private void Window_PreviewDragLeave(object sender, System.Windows.DragEventArgs e)
    {
        var pos = e.GetPosition(this);
        if (pos.X <= 0 || pos.Y <= 0 || pos.X >= ActualWidth || pos.Y >= ActualHeight)
            DragCurtain.Visibility = Visibility.Collapsed;
    }

    private async void Window_PreviewDrop(object sender, System.Windows.DragEventArgs e)
    {
        DragCurtain.Visibility = Visibility.Collapsed;
        if (!e.Data.GetDataPresent(System.Windows.DataFormats.FileDrop)) return;
        if (e.Data.GetData(System.Windows.DataFormats.FileDrop) is not string[] files || files.Length == 0) return;

        var validFiles = files.Where(File.Exists).ToList();
        if (validFiles.Count == 0) return;

        if (DropModeHoldRadio.IsChecked == true)
        {
            if (_client.StageFileFromPath(validFiles[0], out var err, isScreenshot: false))
            {
                if (Settings.GestureModeFollowsHold && !_gesture.IsRunning)
                    StartGestureMode();
            }
            else if (err is not null)
            {
                SetStatus(err);
            }
            return;
        }

        if (!TryResolveTargetPeer(out var peer, out var warn))
        {
            SetStatus(warn);
            ShowNavigationView(NavDevices);
            return;
        }

        foreach (var file in validFiles)
        {
            await _client.PushFileAsync(peer, file);
        }
    }

    // ==================== DISCOVERY & PAIRING ====================

    private async Task RefreshDiscoveryAsync(bool silent)
    {
        if (!silent) SetStatus("Looking for your phone…");
        await _discovery.StartAsync();

        _discoveredPeers = _discovery.Peers.ToList();
        _activeSharePopup?.UpdateDevices(_discoveredPeers, _store.Peers);
        RefreshDesktopWidget();
        if (_outbox.Items.Count > 0)
            _ = ProcessPendingOutboxAsync();
        _suppressUiEvents = true;
        PhoneCombo.Items.Clear();
        foreach (var p in _discoveredPeers)
        {
            var isPaired = _store.Find(p.Id) is not null;
            PhoneCombo.Items.Add($"{p.Name} ({p.Host}:{p.Port}){(isPaired ? "  • Paired" : "")}");

            // Update saved peer IP/port silently if DHCP changed
            if (isPaired)
                _store.UpdateEndpoint(p.Id, p.Host, p.Port);
        }

        if (PhoneCombo.Items.Count > 0)
        {
            int activeIdx = _discoveredPeers.FindIndex(p => string.Equals(p.Id, _store.ActivePeerId, StringComparison.OrdinalIgnoreCase));
            PhoneCombo.SelectedIndex = activeIdx >= 0 ? activeIdx : 0;
            ApplySelectedPhoneToFields(PhoneCombo.SelectedIndex);
        }
        _suppressUiEvents = false;

        RefreshSavedPeers();
        RefreshConnectionBanner();
        if (!silent)
        {
            SetStatus(_discoveredPeers.Count > 0
                ? $"Found {_discoveredPeers.Count} phone(s) nearby."
                : "No phones found yet. Open Aavija on your phone and make sure it's on the same Wi-Fi.");
        }
    }

    private void PhoneCombo_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (_suppressUiEvents) return;
        ApplySelectedPhoneToFields(PhoneCombo.SelectedIndex);
    }

    private void ApplySelectedPhoneToFields(int index)
    {
        if (index < 0 || index >= _discoveredPeers.Count) return;
        var peer = _discoveredPeers[index];
        HostBox.Text = peer.Host;
        PortBox.Text = peer.Port.ToString();
        _client.SetTargetPeer(peer);

        var saved = _store.Find(peer.Id);
        if (saved is not null)
        {
            _store.ActivePeerId = saved.Id;
            _store.Save();
            _client.StartHeartbeat(peer, saved.TokenHex);
        }
        else
        {
            _client.StartPollingForPair(peer);
        }
        RefreshConnectionBanner();
    }

    private void RefreshDiscovery_Click(object sender, RoutedEventArgs e) => _ = RefreshDiscoveryAsync(silent: false);

    private PhonePeer ManualOrSelectedPeer()
    {
        int idx = PhoneCombo.SelectedIndex;
        if (idx >= 0 && idx < _discoveredPeers.Count)
        {
            var sel = _discoveredPeers[idx];
            if (string.Equals(sel.Host, HostBox.Text.Trim(), StringComparison.OrdinalIgnoreCase)
                && int.TryParse(PortBox.Text, out int parsedPort) && parsedPort == sel.Port)
            {
                return sel;
            }
        }
        var host = HostBox.Text.Trim();
        int port = int.TryParse(PortBox.Text.Trim(), out var p) ? p : 0;
        var matchedSaved = _store.Peers.FirstOrDefault(x => string.Equals(x.Host, host, StringComparison.OrdinalIgnoreCase));
        var id = matchedSaved?.Id ?? host;
        var name = matchedSaved?.Name ?? host;
        return new PhonePeer(id, name, host, port);
    }

    private bool TryResolveTargetPeer(out PhonePeer peer, out string error)
    {
        peer = ManualOrSelectedPeer();
        if (string.IsNullOrWhiteSpace(peer.Host) || peer.Port <= 0)
        {
            var active = _store.ActivePeer;
            if (active is not null && active.Port > 0)
            {
                peer = new PhonePeer(active.Id, active.Name, active.Host, active.Port);
                error = "";
                return true;
            }
            error = "Choose a phone in Devices & Pair first.";
            return false;
        }
        if (_store.Find(peer.Id) is null)
        {
            error = $"Connect to {peer.Name} first (Devices & Pair > Connect & Show PIN).";
            return false;
        }
        error = "";
        return true;
    }

    private void Pair_Click(object sender, RoutedEventArgs e)
    {
        var peer = ManualOrSelectedPeer();
        if (string.IsNullOrWhiteSpace(peer.Host) || peer.Port <= 0)
        {
            SetStatus("Pick your phone from the list, or open Advanced connection details if needed.");
            ShowNavigationView(NavDevices);
            return;
        }

        var pin = PinBox.Text.Trim();
        if (pin.Length != 6 || !pin.All(char.IsDigit))
        {
            pin = RandomNumberGenerator.GetInt32(100000, 1000000).ToString();
            PinBox.Text = pin;
        }
        var reqId = string.IsNullOrWhiteSpace(RequestIdBox.Text) ? Guid.NewGuid().ToString("N")[..8] : RequestIdBox.Text.Trim();

        ShowPinBanner(pin, $"On your phone ({peer.Name}), type this code and tap Submit.");
        _client.SetTargetPeer(peer);
        _client.StartPairRetryLoop(peer, pin, reqId);
        SetStatus($"Waiting for confirmation on {peer.Name}…");
    }

    private void ShowPinBanner(string pin, string instruction)
    {
        _currentPin = pin;
        PinDisplayText.Text = pin.Length == 6 ? $"{pin[..3]} {pin[3..]}" : pin;
        PinInstructionText.Text = instruction + " (Code active for 2 minutes.)";
        PinBannerCard.Visibility = Visibility.Visible;
        if (SetupGuideBanner is not null) SetupGuideBanner.Visibility = Visibility.Collapsed;
    }

    private void HidePinBanner()
    {
        _currentPin = "";
        PinBannerCard.Visibility = Visibility.Collapsed;
    }

    private void CopyPin_Click(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrEmpty(_currentPin)) return;
        System.Windows.Clipboard.SetText(_currentPin);
        SetStatus("Code copied.");
    }

    private void CancelPair_Click(object sender, RoutedEventArgs e)
    {
        _client.StopPairRetryLoop();
        HidePinBanner();
        SetStatus("Pairing cancelled.");
    }

    private void Unpair_Click(object sender, RoutedEventArgs e)
    {
        var active = _store.ActivePeer;
        if (active is null) return;
        ForgetPeer(active.Id);
    }

    private void ConnectSavedPeer_Click(object sender, RoutedEventArgs e)
    {
        if ((sender as FrameworkElement)?.Tag is not string id) return;
        var saved = _store.Find(id);
        if (saved is null) return;

        _store.ActivePeerId = saved.Id;
        _store.Save();
        HostBox.Text = saved.Host;
        PortBox.Text = saved.Port.ToString();
        var peer = new PhonePeer(saved.Id, saved.Name, saved.Host, saved.Port);
        _client.SetTargetPeer(peer);
        _client.StartHeartbeat(peer, saved.TokenHex);
        RefreshConnectionBanner();
        SetStatus($"Connecting to {saved.Name}…");
    }

    private void ForgetSavedPeer_Click(object sender, RoutedEventArgs e)
    {
        if ((sender as FrameworkElement)?.Tag is not string id) return;
        ForgetPeer(id);
    }

    private void ForgetPeer(string id)
    {
        _client.StopHeartbeat();
        _client.ClearStagedFile();
        _store.Forget(id);
        RefreshSavedPeers();
        RefreshConnectionBanner();
        SetStatus("Phone disconnected.");
    }

    private void RefreshSavedPeers()
    {
        var rows = _store.Peers
            .Select(p => new SavedPeerRow(p.Id, p.Name, $"{p.Host}:{p.Port}"))
            .ToList();
        SavedPeersList.ItemsSource = rows;
        NoSavedPeersText.Visibility = rows.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
        UnpairButton.Visibility = _store.ActivePeer is not null ? Visibility.Visible : Visibility.Collapsed;
    }

    // ==================== TRANSFERS & ACTIONS ====================

    private async void Push_Click(object sender, RoutedEventArgs e)
    {
        if (!TryResolveTargetPeer(out var peer, out var warn))
        {
            SetStatus(warn);
            ShowNavigationView(NavDevices);
            return;
        }
        var dlg = new Microsoft.Win32.OpenFileDialog { Multiselect = true, Title = "Send file(s) to Phone" };
        if (dlg.ShowDialog() != true) return;
        foreach (var file in dlg.FileNames)
            await _client.PushFileAsync(peer, file);
    }

    private async void Pull_Click(object sender, RoutedEventArgs e)
    {
        if (!TryResolveTargetPeer(out var peer, out var warn))
        {
            SetStatus(warn);
            return;
        }
        SetStatus("Checking phone queue…");
        var path = await _client.PullFileAsync(peer, Settings.DownloadFolder);
        if (path is not null)
            SetStatus($"Saved to {path}");
    }

    private void HoldFile_Click(object sender, RoutedEventArgs e)
    {
        var dlg = new Microsoft.Win32.OpenFileDialog { Title = "Hold a file for Gesture Mode" };
        if (dlg.ShowDialog() != true) return;
        if (_client.StageFileFromPath(dlg.FileName, out var err, isScreenshot: false))
        {
            if (Settings.GestureModeFollowsHold && !_gesture.IsRunning)
                StartGestureMode();
        }
        else if (err is not null)
        {
            SetStatus(err);
        }
    }

    private void CaptureScreen_Click(object sender, RoutedEventArgs e)
    {
        CaptureAndHandle(ScreenshotMode.EntireScreen, forceHold: true);
    }

    private void CaptureActiveWindow_Click(object sender, RoutedEventArgs e)
    {
        CaptureAndHandle(ScreenshotMode.ActiveApp, forceHold: true);
    }

    private void CaptureForGestureAuto()
    {
        ShowHud(GestureHudPhase.Capturing, "Capturing…", Settings.ScreenshotMode == ScreenshotMode.ActiveApp ? "Active window" : "Full desktop", autoHide: false);
        CaptureAndHandle(Settings.ScreenshotMode, forceHold: true);
    }

    private void CaptureAndHandle(ScreenshotMode mode, bool forceHold)
    {
        try
        {
            var result = mode == ScreenshotMode.ActiveApp
                ? ScreenshotCapture.CaptureActiveWindow(Settings.ScreenshotFolder)
                : ScreenshotCapture.CaptureScreen(Settings.ScreenshotFolder);

            _sound.PlayScreenshot();
            if (forceHold || _gesture.IsRunning)
            {
                _client.StageFileFromPath(result.FilePath, out _, isScreenshot: true);
                ShowHud(GestureHudPhase.Closed, "Screenshot Ready", $"{result.Description} • RELEASE on phone to send");
            }
            SetStatus($"Captured {result.Description} ({Protocol.FormatBytes(result.SizeBytes)})");
        }
        catch (Exception ex)
        {
            SetStatus($"Screenshot failed: {ex.Message}");
            ShowHud(GestureHudPhase.Failure, "Capture failed", ex.Message);
        }
    }

    private async void SendStagedNow_Click(object sender, RoutedEventArgs e)
    {
        if (!TryResolveTargetPeer(out var peer, out var warn))
        {
            SetStatus(warn);
            ShowNavigationView(NavDevices);
            return;
        }
        await _client.PushQueuedAsync(peer);
    }

    private void ClearStaged_Click(object sender, RoutedEventArgs e)
    {
        _client.ClearStagedFile();
        SetStatus("Cleared held file.");
    }

    private async void SendClipboard_Click(object sender, RoutedEventArgs e)
    {
        if (!TryResolveTargetPeer(out var peer, out var warn))
        {
            SetStatus(warn);
            ShowNavigationView(NavDevices);
            return;
        }

        try
        {
            if (System.Windows.Clipboard.ContainsFileDropList())
            {
                var files = System.Windows.Clipboard.GetFileDropList().Cast<string>().Where(File.Exists).ToList();
                if (files.Count == 0) { SetStatus("Clipboard files are unavailable."); return; }
                foreach (var f in files)
                    await _client.PushFileAsync(peer, f);
                return;
            }

            if (System.Windows.Clipboard.ContainsImage())
            {
                var source = System.Windows.Clipboard.GetImage();
                if (source is null) { SetStatus("Clipboard image is empty."); return; }
                var encoder = new PngBitmapEncoder();
                encoder.Frames.Add(BitmapFrame.Create(source));
                using var ms = new MemoryStream();
                encoder.Save(ms);
                var name = $"Clipboard-{DateTime.Now:yyyy-MM-dd-HHmmss}.png";
                await _client.PushBytesAsync(peer, name, ms.ToArray());
                return;
            }

            if (System.Windows.Clipboard.ContainsText())
            {
                var txt = System.Windows.Clipboard.GetText();
                if (string.IsNullOrWhiteSpace(txt)) { SetStatus("Clipboard text is empty."); return; }
                var bytes = System.Text.Encoding.UTF8.GetBytes(txt);
                var name = $"Clipboard-{DateTime.Now:yyyy-MM-dd-HHmmss}.txt";
                await _client.PushBytesAsync(peer, name, bytes);
                return;
            }

            SetStatus("Clipboard has no file, image, or text to send.");
        }
        catch (Exception ex)
        {
            SetStatus($"Clipboard send failed: {ex.Message}");
        }
    }

    // ==================== GESTURE EYE & HUD ====================

    private void QuickGestureToggle_Click(object sender, RoutedEventArgs e)
    {
        if (QuickGestureToggle.IsChecked == true) StartGestureMode();
        else StopGestureMode();
    }

    private void StartGesture_Click(object sender, RoutedEventArgs e) => StartGestureMode();
    private void StopGesture_Click(object sender, RoutedEventArgs e) => StopGestureMode();

    private void StartGestureMode()
    {
        if (!Settings.CameraPermissionGranted)
        {
            var result = System.Windows.MessageBox.Show(
                "Aavija uses your camera only to detect hand gestures (fist = grab, open palm = send).\n\n" +
                "• Camera runs only when Gesture Eye is on\n" +
                "• No video is saved or uploaded\n" +
                "• You can turn it off anytime\n\nAllow camera access for Gesture Eye?",
                "Allow Camera for Gestures",
                MessageBoxButton.YesNo,
                MessageBoxImage.Information);
            if (result != MessageBoxResult.Yes)
            {
                SetStatus("Gesture Eye needs camera permission. You can still send files with buttons or drag & drop.");
                RefreshGestureUi();
                return;
            }
            Settings.CameraPermissionGranted = true;
            _settingsStore.Save();
        }

        _gesture.Start();
        _client.SetGestureMode(true);
        _sound.PlayEyesOpen();
        ShowHud(GestureHudPhase.Open, "Gesture Eye Active", _gesture.Status);
        RefreshGestureUi();
        _ = WarmupCameraPermissionAsync();
    }

    private async Task WarmupCameraPermissionAsync()
    {
        try
        {
            var capture = new Windows.Media.Capture.MediaCapture();
            await capture.InitializeAsync(new Windows.Media.Capture.MediaCaptureInitializationSettings
            {
                StreamingCaptureMode = Windows.Media.Capture.StreamingCaptureMode.Video
            });
            capture.Dispose();
        }
        catch (UnauthorizedAccessException)
        {
            Dispatcher.Invoke(() => System.Windows.MessageBox.Show(
                "Aavija needs camera access for Gesture Eye.\n\nOpen Windows Settings > Privacy & security > Camera and allow Desktop apps (and Aavija) to use the camera, then try again.",
                "Camera permission needed",
                MessageBoxButton.OK,
                MessageBoxImage.Information));
        }
        catch { /* camera may already be in use by gesture engine; ignore */ }
    }

    private void StopGestureMode()
    {
        _gesture.Stop();
        _client.SetGestureMode(false);
        _sound.PlayEyesClose();
        _hud?.Hide();
        RefreshGestureUi();
    }

    private void SimGrab_Click(object sender, RoutedEventArgs e)
    {
        if (!_gesture.IsRunning) StartGestureMode();
        _gesture.TriggerManualGesture("GRAB");
    }

    private void SimRelease_Click(object sender, RoutedEventArgs e)
    {
        if (!_gesture.IsRunning) StartGestureMode();
        _gesture.TriggerManualGesture("RELEASE");
    }

    private void CopyPipCommand_Click(object sender, RoutedEventArgs e)
    {
        System.Windows.Clipboard.SetText("pip install mediapipe opencv-python");
        SetStatus("Copied: pip install mediapipe opencv-python");
    }

    private void ScreenshotMode_Checked(object sender, RoutedEventArgs e)
    {
        if (_suppressUiEvents) return;
        Settings.ScreenshotMode = TargetActiveWindowRadio.IsChecked == true
            ? ScreenshotMode.ActiveApp
            : ScreenshotMode.EntireScreen;
        _settingsStore.Save();
    }

    private void ShowHud(GestureHudPhase phase, string title, string detail, bool autoHide = true)
    {
        if (!Settings.ShowFloatingEyeHud) return;
        _hud ??= new FloatingHudWindow();
        _hud.ShowPhase(phase, title, detail, autoHide);
    }

    private long _lastPreviewMs;
    private void UpdateCameraPreview(byte[] bgra, int w, int h)
    {
        var now = Environment.TickCount64;
        if (now - _lastPreviewMs < 100) return; // ~10 fps preview
        _lastPreviewMs = now;
        try
        {
            var bmp = System.Windows.Media.Imaging.BitmapSource.Create(
                w, h, 96, 96, System.Windows.Media.PixelFormats.Bgra32, null, bgra, w * 4);
            bmp.Freeze();
            CameraPreviewImage.Source = bmp;
            CameraPreviewLabel.Text = _gesture.IsRunning ? $"Live camera • Last: {_gesture.LastGesture}" : "Camera preview";
        }
        catch { }
    }

    // ==================== LISTENER & ADVERTISER ====================

    private void StartIncomingListenerAndAdvertiser(bool regeneratePin)
    {
        if (regeneratePin) _listenerStore.ClearPin();
        var (pin, _) = _listenerStore.GetOrCreatePin(TimeSpan.FromMinutes(2));
        _pinExpiresUtc = DateTimeOffset.UtcNow.AddMinutes(2);
        ListenerPinBox.Text = pin;

        if (_listener is null)
        {
            _listener = new DesktopListener(_listenerStore, () => Settings.DownloadFolder);
            _listener.StatusChanged += msg => Dispatcher.Invoke(() => SetStatus(msg));
            _listener.PairPinRequested += (peerName, p) => Dispatcher.Invoke(() =>
            {
                // Keep active visible PIN to avoid multiple codes at once.
                if (PinBannerCard.Visibility == Visibility.Visible && !string.IsNullOrEmpty(_currentPin) && DateTimeOffset.UtcNow < _pinExpiresUtc)
                {
                    ListenerPinBox.Text = _currentPin;
                    return;
                }
                ListenerPinBox.Text = p;
                _pinExpiresUtc = DateTimeOffset.UtcNow.AddMinutes(2);
                ShowPinBanner(p, $"On your phone ({peerName}), type this code and tap Submit.");
                ShowNavigationView(NavDevices);
            });
            _listener.FileReceived += rec => Dispatcher.Invoke(() =>
            {
                // The listener emits this only after the hash was verified and
                // the file was moved to its final path.
                var token = DesktopAnalytics.TransferStarted("received", "android", "windows", rec.FileName, rec.SizeBytes);
                DesktopAnalytics.TransferSucceeded(token, "receiver_commit");
                _sound.PlayTransferComplete();
                _historyStore.Add(rec);
                if (rec.IsImage && Settings.AutoOpenReceivedImages)
                    TryOpenPath(rec.FilePath);
            });
        }

        _listener.Start(0);
        _advertiser.Start(Environment.MachineName, _listener.Port, Environment.MachineName);
        ListenerStatusText.Text = $"Visible on Wi-Fi as \"{Environment.MachineName}\" • ready for your phone to connect";
    }

    private void StartListener_Click(object sender, RoutedEventArgs e) =>
        StartIncomingListenerAndAdvertiser(regeneratePin: true);

    private void StopListener_Click(object sender, RoutedEventArgs e)
    {
        _advertiser.Stop();
        _listener?.Stop();
        ListenerStatusText.Text = "Not visible right now. Turn visibility back on when you want your phone to find this PC.";
        SetStatus("This PC is paused and won't appear on your phone until you turn visibility back on.");
    }

    // ==================== UI REFRESH HELPERS ====================

    private void RefreshConnectionBanner()
    {
        var active = _store.ActivePeer;
        if (active is null)
        {
            TopLinkDot.Fill = new SolidColorBrush(System.Windows.Media.Color.FromRgb(0x38, 0xBD, 0xF8));
            TopLinkText.Text = _discoveredPeers.Count > 0
                ? $"{_discoveredPeers.Count} phone(s) found nearby"
                : "Looking for your phone on Wi-Fi…";

            HeroBadgeText.Text = "READY TO CONNECT";
            HeroBadgeText.Foreground = new SolidColorBrush(System.Windows.Media.Color.FromRgb(0x38, 0xBD, 0xF8));
            HeroPhoneTitle.Text = _discoveredPeers.Count > 0 ? "Your phone is nearby" : "Connect your phone";
            HeroEndpointText.Text = _discoveredPeers.Count > 0 ? "One tap to connect" : "Same Wi-Fi needed";
            HeroSubtitleText.Text = _discoveredPeers.Count > 0
                ? "We found a phone on your Wi-Fi. Click Pair Device, then confirm the 6-digit code on your phone."
                : "Open Aavija on your phone and connect both devices to the same Wi-Fi. They'll find each other automatically.";
            HeroGoPairBtn.Visibility = Visibility.Visible;
            HeroPullBtn.Visibility = Visibility.Collapsed;
            return;
        }

        bool reachable = _client.IsReachable;
        var emerald = System.Windows.Media.Color.FromRgb(0x10, 0xB9, 0x81);
        var amber = System.Windows.Media.Color.FromRgb(0xF5, 0x9E, 0x0B);
        var color = reachable ? emerald : amber;

        TopLinkDot.Fill = new SolidColorBrush(color);
        TopLinkText.Text = reachable ? $"Connected to {active.Name}" : $"Paired • {active.Name} offline";

        HeroBadgeText.Text = reachable ? "LIVE LINK" : "OFFLINE";
        HeroBadgeText.Foreground = new SolidColorBrush(color);
        HeroPhoneTitle.Text = active.Name;
        HeroEndpointText.Text = reachable ? "Connected over your local Wi-Fi" : "Saved phone • not nearby right now";
        HeroSubtitleText.Text = reachable
            ? (_client.RemoteGestureGate
                ? "Gesture Mode is on — make a fist to grab and open your palm to send."
                : "Ready to share. Drop a file here, capture your screen, or pull photos from your phone.")
            : $"Open Aavija on {active.Name} and make sure it's on the same Wi-Fi. We'll reconnect automatically.";
        HeroGoPairBtn.Visibility = Visibility.Collapsed;
        HeroPullBtn.Visibility = Visibility.Visible;
    }

    private void RefreshStagedCard(StagedPayload? staged)
    {
        if (staged is null)
        {
            StagedFileCard.Visibility = Visibility.Collapsed;
            StagedPreviewImage.Source = null;
            return;
        }

        StagedFileCard.Visibility = Visibility.Visible;
        StagedFileNameText.Text = staged.FileName;
        StagedFileMetaText.Text = $"{Protocol.FormatBytes(staged.SizeBytes)} • Held for 10s RELEASE handshake";
        StagedPreviewImage.Source = TryLoadThumbnail(staged.FilePath);
    }

    private static BitmapImage? TryLoadThumbnail(string? path)
    {
        if (string.IsNullOrWhiteSpace(path) || !File.Exists(path)) return null;
        var ext = Path.GetExtension(path).ToLowerInvariant();
        if (ext is not (".png" or ".jpg" or ".jpeg" or ".bmp" or ".webp")) return null;
        try
        {
            var bmp = new BitmapImage();
            bmp.BeginInit();
            bmp.CacheOption = BitmapCacheOption.OnLoad;
            bmp.DecodePixelWidth = 140;
            bmp.UriSource = new Uri(path, UriKind.Absolute);
            bmp.EndInit();
            bmp.Freeze();
            return bmp;
        }
        catch
        {
            return null;
        }
    }

    private void RefreshGestureUi()
    {
        _suppressUiEvents = true;
        QuickGestureToggle.IsChecked = _gesture.IsRunning;
        RailGestureSubText.Text = _gesture.IsRunning ? "Listening" : "Off";
        RailGestureSubText.Foreground = new SolidColorBrush(_gesture.IsRunning
            ? System.Windows.Media.Color.FromRgb(0x00, 0xE5, 0xFF)
            : System.Windows.Media.Color.FromRgb(0x64, 0x74, 0x8B));
        _suppressUiEvents = false;
    }

    private void RefreshHistoryUi()
    {
        var items = _historyStore.Items;
        var sentBrush = new SolidColorBrush(System.Windows.Media.Color.FromRgb(0x00, 0xE5, 0xFF));
        var recvBrush = new SolidColorBrush(System.Windows.Media.Color.FromRgb(0x10, 0xB9, 0x81));

        var rows = items.Select(r =>
        {
            var fileState = !r.Succeeded ? "Failed"
                : (!string.IsNullOrWhiteSpace(r.FilePath) && File.Exists(r.FilePath) ? "Available" : "Deleted / Moved");
            return new HistoryRow(
                r.FileName,
                $"{r.DirectionLabel} • {r.FormattedSize} • {r.PeerName} • {r.FormattedTime} • {fileState}",
                r.FilePath,
                r.Direction == TransferDirection.Sent ? "↑" : "↓",
                r.Direction == TransferDirection.Sent ? sentBrush : recvBrush);
        }).ToList();

        HistoryItemsControl.ItemsSource = rows;
        EmptyHistoryText.Visibility = rows.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
        RefreshDesktopWidget();

        ActivityCountBadge.Visibility = rows.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
        ActivityCountText.Text = rows.Count.ToString();

        var latest = items.FirstOrDefault();
        if (latest is not null)
        {
            HomeLastTransferTitle.Text = $"{latest.DirectionLabel}: {latest.FileName}";
            HomeLastTransferSub.Text = $"{latest.FormattedSize} • {latest.PeerName} • {latest.FormattedTime}";
            HomeOpenLatestBtn.Tag = latest.FilePath;
            HomeOpenLatestBtn.Visibility = !string.IsNullOrWhiteSpace(latest.FilePath) && File.Exists(latest.FilePath)
                ? Visibility.Visible
                : Visibility.Collapsed;
        }
        else
        {
            HomeLastTransferTitle.Text = "No transfers in this session yet";
            HomeLastTransferSub.Text = "Received files save automatically to your Downloads\\GestureShare folder.";
            HomeOpenLatestBtn.Visibility = Visibility.Collapsed;
        }
    }

    // ==================== SETTINGS ====================

    private void LoadSettingsIntoUi()
    {
        _suppressUiEvents = true;
        DownloadFolderBox.Text = Settings.DownloadFolder;
        ScreenshotFolderBox.Text = Settings.ScreenshotFolder;
        SoundToggle.IsChecked = Settings.SoundEffectsEnabled;
        NotificationsToggle.IsChecked = Settings.NotificationsEnabled;
        AutoDiscoveryToggle.IsChecked = Settings.AutoDiscoveryEnabled;
        ScreenCaptureToggle.IsChecked = Settings.ScreenCaptureEnabled;
        SensitivityCombo.SelectedIndex = Settings.GestureSensitivity switch
        {
            "Fast" => 0,
            "Precise" => 2,
            _ => 1,
        };
        MaxFileSizeCombo.SelectedIndex = Settings.MaxFileSizeMb switch
        {
            50 => 0,
            500 => 2,
            1024 => 3,
            0 => 4,
            _ => 1,
        };
        HudToggle.IsChecked = Settings.ShowFloatingEyeHud;
        AutoOpenImagesToggle.IsChecked = Settings.AutoOpenReceivedImages;
        TrayCloseToggle.IsChecked = Settings.MinimizeToTrayOnClose;
        AutoGestureToggle.IsChecked = Settings.AutoStartGestureMode;
        StartWithWindowsToggle.IsChecked = IsStartupEnabled();
        AnalyticsToggle.IsChecked = Settings.UsageAnalyticsEnabled;
        TargetEntireScreenRadio.IsChecked = Settings.ScreenshotMode == ScreenshotMode.EntireScreen;
        TargetActiveWindowRadio.IsChecked = Settings.ScreenshotMode == ScreenshotMode.ActiveApp;
        _suppressUiEvents = false;
    }

    private void SettingsToggle_Click(object sender, RoutedEventArgs e)
    {
        if (_suppressUiEvents) return;
        Settings.SoundEffectsEnabled = SoundToggle.IsChecked == true;
        Settings.NotificationsEnabled = NotificationsToggle.IsChecked == true;
        var prevDiscovery = Settings.AutoDiscoveryEnabled;
        Settings.AutoDiscoveryEnabled = AutoDiscoveryToggle.IsChecked == true;
        Settings.ScreenCaptureEnabled = ScreenCaptureToggle.IsChecked == true;
        Settings.ShowFloatingEyeHud = HudToggle.IsChecked == true;
        Settings.AutoOpenReceivedImages = AutoOpenImagesToggle.IsChecked == true;
        Settings.MinimizeToTrayOnClose = TrayCloseToggle.IsChecked == true;
        Settings.AutoStartGestureMode = AutoGestureToggle.IsChecked == true;
        Settings.UsageAnalyticsEnabled = AnalyticsToggle.IsChecked == true;
        DesktopAnalytics.SetEnabled(Settings.UsageAnalyticsEnabled);
        _settingsStore.Save();
        if (prevDiscovery != Settings.AutoDiscoveryEnabled)
        {
            if (Settings.AutoDiscoveryEnabled) _discovery.StartContinuous();
            else _discovery.Stop();
        }
        SetStatus("Preferences saved.");
    }

    private void SensitivityCombo_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (_suppressUiEvents) return;
        if (SensitivityCombo.SelectedItem is ComboBoxItem item && item.Content is string label)
        {
            Settings.GestureSensitivity = label;
            _settingsStore.Save();
            SetStatus($"Gesture sensitivity set to {label}.");
        }
    }

    private void MaxFileSizeCombo_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (_suppressUiEvents) return;
        if (MaxFileSizeCombo.SelectedItem is ComboBoxItem item &&
            item.Tag is string tag &&
            int.TryParse(tag, out var mb))
        {
            Settings.MaxFileSizeMb = mb;
            _settingsStore.Save();
            var label = mb <= 0 ? "Unlimited" : (mb == 1024 ? "1 GB" : $"{mb} MB");
            SetStatus($"Max file size limit set to {label}.");
        }
    }

    private void ChooseDownloadFolder_Click(object sender, RoutedEventArgs e)
    {
        using var dlg = new WinForms.FolderBrowserDialog { SelectedPath = Settings.DownloadFolder };
        if (dlg.ShowDialog() == WinForms.DialogResult.OK)
        {
            Settings.DownloadFolder = dlg.SelectedPath;
            DownloadFolderBox.Text = dlg.SelectedPath;
            _settingsStore.Save();
            SetStatus($"Downloads folder updated to {dlg.SelectedPath}");
        }
    }

    private void ChooseScreenshotFolder_Click(object sender, RoutedEventArgs e)
    {
        using var dlg = new WinForms.FolderBrowserDialog { SelectedPath = Settings.ScreenshotFolder };
        if (dlg.ShowDialog() == WinForms.DialogResult.OK)
        {
            Settings.ScreenshotFolder = dlg.SelectedPath;
            ScreenshotFolderBox.Text = dlg.SelectedPath;
            _settingsStore.Save();
            SetStatus($"Screenshots folder updated to {dlg.SelectedPath}");
        }
    }

    private void OpenDownloadFolder_Click(object sender, RoutedEventArgs e) => TryOpenPath(Settings.DownloadFolder, createDir: true);
    private void OpenScreenshotFolder_Click(object sender, RoutedEventArgs e) => TryOpenPath(Settings.ScreenshotFolder, createDir: true);

    private void OpenLatestTransfer_Click(object sender, RoutedEventArgs e)
    {
        if ((sender as FrameworkElement)?.Tag is string p) TryOpenPath(p);
    }

    private void OpenHistoryFile_Click(object sender, RoutedEventArgs e)
    {
        if ((sender as FrameworkElement)?.Tag is string p) TryOpenPath(p);
    }

    private void OpenHistoryFolder_Click(object sender, RoutedEventArgs e)
    {
        if ((sender as FrameworkElement)?.Tag is string p)
        {
            var dir = Path.GetDirectoryName(p);
            if (!string.IsNullOrWhiteSpace(dir)) TryOpenPath(dir);
            else TryOpenPath(Settings.DownloadFolder, createDir: true);
        }
    }

    private void ClearHistory_Click(object sender, RoutedEventArgs e)
    {
        _historyStore.Clear();
        SetStatus("Cleared transfer history.");
    }

    private void TryOpenPath(string path, bool createDir = false)
    {
        try
        {
            if (createDir) Directory.CreateDirectory(path);
            if (!File.Exists(path) && !Directory.Exists(path))
            {
                SetStatus($"Path not found: {path}");
                return;
            }
            Process.Start(new ProcessStartInfo { FileName = path, UseShellExecute = true });
        }
        catch (Exception ex)
        {
            SetStatus($"Could not open: {ex.Message}");
        }
    }

    private async void CheckUpdate_Click(object sender, RoutedEventArgs e)
    {
        CheckUpdateButton.IsEnabled = false;
        InstallUpdateButton.IsEnabled = false;
        UpdateStatusText.Text = "Checking Microsoft Store for updates…";
        try
        {
            bool available = await WinGetUpdater.CheckAsync();
            InstallUpdateButton.IsEnabled = available;
            UpdateStatusText.Text = available
                ? "An update is available."
                : "No update found for the Store package. If WinGet cannot identify this installation, check Microsoft Store.";
        }
        catch (System.ComponentModel.Win32Exception)
        {
            UpdateStatusText.Text = "WinGet was not found. Install or update App Installer from Microsoft Store.";
        }
        catch (Exception ex)
        {
            UpdateStatusText.Text = $"Could not check for updates. {ex.Message}";
        }
        finally
        {
            CheckUpdateButton.IsEnabled = true;
        }
    }

    private void InstallUpdate_Click(object sender, RoutedEventArgs e)
    {
        var answer = System.Windows.MessageBox.Show(
            "Aavija will close and open WinGet to install the update. Continue?",
            "Update Aavija", MessageBoxButton.YesNo, MessageBoxImage.Question);
        if (answer != MessageBoxResult.Yes) return;
        try
        {
            WinGetUpdater.StartUpgrade();
            ForceQuit();
        }
        catch (Exception ex)
        {
            UpdateStatusText.Text = $"Could not start the update. {ex.Message}";
        }
    }

    private void OpenStore_Click(object sender, RoutedEventArgs e)
    {
        try
        {
            Process.Start(new ProcessStartInfo { FileName = WinGetUpdater.StoreUrl, UseShellExecute = true });
        }
        catch (Exception ex)
        {
            UpdateStatusText.Text = $"Could not open Microsoft Store. {ex.Message}";
        }
    }

    private void SetStatus(string message) => StatusText.Text = message;

    // ==================== WINDOWS SETUP / STARTUP / SHORTCUTS ====================

    private const string StartupRunName = "Aavija";

    private void StartWithWindowsToggle_Click(object sender, RoutedEventArgs e)
    {
        if (_suppressUiEvents) return;
        try
        {
            SetStartupEnabled(StartWithWindowsToggle.IsChecked == true);
            SetStatus(StartWithWindowsToggle.IsChecked == true
                ? "Aavija will start with Windows (quietly in the tray)."
                : "Aavija will no longer start with Windows.");
        }
        catch (Exception ex)
        {
            SetStatus($"Couldn't update Windows startup setting: {ex.Message}");
            _suppressUiEvents = true;
            StartWithWindowsToggle.IsChecked = IsStartupEnabled();
            _suppressUiEvents = false;
        }
    }

    private static string StartupCommand()
    {
        var exe = Environment.ProcessPath ?? System.Diagnostics.Process.GetCurrentProcess().MainModule?.FileName ?? "Aavija.exe";
        return "\"" + exe + "\" --tray";
    }

    private static bool IsStartupEnabled()
    {
        try
        {
            using var key = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Run", writable: false);
            var value = key?.GetValue(StartupRunName) as string;
            return !string.IsNullOrWhiteSpace(value);
        }
        catch { return false; }
    }

    private static void SetStartupEnabled(bool enabled)
    {
        using var key = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Run", writable: true)
            ?? Microsoft.Win32.Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Run");
        if (enabled)
            key.SetValue(StartupRunName, StartupCommand());
        else if (key.GetValue(StartupRunName) is not null)
            key.DeleteValue(StartupRunName, false);
    }

    private void CreateDesktopShortcut_Click(object sender, RoutedEventArgs e) =>
        CreateShortcut(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "Desktop");

    private void CreateStartMenuShortcut_Click(object sender, RoutedEventArgs e)
    {
        var startMenu = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
            "Microsoft", "Windows", "Start Menu", "Programs");
        CreateShortcut(startMenu, "Start Menu");
    }

    private void CreateShortcut(string folder, string label)
    {
        try
        {
            Directory.CreateDirectory(folder);
            var exe = Environment.ProcessPath ?? System.Diagnostics.Process.GetCurrentProcess().MainModule?.FileName;
            if (string.IsNullOrWhiteSpace(exe) || !File.Exists(exe))
            {
                SetStatus("Couldn't locate the Aavija app file to create a shortcut.");
                return;
            }
            var linkPath = Path.Combine(folder, "Aavija.lnk");
            var ps = "$s=(New-Object -COM WScript.Shell).CreateShortcut('" + linkPath.Replace("'", "''") + "');"
                + "$s.TargetPath='" + exe.Replace("'", "''") + "';"
                + "$s.WorkingDirectory='" + Path.GetDirectoryName(exe)!.Replace("'", "''") + "';"
                + "$s.IconLocation='" + exe.Replace("'", "''") + ",0';"
                + "$s.Description='Aavija — share files with your phone over Wi-Fi';"
                + "$s.Save()";
            var psi = new System.Diagnostics.ProcessStartInfo
            {
                FileName = "powershell.exe",
                Arguments = "-NoProfile -ExecutionPolicy Bypass -Command \"" + ps.Replace("\"", "\\\"") + "\"",
                UseShellExecute = false,
                CreateNoWindow = true,
            };
            using var p = System.Diagnostics.Process.Start(psi);
            p?.WaitForExit(5000);
            if (p?.ExitCode == 0)
                SetStatus($"Shortcut created on your {label}.");
            else
                SetStatus($"Couldn't create {label} shortcut. You can still pin Aavija manually.");
        }
        catch (Exception ex)
        {
            SetStatus($"Couldn't create shortcut: {ex.Message}");
        }
    }

    private void HandleIncomingSharedPaths(List<string> paths)
    {
        var staged = _outbox.StageFiles(paths);
        if (staged.Count == 0)
        {
            _trayIcon?.ShowBalloonTip(2500, "Aavija", "No readable files under 200 MB to share.", WinForms.ToolTipIcon.Warning);
            return;
        }

        _activeSharePopup?.Close();
        _activeSharePopup = new SharePopupWindow(
            staged,
            _discoveredPeers,
            _store.Peers,
            onSelected: target =>
            {
                _activeSharePopup = null;
                _outbox.Enqueue(staged, target.Id, target.Name);
                if (target.Online)
                {
                    _ = ProcessPendingOutboxAsync();
                }
                else
                {
                    _sound.PlayEyesClose();
                    var label = staged.Count == 1 ? staged[0].FileName : $"{staged.Count} files";
                    _trayIcon?.ShowBalloonTip(
                        3500,
                        $"Aavija • Queued ({target.Name} offline)",
                        $"{label} will send automatically when {target.Name} reconnects.",
                        WinForms.ToolTipIcon.Info);
                }
            },
            onCancelled: () =>
            {
                _activeSharePopup = null;
                _outbox.DiscardStaged(staged);
            });
        _activeSharePopup.Show();
        _activeSharePopup.Activate();
    }

    private async Task ProcessPendingOutboxAsync()
    {
        if (_isDrainingOutbox) return;
        var items = _outbox.Items;
        if (items.Count == 0) return;

        var ready = items.FirstOrDefault(item =>
            _discoveredPeers.Any(p =>
                string.Equals(p.Id, item.TargetId, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(p.Name, item.TargetName, StringComparison.OrdinalIgnoreCase)));

        if (ready is null) return;

        var peer = _discoveredPeers.First(p =>
            string.Equals(p.Id, ready.TargetId, StringComparison.OrdinalIgnoreCase) ||
            string.Equals(p.Name, ready.TargetName, StringComparison.OrdinalIgnoreCase));

        if (_store.Find(peer.Id) is null)
        {
            // Device isn't paired yet; prompt user to finish 1-time pairing.
            _client.SetTargetPeer(peer);
            HostBox.Text = peer.Host;
            PortBox.Text = peer.Port.ToString();
            Show();
            WindowState = WindowState.Normal;
            Activate();
            return;
        }

        _isDrainingOutbox = true;
        try
        {
            var sent = await _client.PushFileAsync(peer, ready.LocalPath);
            if (sent)
            {
                _outbox.MarkDelivered(ready.Id);
            }
        }
        finally
        {
            _isDrainingOutbox = false;
        }

        if (_outbox.Items.Count > 0)
        {
            await ProcessPendingOutboxAsync();
        }
    }

    private void ToggleDesktopWidget()
    {
        if (_desktopWidget is null)
        {
            _desktopWidget = new TranslucentWidgetWindow(paths => Dispatcher.Invoke(() => HandleIncomingSharedPaths(paths)));
            _desktopWidget.Refresh(_discoveredPeers, _historyStore.Items, _outbox.Items.Count);
            _desktopWidget.Show();
        }
        else if (_desktopWidget.IsVisible)
        {
            _desktopWidget.Hide();
        }
        else
        {
            _desktopWidget.Refresh(_discoveredPeers, _historyStore.Items, _outbox.Items.Count);
            _desktopWidget.Show();
        }
    }

    private void RefreshDesktopWidget()
    {
        _desktopWidget?.Refresh(_discoveredPeers, _historyStore.Items, _outbox.Items.Count);
    }

    private record SavedPeerRow(string Id, string Name, string EndpointLabel);
    private record HistoryRow(string FileName, string DetailLine, string FilePath, string BadgeGlyph, System.Windows.Media.Brush BadgeBrush);
}
