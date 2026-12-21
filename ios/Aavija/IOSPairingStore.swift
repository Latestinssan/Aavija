import Foundation

/// Stores the session token and pinned certificate fingerprint for one paired
/// device. Nothing here is sent anywhere except back to that device.
@MainActor
final class IOSPairingStore {
    static let shared = IOSPairingStore()

    private let defaults = UserDefaults.standard
    private enum Keys {
        static let token = "aavija.ios.sessionToken"
        static let fingerprint = "aavija.ios.pinnedFingerprint"
        static let deviceName = "aavija.ios.pairedDeviceName"
        static let deviceId = "aavija.ios.pairedDeviceId"
    }

    private init() {}

    var tokenHex: String? {
        get { defaults.string(forKey: Keys.token) }
        set { defaults.set(newValue, forKey: Keys.token) }
    }

    var pinnedFingerprint: String? {
        get { defaults.string(forKey: Keys.fingerprint) }
        set { defaults.set(newValue, forKey: Keys.fingerprint) }
    }

    var deviceName: String? {
        get { defaults.string(forKey: Keys.deviceName) }
        set { defaults.set(newValue, forKey: Keys.deviceName) }
    }

    var deviceId: String? {
        get { defaults.string(forKey: Keys.deviceId) }
        set { defaults.set(newValue, forKey: Keys.deviceId) }
    }

    var isPaired: Bool { tokenHex != nil }

    func clear() {
        [Keys.token, Keys.fingerprint, Keys.deviceName, Keys.deviceId].forEach { defaults.removeObject(forKey: $0) }
    }
}
