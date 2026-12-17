import AppKit
import Foundation
import UserNotifications

/// Central macOS UserNotifications helper for Aavija file transfers.
///
/// Leaves notification sound unset so it never clashes with AavijaSound.
@MainActor
final class AavijaNotifications: NSObject, UNUserNotificationCenterDelegate {
    static let shared = AavijaNotifications()

    private override init() {
        super.init()
    }

    func requestAuthorization() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .badge]) { _, _ in }
    }

    func notifyFileReceived(filename: String, path: String) {
        let content = UNMutableNotificationContent()
        content.title = "Aavija • File Received"
        content.body = "Saved \(filename) to Downloads/GestureShare"
        content.userInfo = ["revealPath": path]
        deliver(content: content)
    }

    func notifyFileSent(filename: String, toDevice: String) {
        let content = UNMutableNotificationContent()
        content.title = "Aavija • File Sent"
        content.body = "Sent \(filename) to \(toDevice)"
        deliver(content: content)
    }

    func notifyFileQueued(filename: String, toDevice: String) {
        let content = UNMutableNotificationContent()
        content.title = "Aavija • Queued (\(toDevice) offline)"
        content.body = "\(filename) will send automatically when \(toDevice) reconnects"
        deliver(content: content)
    }

    func notifyTransferFailed(filename: String, reason: String) {
        let content = UNMutableNotificationContent()
        content.title = "Aavija • Transfer Failed"
        content.body = "\(filename): \(reason)"
        deliver(content: content)
    }

    private func deliver(content: UNMutableNotificationContent) {
        guard MacSettingsStore.shared.notificationsEnabled else { return }
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    // Show banners even while Aavija is active.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let path = response.notification.request.content.userInfo["revealPath"] as? String
        if let path {
            await MainActor.run {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
            }
        }
    }
}
