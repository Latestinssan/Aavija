import AppKit
import Foundation

/// Persisted customization settings for Aavija on macOS, matching Android's
/// AavijaSettingsStore.
@MainActor
final class MacSettingsStore: ObservableObject {
    static let shared = MacSettingsStore()

    enum ThemeMode: String, CaseIterable, Identifiable {
        case system = "System"
        case dark = "Dark"
        case light = "Light"
        var id: String { rawValue }
    }

    enum GestureSensitivity: String, CaseIterable, Identifiable {
        case fast = "Fast"
        case balanced = "Balanced"
        case precise = "Precise"
        var id: String { rawValue }
    }

    @Published var themeMode: ThemeMode {
        didSet { defaults.set(themeMode.rawValue, forKey: Keys.themeMode); applyAppearance() }
    }
    @Published var soundEffectsEnabled: Bool {
        didSet { defaults.set(soundEffectsEnabled, forKey: Keys.soundEffects) }
    }
    @Published var notificationsEnabled: Bool {
        didSet { defaults.set(notificationsEnabled, forKey: Keys.notifications) }
    }
    @Published var autoDiscoveryEnabled: Bool {
        didSet { defaults.set(autoDiscoveryEnabled, forKey: Keys.autoDiscovery) }
    }
    @Published var autoOpenReceivedImages: Bool {
        didSet { defaults.set(autoOpenReceivedImages, forKey: Keys.autoOpenImages) }
    }
    @Published var screenCaptureEnabled: Bool {
        didSet { defaults.set(screenCaptureEnabled, forKey: Keys.screenCapture) }
    }
    @Published var showGestureHud: Bool {
        didSet { defaults.set(showGestureHud, forKey: Keys.showHud) }
    }
    @Published var showFloatingWidget: Bool {
        didSet { defaults.set(showFloatingWidget, forKey: Keys.showFloatingWidget); onFloatingWidgetChanged?(showFloatingWidget) }
    }
    @Published var gestureSensitivity: GestureSensitivity {
        didSet { defaults.set(gestureSensitivity.rawValue, forKey: Keys.sensitivity) }
    }
    @Published var downloadFolderPath: String {
        didSet { defaults.set(downloadFolderPath, forKey: Keys.downloadFolder) }
    }
    @Published var maxFileSizeMb: Int {
        didSet { defaults.set(maxFileSizeMb, forKey: Keys.maxFileSizeMb) }
    }
    /// Carbon keyCode for global floating-widget toggle (-1 = disabled).
    @Published var widgetShortcutKeyCode: Int {
        didSet { defaults.set(widgetShortcutKeyCode, forKey: Keys.widgetShortcutKeyCode); onWidgetShortcutChanged?() }
    }
    /// Carbon modifier flags for global floating-widget toggle.
    @Published var widgetShortcutModifiers: UInt32 {
        didSet { defaults.set(Int(widgetShortcutModifiers), forKey: Keys.widgetShortcutModifiers); onWidgetShortcutChanged?() }
    }
    /// Opt-out for pseudonymous usage analytics. No file data is ever collected.
    @Published var usageAnalyticsEnabled: Bool {
        didSet {
            defaults.set(usageAnalyticsEnabled, forKey: Keys.usageAnalytics)
            DesktopAnalytics.shared.setEnabled(usageAnalyticsEnabled)
        }
    }

    var onWidgetShortcutChanged: (() -> Void)?
    var onFloatingWidgetChanged: ((Bool) -> Void)?

    var maxFileBytes: Int64 {
        maxFileSizeMb <= 0 ? Int64.max : Int64(maxFileSizeMb) * 1024 * 1024
    }

    static var defaultDownloadFolderPath: String {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
        return downloads.appendingPathComponent(FileReceiver.subdir).path
    }

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let themeMode = "aavija.settings.themeMode"
        static let soundEffects = "aavija.settings.soundEffects"
        static let notifications = "aavija.settings.notifications"
        static let autoDiscovery = "aavija.settings.autoDiscovery"
        static let autoOpenImages = "aavija.settings.autoOpenImages"
        static let screenCapture = "aavija.settings.screenCapture"
        static let showHud = "aavija.settings.showHud"
        static let showFloatingWidget = "aavija.settings.showFloatingWidget"
        static let sensitivity = "aavija.settings.sensitivity"
        static let downloadFolder = "aavija.settings.downloadFolder"
        static let maxFileSizeMb = "aavija.settings.maxFileSizeMb"
        static let widgetShortcutKeyCode = "aavija.settings.widgetShortcutKeyCode"
        static let widgetShortcutModifiers = "aavija.settings.widgetShortcutModifiers"
        static let usageAnalytics = "aavija.settings.usageAnalytics"
    }

    private init() {
        let d = UserDefaults.standard
        self.themeMode = ThemeMode(rawValue: d.string(forKey: Keys.themeMode) ?? "") ?? .system
        self.soundEffectsEnabled = d.object(forKey: Keys.soundEffects) as? Bool ?? true
        self.notificationsEnabled = d.object(forKey: Keys.notifications) as? Bool ?? true
        self.autoDiscoveryEnabled = d.object(forKey: Keys.autoDiscovery) as? Bool ?? true
        self.autoOpenReceivedImages = d.object(forKey: Keys.autoOpenImages) as? Bool ?? false
        self.screenCaptureEnabled = d.object(forKey: Keys.screenCapture) as? Bool ?? true
        self.showGestureHud = d.object(forKey: Keys.showHud) as? Bool ?? true
        self.showFloatingWidget = d.object(forKey: Keys.showFloatingWidget) as? Bool ?? false
        self.gestureSensitivity = GestureSensitivity(rawValue: d.string(forKey: Keys.sensitivity) ?? "") ?? .balanced
        self.downloadFolderPath = d.string(forKey: Keys.downloadFolder) ?? Self.defaultDownloadFolderPath
        self.maxFileSizeMb = d.object(forKey: Keys.maxFileSizeMb) as? Int ?? 200
        // Default shortcut: Option+Command+W (keyCode 13, cmdKey 256 | optionKey 2048)
        self.widgetShortcutKeyCode = d.object(forKey: Keys.widgetShortcutKeyCode) as? Int ?? 13
        let savedMods = d.object(forKey: Keys.widgetShortcutModifiers) as? Int
        self.widgetShortcutModifiers = savedMods != nil ? UInt32(savedMods!) : UInt32(256 | 2048)
        self.usageAnalyticsEnabled = d.object(forKey: Keys.usageAnalytics) as? Bool ?? true
        applyAppearance()
    }

    func applyAppearance() {
        switch themeMode {
        case .system: NSApp?.appearance = nil
        case .dark: NSApp?.appearance = NSAppearance(named: .darkAqua)
        case .light: NSApp?.appearance = NSAppearance(named: .aqua)
        }
    }

    func chooseDownloadFolder() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select"
        panel.message = "Choose folder for received Aavija files"
        panel.begin { [weak self] response in
            MainActor.assumeIsolated {
                if response == .OK, let url = panel.url {
                    self?.downloadFolderPath = url.path
                }
            }
        }
    }

    func resetDownloadFolder() {
        downloadFolderPath = Self.defaultDownloadFolderPath
    }
}
