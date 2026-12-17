import AppKit
import Foundation
import UniformTypeIdentifiers

/// macOS Share Extension entry point.
///
/// Appears in Finder, Photos, Preview, and other macOS apps under Share -> Aavija.
/// Copies shared file(s) into the shared App Group container and hands off to
/// the main Aavija app via `aavija://share?batch=<uuid>`, which immediately opens
/// the floating Device Picker popup.
final class ShareViewController: NSViewController {
    private static let appGroupId = "group.com.aartiq.aavija"

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        handleShare()
    }

    private func handleShare() {
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else {
            extensionContext?.completeRequest(returningItems: nil)
            return
        }

        let providers = items.compactMap { $0.attachments }.flatMap { $0 }
        guard !providers.isEmpty else {
            extensionContext?.completeRequest(returningItems: nil)
            return
        }

        let batchId = UUID().uuidString
        guard let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupId) else {
            extensionContext?.completeRequest(returningItems: nil)
            return
        }

        let batchDir = groupURL.appendingPathComponent("PendingShares/\(batchId)", isDirectory: true)
        try? FileManager.default.createDirectory(at: batchDir, withIntermediateDirectories: true)

        let group = DispatchGroup()
        let lock = NSLock()
        var savedCount = 0

        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                group.enter()
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    defer { group.leave() }
                    let sourceURL: URL? = {
                        if let url = item as? URL { return url }
                        if let data = item as? Data { return URL(dataRepresentation: data, relativeTo: nil) }
                        return nil
                    }()
                    guard let sourceURL else { return }
                    let dest = batchDir.appendingPathComponent(sourceURL.lastPathComponent)
                    if (try? FileManager.default.copyItem(at: sourceURL, to: dest)) != nil {
                        lock.lock()
                        savedCount += 1
                        lock.unlock()
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                group.enter()
                provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
                    defer { group.leave() }
                    guard let url else { return }
                    let name = url.lastPathComponent.isEmpty ? "shared_image.png" : url.lastPathComponent
                    let dest = batchDir.appendingPathComponent(name)
                    if (try? FileManager.default.copyItem(at: url, to: dest)) != nil {
                        lock.lock()
                        savedCount += 1
                        lock.unlock()
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.data.identifier) {
                group.enter()
                provider.loadFileRepresentation(forTypeIdentifier: UTType.data.identifier) { url, _ in
                    defer { group.leave() }
                    guard let url else { return }
                    let name = url.lastPathComponent.isEmpty ? "shared_file" : url.lastPathComponent
                    let dest = batchDir.appendingPathComponent(name)
                    if (try? FileManager.default.copyItem(at: url, to: dest)) != nil {
                        lock.lock()
                        savedCount += 1
                        lock.unlock()
                    }
                }
            }
        }

        group.notify(queue: .main) { [weak self] in
            if savedCount > 0, let url = URL(string: "aavija://share?batch=\(batchId)") {
                NSWorkspace.shared.open(url)
            } else {
                try? FileManager.default.removeItem(at: batchDir)
            }
            self?.extensionContext?.completeRequest(returningItems: nil)
        }
    }
}
