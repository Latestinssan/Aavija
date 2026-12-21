import Darwin
import Foundation
import SystemConfiguration

/// GA4 Measurement Protocol analytics for the macOS app.
///
/// The same event names and parameters are used on Android and Windows so one
/// Firebase/GA4 property can report every platform. Events are queued locally
/// and retried; they are removed only after a 2xx response. If
/// `AnalyticsConfig.local.json` is missing or still contains placeholders, every
/// call is a no-op.
///
/// Privacy: never sends filenames, paths, contents, contacts, emails, account
/// IDs, SSIDs or precise location. File categories and size buckets are derived
/// locally from an extension/size and only the bucket is sent.
final class DesktopAnalytics: @unchecked Sendable {
    static let shared = DesktopAnalytics()

    /// `macos`, `windows` or `ios`. Set once at launch before the first event.
    nonisolated(unsafe) static var platformName = "macos"

    struct TransferToken {
        let eventId: String
        let transferId: String
        let direction: String
        let sourcePlatform: String
        let destinationPlatform: String
        let fileCategory: String
        let fileSizeBucket: String
        let startedAt: Date
    }

    private struct QueuedEvent: Codable {
        let name: String
        let params: [String: String]
    }

    private struct QueueState: Codable {
        var clientId: String
        var queue: [QueuedEvent]
    }

    private struct Config: Decodable {
        let measurementId: String?
        /// Firebase app ID for Firebase-backed properties; preferred when set.
        let firebaseAppId: String?
        let apiSecret: String?
        let debugMode: Bool?
    }

    private let queue = DispatchQueue(label: "com.aartiq.aavija.analytics")
    private let storageDir: URL
    private let queueURL: URL
    private let configURL: URL
    private var timer: DispatchSourceTimer?

    private var config: Config?
    private var state: QueueState
    private var enabled = true
    private var flushing = false
    private var appOpenLogged = false

    private var sessionActive = false
    private var sessionId = ""
    private var sessionStartedAt: Date?
    private var activeMsAccumulated: Int64 = 0
    private var activeSegmentStarted: Date?
    private var sessionHadSuccess = false
    private var sessionSawOffline = false
    private var sessionSawOnline = false

