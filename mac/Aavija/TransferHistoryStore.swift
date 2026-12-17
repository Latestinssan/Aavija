import Foundation

/// Persists recent file transfers on macOS and inspects the filesystem to
/// report whether each file is still Available or has been Moved / Deleted.
@MainActor
final class TransferHistoryStore: ObservableObject {
    static let shared = TransferHistoryStore()

    enum Direction: String, Codable {
        case sent = "Sent"
        case received = "Received"
    }

    enum FileStatus: String {
        case available = "Available"
        case movedOrDeleted = "Deleted / Moved"
        case failed = "Failed"
    }

    struct Record: Codable, Identifiable, Equatable {
        let id: String
        let direction: Direction
        let fileName: String
        let sizeBytes: Int64
        let peerName: String
        let filePath: String?
        let timestamp: TimeInterval
        let success: Bool
    }

    @Published private(set) var records: [Record] = []

    private let fileURL: URL

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("Aavija", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("transfer_history.json")
        load()
    }

    func add(
        direction: Direction,
        fileName: String,
        sizeBytes: Int64,
        peerName: String,
        filePath: String?,
        success: Bool = true
    ) {
        let rec = Record(
            id: UUID().uuidString,
            direction: direction,
            fileName: fileName,
            sizeBytes: sizeBytes,
            peerName: peerName,
            filePath: filePath,
            timestamp: Date().timeIntervalSince1970,
            success: success
        )
        records = ([rec] + records).prefix(50).map { $0 }
        save()
    }

    func clear() {
        records = []
        save()
    }

    func status(for record: Record) -> FileStatus {
        guard record.success else { return .failed }
        if let path = record.filePath, FileManager.default.fileExists(atPath: path) {
            return .available
        }
        return .movedOrDeleted
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([Record].self, from: data)
        else { return }
        records = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }
}
