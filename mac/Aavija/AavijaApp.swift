import AppKit
import SwiftUI

@MainActor
final class AavijaAppDelegate: NSObject, NSApplicationDelegate {
    var onOpenURLs: (([URL]) -> Void)?

    func application(_ application: NSApplication, open urls: [URL]) {
        onOpenURLs?(urls)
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
        let listener = MacListener()
        let advertiser = macAdvertiser

        AavijaNotifications.shared.requestAuthorization()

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

        let registerHotkey: () -> Void = {
            let s = MacSettingsStore.shared
            GlobalHotkeyManager.shared.register(
                keyCode: s.widgetShortcutKeyCode,
                carbonModifiers: s.widgetShortcutModifiers
            ) {
                TranslucentWidgetCoordinator.shared.toggle(
                    browser: browser,
                    connector: connector,
                    outbox: outbox
                )
            }
        }
        MacSettingsStore.shared.onWidgetShortcutChanged = registerHotkey
        registerHotkey()
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView(browser: browser, connector: connector, gesture: gesture, listener: listener, outbox: outbox)
                .onAppear {
                    wireIncomingURLs()
                }
        } label: {
            Text("આવી જા")
                .onAppear {
                    wireIncomingURLs()
                }
        }
        .menuBarExtraStyle(.window)
    }

    private func wireIncomingURLs() {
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
                staged.append(contentsOf: PendingOutbox.stageURLs(fileURLs))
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
}
