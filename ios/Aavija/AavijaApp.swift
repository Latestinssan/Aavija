import FirebaseCore
import SwiftUI

@main
struct AavijaApp: App {
    @StateObject private var settings = IOSSettingsStore.shared
    @StateObject private var browser = IOSBrowser()
    @StateObject private var connector = IOSConnector()
    @StateObject private var camera = IOSHandCamera()
    @StateObject private var listener = MacListener()
    private let advertiser = MacAdvertiser()

    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Reads GoogleService-Info.plist from the bundle.
        FirebaseApp.configure()
        DesktopAnalytics.platformName = "ios"
        DesktopAnalytics.shared.setEnabled(IOSSettingsStore.shared.analyticsEnabled)
        DesktopAnalytics.shared.recordAppOpen()
        AavijaNotifications.shared.requestAuthorization()
    }

    var body: some Scene {
        WindowGroup {
            RootView(
                settings: settings,
                browser: browser,
                connector: connector,
                camera: camera,
                listener: listener
            )
            .onAppear { startNetwork() }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active:
                    DesktopAnalytics.shared.setActive(true)
                    DesktopAnalytics.shared.sessionStarted()
                case .background:
                    DesktopAnalytics.shared.setActive(false)
                    DesktopAnalytics.shared.sessionEnded(reason: "backgrounded")
                default:
                    break
                }
            }
        }
    }

    /// Starts the TLS listener and advertises it so Android and Windows can pair
    /// and send files to this iPhone.
    @MainActor
    private func startNetwork() {
        listener.onPortReady = { port in
            NSLog("Aavija: receive listener ready on port %d", port)
            advertiser.start(port: port)
        }
        listener.start()
        advertiser.start()
    }
}
