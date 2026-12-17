import Network
import SwiftUI

/// Discovers Aavija phones on the local Wi-Fi.
///
/// This is the Mac's half of discovery in the SWAPPED architecture: the phone
/// advertises (it's the listener), and the Mac *browses* for it. We use
/// NWBrowser, which we've verified works on this machine (unlike NWListener).
///
/// - NWBrowser: Network.framework's "client" for Bonjour. It listens on the
///   network for anyone announcing a service type and reports each one it
///   finds (and loses). No IP addresses to type — the OS finds them for us.
@MainActor
final class Browser: ObservableObject {

    /// Our Bonjour service types: Android phones + Windows PCs.
    static let serviceType = "_gestureshare._tcp"
    static let winServiceType = "_aavija-win._tcp"

    /// One device the Mac has found on the network.
    struct Device: Identifiable, Equatable {
        let id: String          // unique per service instance (the Bonjour name)
        let name: String        // human-readable, e.g. "SM-A176B" or "DESKTOP-PC"
        let endpoint: NWEndpoint // the full network address — needed to connect
        let isDesktop: Bool
    }

    @Published private(set) var devices: [Device] = []
    @Published private(set) var isSearching: Bool = false

    /// Called every time the phone list changes. Phase 5b uses this to start
    /// asking a phone whether its user tapped us — the phone can't dial us, so
    /// we have to poll, and polling needs an endpoint to poll.
    ///
    /// Set once at app launch, before the panel is ever opened, so it works
    /// even while the menu-bar window is closed.
    var onDevicesChanged: (([Device]) -> Void)?

    private var browser: NWBrowser?
    private var winBrowser: NWBrowser?
    private var phoneDevices: [Device] = []
    private var winDevices: [Device] = []

    /// Kick off browsing as soon as the object is created (at app launch),
    /// so the Mac is discoverable-to-phones even while the panel is closed.
    init() {
        start()
    }

    /// Start listening for phones. Safe to call once at launch.
    func start() {
        guard browser == nil else { return } // already running
        isSearching = true

        // Browse for our service type over Bonjour; TCP is just the transport
        // the phone advertised on.
        let browser = NWBrowser(
            for: .bonjour(type: Self.serviceType, domain: nil),
            using: .tcp
        )

        browser.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .ready:
                    // Ready = "actively browsing." We don't flip isSearching
                    // off here; we keep it on to mean "searching is alive."
                    break
                case .failed(let error):
                    self?.isSearching = false
                    self?.devices = []
                    NSLog("Aavija browser failed: \(error)")
                case .waiting:
                    // .waiting usually means no network / permission pending.
                    self?.isSearching = false
                default:
                    break
                }
            }
        }

        // resultsChanged fires every time the set of found devices changes —
        // this is where we update the list shown in the panel.
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            MainActor.assumeIsolated {
                self?.apply(results: results)
            }
        }

        browser.start(queue: .main)
        self.browser = browser

        let wb = NWBrowser(
            for: .bonjour(type: Self.winServiceType, domain: nil),
            using: .tcp
        )
        wb.browseResultsChangedHandler = { [weak self] results, _ in
            MainActor.assumeIsolated {
                self?.apply(results: results, isDesktop: true)
            }
        }
        wb.start(queue: .main)
        self.winBrowser = wb
    }

    /// Stop browsing (called on quit / teardown).
    func stop() {
        browser?.cancel()
        browser = nil
        winBrowser?.cancel()
        winBrowser = nil
        phoneDevices = []
        winDevices = []
        isSearching = false
        devices = []
    }

    private func apply(results: Set<NWBrowser.Result>, isDesktop: Bool = false) {
        var found: [Device] = []
        for result in results {
            if case .service(let name, _, _, _) = result.endpoint {
                found.append(Device(id: name, name: name, endpoint: result.endpoint, isDesktop: isDesktop))
            }
        }
        if isDesktop {
            winDevices = found
        } else {
            phoneDevices = found
        }
        let merged = (phoneDevices + winDevices).sorted { $0.name < $1.name }
        guard merged != devices else { return }
        devices = merged
        onDevicesChanged?(merged)
    }
}
