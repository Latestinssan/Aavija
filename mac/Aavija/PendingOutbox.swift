import CryptoKit
import Foundation

/// Persistent outbox for files shared via the macOS Share Extension or Open With.
/// Files are copied into Application Support so they remain available even if
/// the target device is offline and reconnects later.
@MainActor
final class PendingOutbox: ObservableObject {
    static let appGroupId = "group.com.aartiq.aavija"

    struct PreparedFile: Identifiable, Hashable {
        let id = UUID()
        let localURL: URL
        let fileName: String
        let size: Int64
        let sha256: String
    }

    struct PendingTransfer: Codable, Identifiable, Equatable {
        let id: String
        let targetId: String
        let targetName: String
        let localPath: String
        let fileName: String
        let size: Int64
        let sha256: String
        let createdAt: TimeInterval
    }

    @Published private(set) var items: [PendingTransfer] = []

    private let dir: URL
    private let manifestURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        self.dir = appSupport.appendingPathComponent("Aavija/PendingOutbox", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.manifestURL = dir.appendingPathComponent("queue.json")
        load()
    }

    /// Copies user-selected or share-extension URLs into the app's outbox storage.
    nonisolated static func stageURLs(_ urls: [URL], into outboxDir: URL? = nil, maxBytes: Int64 = 200 * 1024 * 1024) -> [PreparedFile] {
        let baseDir: URL = {
            if let outboxDir { return outboxDir }
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            return appSupport.appendingPathComponent("Aavija/PendingOutbox", isDirectory: true)
        }()
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)

        var result: [PreparedFile] = []
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            let name = url.lastPathComponent.isEmpty ? "shared_file" : url.lastPathComponent
            let dest = baseDir.appendingPathComponent("\(UUID().uuidString)_\(name)")
            do {
                if FileManager.default.fileExists(atPath: dest.path) {
                    try FileManager.default.removeItem(at: dest)
                }
                try FileManager.default.copyItem(at: url, to: dest)
                let data = try Data(contentsOf: dest)
                if Int64(data.count) > maxBytes {
                    try? FileManager.default.removeItem(at: dest)
                    continue
                }
                let sha = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                result.append(PreparedFile(
                    localURL: dest,
                    fileName: name,
                    size: Int64(data.count),
                    sha256: sha
                ))
            } catch {
                try? FileManager.default.removeItem(at: dest)
            }
        }
        return result
    }

    /// Reads files staged by the Share Extension inside the shared App Group container.
    func consumeShareBatch(batchId: String) -> [PreparedFile] {
        guard let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupId) else {
            return []
        }
        let batchDir = groupURL.appendingPathComponent("PendingShares/\(batchId)", isDirectory: true)
        let files = (try? FileManager.default.contentsOfDirectory(
            at: batchDir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ))?.filter { $0.lastPathComponent != "manifest.json" } ?? []

        let staged = Self.stageURLs(files, into: dir, maxBytes: MacSettingsStore.shared.maxFileBytes)
        try? FileManager.default.removeItem(at: batchDir)
        return staged
    }

    func enqueue(_ files: [PreparedFile], targetId: String, targetName: String) {
        for f in files {
            let item = PendingTransfer(
                id: UUID().uuidString,
                targetId: targetId,
                targetName: targetName,
                localPath: f.localURL.path,
                fileName: f.fileName,
                size: f.size,
                sha256: f.sha256,
                createdAt: Date().timeIntervalSince1970
            )
            items.append(item)
        }
        save()
    }

    func discardStaged(_ files: [PreparedFile]) {
        for f in files {
            try? FileManager.default.removeItem(at: f.localURL)
        }
    }

    func markDelivered(id: String) {
        if let removed = items.first(where: { $0.id == id }) {
            try? FileManager.default.removeItem(atPath: removed.localPath)
        }
        items.removeAll { $0.id == id }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: manifestURL),
              let decoded = try? JSONDecoder().decode([PendingTransfer].self, from: data)
        else { return }
        items = decoded.filter { FileManager.default.fileExists(atPath: $0.localPath) }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: manifestURL, options: [.atomic])
    }
}