    private static let maxQueue = 500
    private static let sessionURL: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Aavija", isDirectory: true)
        return dir.appendingPathComponent("analytics_session.json")
    }()

    private init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Aavija", isDirectory: true)
        storageDir = dir
        queueURL = dir.appendingPathComponent("analytics_queue.json")
        configURL = dir.appendingPathComponent("AnalyticsConfig.local.json")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let clientId = UUID().uuidString
        if let data = try? Data(contentsOf: queueURL),
           let saved = try? JSONDecoder().decode(QueueState.self, from: data) {
            state = saved
        } else {
            state = QueueState(clientId: clientId, queue: [])
        }
        // Local override wins; release builds may bundle the real config
        // generated from GitHub secrets, with the example as a last resort.
        config = Self.loadConfig(at: configURL)
            ?? Bundle.main.url(forResource: "AnalyticsConfig.local", withExtension: "json")
                .flatMap(Self.loadConfig(at:))
            ?? Bundle.main.url(forResource: "AnalyticsConfig.example", withExtension: "json")
                .flatMap(Self.loadConfig(at:))
        recoverPreviousSession()
    }

    // MARK: - Consent

    /// Called at launch with the persisted setting and again whenever it changes.
    func setEnabled(_ value: Bool) {
        queue.async { [weak self] in
            guard let self else { return }
            self.enabled = value
            if !value {
                self.state.queue.removeAll()
                self.saveState()
                self.stopTimer()
            } else {
                self.startTimer()
                self.flush()
            }
        }
    }

    // MARK: - App open and sessions

    /// One app-open event per launched process.
    func recordAppOpen() {
        queue.async { [weak self] in
            guard let self, !self.appOpenLogged else { return }
            self.appOpenLogged = true
            self.enqueue("aavija_app_open", [
                "launch_type": "fresh_process",
                "internet_available": Self.flag(Self.internetAvailable()),
                "local_wifi_available": Self.flag(Self.localWifiAvailable()),
            ])
            self.flush()
        }
    }

    func sessionStarted() {
        queue.async { [weak self] in
            guard let self, !self.sessionActive else { return }
            self.sessionActive = true
            self.sessionId = String(Int(Date().timeIntervalSince1970))
            self.sessionStartedAt = Date()
            self.activeMsAccumulated = 0
            self.activeSegmentStarted = Date()
            self.sessionHadSuccess = false
            self.sessionSawOffline = !Self.internetAvailable()
            self.sessionSawOnline = !self.sessionSawOffline
            self.saveSession()
            self.enqueue("aavija_session_started", [
                "internet_available": Self.flag(Self.internetAvailable()),
                "local_wifi_available": Self.flag(Self.localWifiAvailable()),
            ])
            self.flush()
        }
    }

    /// Active foreground time only; background time is never accumulated.
    func setActive(_ active: Bool) {
        queue.async { [weak self] in
            guard let self, self.sessionActive else { return }
            if active {
                if self.activeSegmentStarted == nil { self.activeSegmentStarted = Date() }
            } else if let started = self.activeSegmentStarted {
                self.activeMsAccumulated += max(0, Int64(Date().timeIntervalSince(started) * 1000))
                self.activeSegmentStarted = nil
                self.saveSession()
            }
        }
    }

    func sessionEnded(reason: String = "backgrounded") {
        queue.async { [weak self] in
            guard let self, self.sessionActive else { return }
            self.closeActiveSegment()
            let activeMs = self.activeMsAccumulated
            let hadSuccess = self.sessionHadSuccess
            let internetState = Self.internetState(offline: self.sessionSawOffline, online: self.sessionSawOnline)
            self.enqueue("aavija_session_ended", [
                // GA4 Measurement Protocol needs engagement time to attribute
                // active time; this is foreground time only.
                "engagement_time_msec": String(activeMs),
                "session_duration_seconds": String(activeMs / 1000),
                "session_duration_bucket": Self.sessionDurationBucket(activeMs),
                "had_successful_transfer": Self.flag(hadSuccess),
                "session_internet_state": internetState,
                "primarily_offline": Self.flag(self.sessionSawOffline && !self.sessionSawOnline),
                "session_end_reason": reason,
                "internet_available": Self.flag(Self.internetAvailable()),
                "local_wifi_available": Self.flag(Self.localWifiAvailable()),
            ])
            self.resetSession()
            self.flush()
        }
    }

    // MARK: - Transfers

    func transferStarted(
        direction: String,
        sourcePlatform: String,
        destinationPlatform: String,
        fileCategory: String,
        sizeBytes: Int64
    ) -> TransferToken {
        let token = TransferToken(
            eventId: UUID().uuidString,
            transferId: UUID().uuidString,
            direction: direction,
            sourcePlatform: sourcePlatform,
            destinationPlatform: destinationPlatform,
            fileCategory: fileCategory,
            fileSizeBucket: Self.sizeBucket(sizeBytes),
            startedAt: Date()
        )
        queue.async { [weak self] in
            guard let self else { return }
            self.noteConnectivity()
            self.enqueue("aavija_transfer_started", self.transferParams(token))
            self.flush()
        }
        return token
    }

    /// Only call after the receiver verified the hash and committed the write,
    /// or after the peer sent an explicit `received` verdict.
    func transferSucceeded(_ token: TransferToken, confirmation: String) {
        queue.async { [weak self] in
            guard let self else { return }
            self.sessionHadSuccess = true
            self.noteConnectivity()
            var params = self.transferParams(token)
            params["transfer_duration_bucket"] = Self.transferDurationBucket(
                Int64(Date().timeIntervalSince(token.startedAt) * 1000))
            params["confirmation"] = confirmation
            self.enqueue("aavija_transfer_success", params)
            self.saveSession()
            self.flush()
        }
    }

    func transferFailed(_ token: TransferToken?) {
        guard let token else { return }
        queue.async { [weak self] in
            guard let self else { return }
            self.noteConnectivity()
            var params = self.transferParams(token)
            params["transfer_duration_bucket"] = Self.transferDurationBucket(
                Int64(Date().timeIntervalSince(token.startedAt) * 1000))
            self.enqueue("aavija_transfer_failed", params)
            self.flush()
        }
    }

    func transferCancelled(
        direction: String,
        sourcePlatform: String,
        destinationPlatform: String,
        fileCategory: String,
        sizeBytes: Int64
    ) {
        queue.async { [weak self] in
            guard let self else { return }
            self.noteConnectivity()
            let token = TransferToken(
                eventId: UUID().uuidString,
                transferId: UUID().uuidString,
                direction: direction,
                sourcePlatform: sourcePlatform,
                destinationPlatform: destinationPlatform,
                fileCategory: fileCategory,
                fileSizeBucket: Self.sizeBucket(sizeBytes),
                startedAt: Date()
            )
            self.enqueue("aavija_transfer_cancelled", self.transferParams(token))
            self.flush()
        }
    }

    private func transferParams(_ token: TransferToken) -> [String: String] {
        var params: [String: String] = [
            "event_id": token.eventId,
            "transfer_id": token.transferId,
            "transfer_direction": token.direction,
            "source_platform": token.sourcePlatform,
            "destination_platform": token.destinationPlatform,
            "file_category": token.fileCategory,
            "file_size_bucket": token.fileSizeBucket,
            "transfer_method": "local_wifi_tls",
            "internet_available": Self.flag(Self.internetAvailable()),
            "local_wifi_available": Self.flag(Self.localWifiAvailable()),
        ]
        if token.direction == "received" || token.direction == "sent" {
            params["transfer_duration_bucket"] = "unknown"
        }
        return params
    }

    // MARK: - Queue and upload

    private func enqueue(_ name: String, _ rawParams: [String: String]) {
        guard enabled, let config, Self.isConfigured(config) else { return }
        var params: [String: String] = [
            "app_version": Self.appVersion(),
            "platform": Self.platformName,
            // `platform` is a reserved GA4 parameter, so a clearly custom
            // dimension is sent too and is what the stats report groups by.
            "app_platform": Self.platformName,
            "os_version": ProcessInfo.processInfo.operatingSystemVersionString,
        ]
        if !sessionId.isEmpty { params["session_id"] = sessionId }
        if config.debugMode == true { params["debug_mode"] = "1" }
        for (key, value) in rawParams {
            params[Self.sanitize(key)] = String(value.prefix(100))
        }
        if params["event_id"] == nil { params["event_id"] = UUID().uuidString }
        state.queue.append(QueuedEvent(name: Self.sanitize(name), params: params))
        if state.queue.count > Self.maxQueue {
            state.queue.removeFirst(state.queue.count - Self.maxQueue)
        }
        saveState()
    }

    private func flush() {
        guard !flushing, enabled, !state.queue.isEmpty,
              let config, Self.isConfigured(config) else { return }
        flushing = true
        let event = state.queue[0]
        var components = URLComponents(string: "https://www.google-analytics.com/mp/collect")!
        var query = [URLQueryItem(name: "api_secret", value: config.apiSecret)]
        if let appId = config.firebaseAppId, Self.isReal(appId) {
            query.insert(URLQueryItem(name: "firebase_app_id", value: appId), at: 0)
        } else {
            query.insert(URLQueryItem(name: "measurement_id", value: config.measurementId), at: 0)
        }
        components.queryItems = query
        var request = URLRequest(url: components.url!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "client_id": state.clientId,
            "events": [["name": event.name, "params": event.params]],
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: payload)

        URLSession.shared.dataTask(with: request) { [weak self] _, response, _ in
            guard let self else { return }
            self.queue.async {
                self.flushing = false
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                if (200..<300).contains(status) {
                    // Remove only what was actually accepted.
                    if self.state.queue.first?.name == event.name {
                        self.state.queue.removeFirst()
                    }
                    self.saveState()
                    self.flush()
                }
            }
        }.resume()
    }

    private func startTimer() {
        guard timer == nil else { return }
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 30, repeating: 30)
        t.setEventHandler { [weak self] in self?.flush() }
        t.resume()
        timer = t
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
    }

    // MARK: - Persistence

    private func saveState() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: queueURL, options: .atomic)
    }

    private struct SessionState: Codable {
        var active: Bool
        var accumulatedMs: Int64
        var hadSuccess: Bool
        var sawOffline: Bool
        var sawOnline: Bool
    }

    private func saveSession() {
        let snapshot = SessionState(
            active: sessionActive,
            accumulatedMs: activeMsAccumulated,
            hadSuccess: sessionHadSuccess,
            sawOffline: sessionSawOffline,
            sawOnline: sessionSawOnline
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: Self.sessionURL, options: .atomic)
        }
    }

    private func resetSession() {
        sessionActive = false
        sessionId = ""
        sessionStartedAt = nil
        activeMsAccumulated = 0
        activeSegmentStarted = nil
        sessionHadSuccess = false
        sessionSawOffline = false
        sessionSawOnline = false
        try? FileManager.default.removeItem(at: Self.sessionURL)
    }

    /// If a previous process died without a proper end, close it using only the
    /// accumulated foreground time, never wall-clock time in the background.
    private func recoverPreviousSession() {
        guard let data = try? Data(contentsOf: Self.sessionURL),
              let previous = try? JSONDecoder().decode(SessionState.self, from: data),
              previous.active else { return }
        let internetState = Self.internetState(offline: previous.sawOffline, online: previous.sawOnline)
        enqueue("aavija_session_ended", [
            "session_duration_seconds": String(previous.accumulatedMs / 1000),
            "session_duration_bucket": Self.sessionDurationBucket(previous.accumulatedMs),
            "had_successful_transfer": Self.flag(previous.hadSuccess),
            "session_internet_state": internetState,
            "primarily_offline": Self.flag(previous.sawOffline && !previous.sawOnline),
            "session_end_reason": "process_terminated",
        ])
        try? FileManager.default.removeItem(at: Self.sessionURL)
    }

    private func closeActiveSegment() {
        if let started = activeSegmentStarted {
            activeMsAccumulated += max(0, Int64(Date().timeIntervalSince(started) * 1000))
            activeSegmentStarted = nil
        }
    }

    private func noteConnectivity() {
        if Self.internetAvailable() { sessionSawOnline = true } else { sessionSawOffline = true }
    }

    // MARK: - Helpers

    private static func loadConfig(at url: URL) -> Config? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Config.self, from: data)
    }

    private static func isReal(_ value: String?) -> Bool {
        guard let value, !value.isEmpty else { return false }
        return !value.contains("REPLACE") && !value.contains("YOUR_")
    }

    private static func isConfigured(_ config: Config) -> Bool {
        guard isReal(config.apiSecret) else { return false }
        return isReal(config.firebaseAppId) || isReal(config.measurementId)
    }

    private static func sanitize(_ value: String) -> String {
        let cleaned = value.lowercased().map { $0.isLetter || $0.isNumber || $0 == "_" ? $0 : "_" }
        return String(String(cleaned).prefix(40))
    }

    private static func flag(_ value: Bool) -> String { value ? "true" : "false" }

    static func fileCategory(extensionName: String) -> String {
        switch extensionName.lowercased() {
        case "jpg", "jpeg", "png", "heic", "heif", "webp", "gif", "bmp": return "photo"
        case "mp4", "mov", "m4v", "mkv", "avi", "webm": return "video"
        case "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "rtf", "csv": return "document"
        default: return "other"
        }
    }

    private static func sizeBucket(_ bytes: Int64) -> String {
        if bytes <= 0 { return "unknown" }
        if bytes < 1_048_576 { return "lt_1mb" }
        if bytes < 10_485_760 { return "1_10mb" }
        if bytes < 104_857_600 { return "10_100mb" }
        return "ge_100mb"
    }

    private static func transferDurationBucket(_ ms: Int64) -> String {
        if ms < 0 { return "unknown" }
        if ms < 5_000 { return "lt_5s" }
        if ms < 30_000 { return "5_30s" }
        if ms < 120_000 { return "30_120s" }
        return "ge_120s"
    }

    private static func sessionDurationBucket(_ ms: Int64) -> String {
        if ms < 0 { return "unknown" }
        if ms < 10_000 { return "lt_10s" }
        if ms < 60_000 { return "10_60s" }
        if ms < 300_000 { return "1_5m" }
        if ms < 900_000 { return "5_15m" }
        return "ge_15m"
    }

    private static func internetState(offline: Bool, online: Bool) -> String {
        switch (offline, online) {
        case (true, true): return "offline_to_online"
        case (true, false): return "offline_only"
        case (false, true): return "online_only"
        default: return "unknown"
        }
    }

    /// Coarse reachability; used only as an event parameter, never to gate transfers.
    static func internetAvailable() -> Bool {
        guard let monitor = SCNetworkReachabilityCreateWithName(nil, "www.google.com") else { return false }
        var flags = SCNetworkReachabilityFlags()
        return SCNetworkReachabilityGetFlags(monitor, &flags) && flags.contains(.reachable)
    }

    static func localWifiAvailable() -> Bool {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return false }
        defer { freeifaddrs(ifaddr) }
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            let interface = current.pointee
            if interface.ifa_addr?.pointee.sa_family == UInt8(AF_INET),
               (String(cString: interface.ifa_name) == "en0") {
                return true
            }
            ptr = interface.ifa_next
        }
        return false
    }

    private static func appVersion() -> String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
    }
}
