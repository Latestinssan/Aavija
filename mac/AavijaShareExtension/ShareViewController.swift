import AppKit
import Foundation
import UniformTypeIdentifiers

/// macOS Share Extension entry point.
///
/// Appears in Finder, Photos, Preview, and other macOS apps under Share -> Aavija.
/// Hands shared file URLs directly to the host Aavija.app via
/// `NSWorkspace.shared.open(_:withApplicationAt:)` so macOS LaunchServices
/// grants sandbox read access without requiring a provisioning-profile App Group.
final class ShareViewController: NSViewController {

    private let statusLabel = NSTextField(labelWithString: "Opening Aavija…")
    private var didStart = false

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 260, height: 88))
        statusLabel.alignment = .center
        statusLabel.font = .systemFont(ofSize: 13, weight: .medium)
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        let spinner = NSProgressIndicator()
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.startAnimation(nil)
        spinner.translatesAutoresizingMaskIntoConstraints = false

        root.addSubview(spinner)
        root.addSubview(statusLabel)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            spinner.topAnchor.constraint(equalTo: root.topAnchor, constant: 18),
            statusLabel.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            statusLabel.topAnchor.constraint(equalTo: spinner.bottomAnchor, constant: 10),
        ])

        self.view = root
        self.preferredContentSize = NSSize(width: 260, height: 88)
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        guard !didStart else { return }
        didStart = true
        handleShare()
    }

    private func hostAppURL() -> URL {
        // .../Aavija.app/Contents/PlugIns/AavijaShareExtension.appex -> .../Aavija.app
        Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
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

        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AavijaShare_\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let group = DispatchGroup()
        let lock = NSLock()
        var urlsToOpen: [URL] = []

        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                group.enter()
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    defer { group.leave() }
                    let sourceURL: URL? = {
                        if let url = item as? URL { return url }
                        if let data = item as? Data { return URL(dataRepresentation: data, relativeTo: nil) }
                        if let str = item as? String { return URL(string: str) }
                        return nil
                    }()
                    guard let sourceURL, sourceURL.isFileURL else { return }
                    lock.lock()
                    urlsToOpen.append(sourceURL)
                    lock.unlock()
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                group.enter()
                provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
                    defer { group.leave() }
                    guard let url else { return }
                    let name = url.lastPathComponent.isEmpty ? "shared_image.png" : url.lastPathComponent
                    let dest = tempDir.appendingPathComponent(name)
                    if (try? FileManager.default.copyItem(at: url, to: dest)) != nil {
                        lock.lock()
                        urlsToOpen.append(dest)
                        lock.unlock()
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.data.identifier) {
                group.enter()
                provider.loadFileRepresentation(forTypeIdentifier: UTType.data.identifier) { url, _ in
                    defer { group.leave() }
                    guard let url else { return }
                    let name = url.lastPathComponent.isEmpty ? "shared_file" : url.lastPathComponent
                    let dest = tempDir.appendingPathComponent(name)
                    if (try? FileManager.default.copyItem(at: url, to: dest)) != nil {
                        lock.lock()
                        urlsToOpen.append(dest)
                        lock.unlock()
                    }
                }
            }
        }

        group.notify(queue: .main) { [weak self] in
            guard let self else { return }
            guard !urlsToOpen.isEmpty else {
                self.extensionContext?.completeRequest(returningItems: nil)
                return
            }

            let appURL = self.hostAppURL()
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.open(urlsToOpen, withApplicationAt: appURL, configuration: config) { _, _ in
                DispatchQueue.main.async {
                    self.extensionContext?.completeRequest(returningItems: nil)
                }
            }
        }
    }
}
