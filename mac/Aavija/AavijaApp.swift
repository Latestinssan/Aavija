import AppKit
import SwiftUI

@MainActor
final class AavijaAppDelegate: NSObject, NSApplicationDelegate {
    private var pendingURLs: [URL] = []
    var onOpenURLs: (([URL]) -> Void)? {
        didSet {
            if let onOpenURLs, !pendingURLs.isEmpty {
                let queued = pendingURLs
                pendingURLs.removeAll()
                onOpenURLs(queued)
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Share is handled by the Share Extension / Open With / URL handler.
        // Keep Services disabled to avoid duplicate "Send with Aavija" menu items.
        NSApp.servicesProvider = nil
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        DesktopAnalytics.shared.setActive(true)
    }

    func applicationDidResignActive(_ notification: Notification) {
        DesktopAnalytics.shared.setActive(false)
    }

    func applicationWillTerminate(_ notification: Notification) {
        DesktopAnalytics.shared.sessionEnded(reason: "process_terminated")
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let onOpenURLs {
            onOpenURLs(urls)
        } else {
            pendingURLs.append(contentsOf: urls)
        }
    }

    @objc func sendFilesFromService(
        _ pboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true
        ]
        if let urls = pboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL], !urls.isEmpty {
            if let onOpenURLs {
                onOpenURLs(urls)
            } else {
                pendingURLs.append(contentsOf: urls)
            }
        }
    }
}

// The app's entry point. @main tells Swift: "when this program starts,
// run this struct's body".
@main
struct AavijaApp: App {
    @NSApplicationDelegateAdaptor(AavijaAppDelegate.self) private var appDelegate

    @StateObject private var browser: Browser
    @StateObject private var connector: Connector
    @StateObject private var gesture: GestureController
    @StateObject private var outbox: PendingOutbox
    @StateObject private var listener: MacListener

    private let macAdvertiser = MacAdvertiser()

    init() {
        let browser = Browser()
        let connector = Connector()
        let gesture = GestureController()
        let outbox = PendingOutbox()
        connector.outbox = outbox
        let listener = MacListener()
        let advertiser = macAdvertiser

        AavijaNotifications.shared.requestAuthorization()

        // Opt-out is honored from the persisted setting; with no local
        // AnalyticsConfig the calls are no-ops.
        DesktopAnalytics.shared.setEnabled(MacSettingsStore.shared.usageAnalyticsEnabled)
        DesktopAnalytics.shared.recordAppOpen()
        DesktopAnalytics.shared.sessionStarted()

        listener.onPortReady = { port in
            advertiser.start(port: port)
        }
        listener.start()

        browser.onDevicesChanged = { [weak connector, weak outbox] devices in
            connector?.phoneWasFound(devices.first?.endpoint)
            if let outbox {
                connector?.processPendingOutbox(outbox: outbox, devices: devices)
            }
        }

        connector.onOutgoingDelivered = { [weak connector, weak outbox, weak browser] fileName in
            guard let outbox else { return }
            if let match = outbox.items.first(where: { $0.fileName == fileName }) {
                outbox.markDelivered(id: match.id)
            }
            if let browser {
                connector?.processPendingOutbox(outbox: outbox, devices: browser.devices)
            }
        }

        gesture.onGesture = { [weak connector] type in
            connector?.handleLocalGesture(type)
        }
        gesture.onModeChanged = { [weak connector] on in
            connector?.setLocalGestureMode(on)
        }

        _browser = StateObject(wrappedValue: browser)
        _connector = StateObject(wrappedValue: connector)
        _gesture = StateObject(wrappedValue: gesture)
        _outbox = StateObject(wrappedValue: outbox)
        _listener = StateObject(wrappedValue: listener)

        macAdvertiser.start()
        SetupGuideWindowCoordinator.shared.showIfNeeded()

        MacSettingsStore.shared.onFloatingWidgetChanged = { visible in
            if visible {
                TranslucentWidgetCoordinator.shared.show(
                    browser: browser,
                    connector: connector,
                    outbox: outbox
                )
            } else {
                TranslucentWidgetCoordinator.shared.hide()
            }
        }
        if MacSettingsStore.shared.showFloatingWidget {
            TranslucentWidgetCoordinator.shared.show(
                browser: browser,
                connector: connector,
                outbox: outbox
            )
        }

        let registerHotkey: () -> Void = {
            let s = MacSettingsStore.shared
            GlobalHotkeyManager.shared.register(
                keyCode: s.widgetShortcutKeyCode,
                carbonModifiers: s.widgetShortcutModifiers
            ) {
                MacSettingsStore.shared.showFloatingWidget.toggle()
            }
        }
        MacSettingsStore.shared.onWidgetShortcutChanged = registerHotkey
        registerHotkey()

        appDelegate.onOpenURLs = { [browser, connector, outbox] urls in
            var staged: [PendingOutbox.PreparedFile] = []
            var fileURLs: [URL] = []

            for url in urls {
                if url.scheme == "aavija", url.host == "share",
                   let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                   let batchId = components.queryItems?.first(where: { $0.name == "batch" })?.value {
                    staged.append(contentsOf: outbox.consumeShareBatch(batchId: batchId))
                } else if url.isFileURL {
                    fileURLs.append(url)
                }
            }

            if !fileURLs.isEmpty {
                staged.append(contentsOf: PendingOutbox.stageURLs(fileURLs, maxBytes: MacSettingsStore.shared.maxFileBytes))
            }

            if !staged.isEmpty {
                SharePopupCoordinator.shared.show(
                    files: staged,
                    browser: browser,
                    connector: connector,
                    outbox: outbox
                )
            }
        }
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView(browser: browser, connector: connector, gesture: gesture, listener: listener, outbox: outbox)
        } label: {
            Text("આવી જા")
        }
        .menuBarExtraStyle(.window)
    }
}
