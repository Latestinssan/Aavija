import Foundation
import UIKit
import UserNotifications

/// iOS stand-in for the macOS settings type the shared receiver reads.
@MainActor
final class MacSettingsStore {
    static let shared = MacSettingsStore()

    let downloadFolderPath: String

    private init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folder = documents.appendingPathComponent("Aavija", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        downloadFolderPath = folder.path
    }
}

@MainActor
final class AavijaSound {
    static let shared = AavijaSound()
    private init() {}
    func transferStart() {}
    func transferComplete() {}
}

@MainActor
final class AavijaNotifications {
    static let shared = AavijaNotifications()
    private init() {}

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func notifyFileReceived(filename: String, path: String) {
        let content = UNMutableNotificationContent()
        content.title = "File received"
        content.body = filename
        content.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        )
    }
}
