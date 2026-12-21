import Foundation

/// Reads files the Share Extension left in the App Group inbox.
///
/// Requires the App Group entitlement on both the app and the extension. With
/// no shared container (for example an unsigned build) this returns nothing
/// and the app works normally.
enum SharedInbox {
    static let appGroup = "group.com.aartiq.aavija"
    private static let pendingKey = "aavija.share.pending"
    private static let folder = "ShareInbox"

    static func drain() -> [URL] {
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroup
        ), let defaults = UserDefaults(suiteName: appGroup) else { return [] }

        let names = defaults.stringArray(forKey: pendingKey) ?? []
        guard !names.isEmpty else { return [] }
        defaults.removeObject(forKey: pendingKey)

        let inbox = container.appendingPathComponent(folder, isDirectory: true)
        return names.compactMap { name in
            let url = inbox.appendingPathComponent(name)
            return FileManager.default.fileExists(atPath: url.path) ? url : nil
        }
    }
}
