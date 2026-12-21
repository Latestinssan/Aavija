import Combine
import Foundation

/// Small persisted settings store for the iOS app.
@MainActor
final class IOSSettingsStore: ObservableObject {
    static let shared = IOSSettingsStore()

    private let defaults = UserDefaults.standard
    private enum Keys {
        static let analytics = "aavija.ios.analyticsEnabled"
        static let onboarding = "aavija.ios.onboardingComplete"
    }

    @Published var analyticsEnabled: Bool {
        didSet {
            defaults.set(analyticsEnabled, forKey: Keys.analytics)
            DesktopAnalytics.shared.setEnabled(analyticsEnabled)
        }
    }

    @Published var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Keys.onboarding) }
    }

    private init() {
        analyticsEnabled = defaults.object(forKey: Keys.analytics) as? Bool ?? true
        hasCompletedOnboarding = defaults.bool(forKey: Keys.onboarding)
    }
}
