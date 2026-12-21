import UIKit
import UniformTypeIdentifiers

/// Share-sheet entry point. It copies the shared items into the App Group
/// inbox and records their names; the main app drains the inbox when it next
/// becomes active and offers them for gesture sending.
///
/// No item content is inspected or uploaded here.
final class ShareViewController: UIViewController {
    private let appGroup = "group.com.aartiq.aavija"
    private let inboxFolder = "ShareInbox"
    private let pendingKey = "aavija.share.pending"

    private let titleLabel = UILabel()
    private let statusLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        titleLabel.text = "Send to Aavija"
        titleLabel.font = .systemFont(ofSize: 22, weight: .bold)
        titleLabel.textAlignment = .center

        statusLabel.text = "Preparing your file…"
        statusLabel.font = .systemFont(ofSize: 14)
        statusLabel.textColor = .secondaryLabel
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [titleLabel, statusLabel])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        importItems()
    }

    private func importItems() {
        guard let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroup
        ) else {
            statusLabel.text = "Aavija's shared container is unavailable. Reinstall the app with its App Group entitlement."
            return
        }

        let inbox = container.appendingPathComponent(inboxFolder, isDirectory: true)
        try? FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)

        let attachments = (extensionContext?.inputItems as? [NSExtensionItem])?
            .flatMap { $0.attachments ?? [] } ?? []
        guard !attachments.isEmpty else {
            finish(message: "Nothing was shared.", saved: [])
            return
        }

        let group = DispatchGroup()
        let lock = NSLock()
        var saved: [String] = []

        for provider in attachments.prefix(5) {
            group.enter()
            // Prefer a real file URL; fall back to copying any data item.
            let type = provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
                ? UTType.fileURL.identifier
                : UTType.data.identifier
            provider.loadItem(forTypeIdentifier: type, options: nil) { item, _ in
                defer { group.leave() }
                var source: URL?
                if let url = item as? URL {
                    source = url
                } else if let url = item as? NSURL {
                    source = url as URL
                } else if let data = item as? Data {
                    let tmp = FileManager.default.temporaryDirectory
                        .appendingPathComponent(UUID().uuidString)
                    try? data.write(to: tmp)
                    source = tmp
                }
                guard let source else { return }

                let accessed = source.startAccessingSecurityScopedResource()
                defer { if accessed { source.stopAccessingSecurityScopedResource() } }
                let destination = inbox.appendingPathComponent(source.lastPathComponent)
                let unique = Self.uniqueURL(destination)
                do {
                    try FileManager.default.copyItem(at: source, to: unique)
                    lock.lock(); saved.append(unique.lastPathComponent); lock.unlock()
                } catch {
                    // Skip unreadable providers; the user sees the count below.
                }
            }
        }

        group.notify(queue: .main) { [weak self] in
            guard let self else { return }
            var pending = UserDefaults(suiteName: self.appGroup)?
                .stringArray(forKey: self.pendingKey) ?? []
            pending.append(contentsOf: saved)
            UserDefaults(suiteName: self.appGroup)?.set(pending, forKey: self.pendingKey)
            self.finish(
                message: saved.isEmpty
                    ? "Aavija couldn't read that file."
                    : "\(saved.count) file\(saved.count == 1 ? "" : "s") ready. Open Aavija to send.",
                saved: saved
            )
        }
    }

    private func finish(message: String, saved: [String]) {
        statusLabel.text = message
        guard !saved.isEmpty else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
                self?.extensionContext?.completeRequest(returningItems: nil)
            }
            return
        }
        // Give the user a moment to read the confirmation, then close.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        }
    }

    private static func uniqueURL(_ url: URL) -> URL {
        guard FileManager.default.fileExists(atPath: url.path) else { return url }
        let base = url.deletingPathExtension()
        let ext = url.pathExtension
        var index = 1
        while true {
            let candidate = base.appendingPathExtension("\(index)")
            let withExt = ext.isEmpty ? candidate : candidate.appendingPathExtension(ext)
            if !FileManager.default.fileExists(atPath: withExt.path) { return withExt }
            index += 1
        }
    }
}
