import Foundation
import Network

/// Finds Aavija peers on the local network on all three platforms.
///
/// Service types are the existing wire contract:
/// `_gestureshare._tcp` (Android phones), `_aavija-mac._tcp` (macOS) and
/// `_aavija-win._tcp` (Windows). The iPhone dials them; nothing is advertised
/// because iOS does not listen in this version.
@MainActor
final class IOSBrowser: ObservableObject {
    struct Device: Identifiable, Equatable {
        let id: String
        let name: String
        let endpoint: NWEndpoint
        let serviceType: String

        var isDesktop: Bool { serviceType != IOSBrowser.phoneType }
        var platformLabel: String {
            switch serviceType {
            case IOSBrowser.macType: return "macOS"
            case IOSBrowser.winType: return "Windows"
            default: return "Android"
            }
        }
    }

    nonisolated static let phoneType = "_gestureshare._tcp"
    nonisolated static let macType = "_aavija-mac._tcp"
    nonisolated static let winType = "_aavija-win._tcp"

    @Published private(set) var devices: [Device] = []
    @Published private(set) var isSearching = false

    private var browsers: [String: NWBrowser] = [:]
    private var found: [String: Set<NWBrowser.Result>] = [:]

    init() { start() }

    func start() {
        guard browsers.isEmpty else { return }
        isSearching = true
        for type in [Self.phoneType, Self.macType, Self.winType] {
            let browser = NWBrowser(for: .bonjour(type: type, domain: nil), using: .tcp)
            browser.stateUpdateHandler = { [weak self] state in
                MainActor.assumeIsolated {
                    if case .failed = state { self?.isSearching = false }
                }
            }
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                MainActor.assumeIsolated {
                    self?.found[type] = results
                    self?.rebuild()
                }
            }
            browser.start(queue: .main)
            browsers[type] = browser
        }
    }

    func stop() {
        browsers.values.forEach { $0.cancel() }
        browsers.removeAll()
        found.removeAll()
        devices = []
        isSearching = false
    }

    private func rebuild() {
        var merged: [Device] = []
        for (type, results) in found {
            for result in results {
                if case .service(let name, _, _, _) = result.endpoint {
                    merged.append(Device(id: "\(type)|\(name)", name: name, endpoint: result.endpoint, serviceType: type))
                }
            }
        }
        devices = merged.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
