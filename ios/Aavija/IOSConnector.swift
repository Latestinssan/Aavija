import CryptoKit
import Foundation
import Network
import Security
import UIKit
import UserNotifications

/// Dials a discovered Aavija peer, pairs with the PIN it displays, and sends a
/// file over TLS.
///
/// iOS is the client (like a Mac talking to a phone): the peer listens, shows a
/// PIN, and mints a session token after the proof succeeds. The certificate is
/// self-signed, so pairing is trust-on-first-use bound to the PIN, and the
/// fingerprint seen during pairing is pinned for later sends.
@MainActor
final class IOSConnector: ObservableObject {
    @Published private(set) var status: String?
    @Published private(set) var isBusy = false
    @Published private(set) var isPaired = IOSPairingStore.shared.isPaired

    private let store = IOSPairingStore.shared
    private var connection: NWConnection?

    var pairedDeviceId: String? { store.deviceId }
    var pairedDeviceName: String? { store.deviceName }

    func setStatus(_ text: String) { status = text }

    private static let maxFileBytes: Int64 = 200 * 1024 * 1024
    private static let chunkBytes = 1024 * 1024

    // MARK: - Pairing

    func pair(with device: IOSBrowser.Device, pin: String) {
        guard !isBusy else { return }
        guard pin.count == 6, pin.allSatisfy(\.isNumber) else {
            status = "Enter the 6-digit PIN shown on \(device.name)."
            return
        }
        isBusy = true
        status = "Pairing with \(device.name)…"

        connect(to: device.endpoint, pinned: nil) { [weak self] connection, fingerprint in
            guard let self else { return }
            guard let fingerprint else {
                self.fail("Couldn't read \(device.name)'s certificate.", connection)
                return
            }
            self.readLine(on: connection) { line in
                guard let line,
                      let challenge = try? JSONDecoder().decode(Challenge.self, from: Data(line.utf8)),
                      let salt = try? Pairing.fromHex(challenge.salt)
                else {
                    self.fail("\(device.name) sent a bad challenge.", connection)
                    return
                }
                let proof = Pairing.proof(pin: pin, salt: salt, fingerprint: fingerprint)
                let message = PairMessage(proof: Pairing.hex(proof), name: UIDevice.current.name)
                self.sendJSON(message, on: connection) {
                    self.readLine(on: connection) { verdictLine in
                        guard let verdictLine,
                              let verdict = try? JSONDecoder().decode(PairResponse.self, from: Data(verdictLine.utf8))
                        else {
                            self.fail("\(device.name) sent a bad reply.", connection)
                            return
                        }
                        switch verdict.type {
                        case "paired":
                            if let token = verdict.token {
                                self.store.tokenHex = token
                                self.store.pinnedFingerprint = fingerprint
                                self.store.deviceName = device.name
                                self.store.deviceId = device.id
                            }
                            self.isPaired = self.store.isPaired
                            self.isBusy = false
                            self.status = "Paired with \(device.name) ✓"
                            connection.cancel()
                        case "locked":
                            self.fail("Too many wrong PINs. Try again in a few minutes.", connection)
                        default:
                            self.fail("Wrong PIN. Check the code on \(device.name) and try again.", connection)
                        }
                    }
                }
            }
        }
    }

    func unpair() {
        store.clear()
        isPaired = false
        status = "Unpaired."
    }

    // MARK: - Sending

    func send(fileURL: URL, to device: IOSBrowser.Device) {
        guard !isBusy else { return }
        guard let token = store.tokenHex, store.deviceId == device.id else {
            status = "Pair with \(device.name) first."
            return
        }
        guard let pinned = store.pinnedFingerprint else {
            status = "Pair with \(device.name) again."
            return
        }

        let accessed = fileURL.startAccessingSecurityScopedResource()
        defer { if accessed { fileURL.stopAccessingSecurityScopedResource() } }
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            status = "Couldn't read that file: \(error.localizedDescription)"
            return
        }
        guard Int64(data.count) <= Self.maxFileBytes else {
            status = "File too large (max 200 MB)."
            return
        }

        isBusy = true
        status = "Sending \(fileURL.lastPathComponent)…"
        let name = fileURL.lastPathComponent
        let startedAt = Date()

        connect(to: device.endpoint, pinned: pinned) { [weak self] connection, fingerprint in
            guard let self else { return }
            guard fingerprint == pinned else {
                self.fail("\(device.name)'s certificate changed. Pair again.", connection)
                return
            }
            // The peer always speaks first with a fresh challenge.
            self.readLine(on: connection) { _ in
                self.sendJSON(AuthMessage(token: token), on: connection) {
                    self.readLine(on: connection) { authLine in
                        guard let authLine,
                              let obj = Self.decodeObject(authLine),
                              (obj["type"] as? String) == "authenticated"
                        else {
                            let reason = authLine.flatMap { Self.decodeObject($0)?["reason"] as? String } ?? "not authenticated"
                            self.fail("\(device.name) refused: \(reason)", connection)
                            return
                        }
                        self.sendFile(data: data, name: name, on: connection, startedAt: startedAt)
                    }
                }
            }
        }
    }

    private func sendFile(data: Data, name: String, on connection: NWConnection, startedAt: Date) {
        let header = FileHeader(
            filename: name,
            size: data.count,
            sha256: SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        )
        guard let headerData = try? JSONEncoder().encode(header),
              let headerLine = String(data: headerData, encoding: .utf8)
        else {
            fail("Couldn't build the file header.", connection)
            return
        }
        connection.send(content: Data((headerLine + "\n").utf8), completion: .contentProcessed { _ in
            MainActor.assumeIsolated {
                self.sendChunks(data, from: 0, on: connection, startedAt: startedAt)
            }
        })
    }

    private func sendChunks(_ data: Data, from offset: Int, on connection: NWConnection, startedAt: Date) {
        if offset >= data.count {
            readVerdict(on: connection, startedAt: startedAt)
            return
        }
        let end = min(offset + Self.chunkBytes, data.count)
        connection.send(content: data.subdata(in: offset..<end), completion: .contentProcessed { [weak self] error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if error != nil {
                    self.fail("The connection dropped while sending.", connection)
                    return
                }
                self.sendChunks(data, from: end, on: connection, startedAt: startedAt)
            }
        })
    }

    private func readVerdict(on connection: NWConnection, startedAt: Date) {
        readLine(on: connection) { [weak self] line in
            guard let self else { return }
            self.isBusy = false
            let obj = line.flatMap(Self.decodeObject)
            switch obj?["type"] as? String {
            case "received":
                let ms = Int(Date().timeIntervalSince(startedAt) * 1000)
                self.status = "Sent ✓ (\(ms / 1000)s)"
                self.notifySent()
            case "failed":
                self.status = "The other device rejected the file: \(obj?["reason"] as? String ?? "unknown")"
            default:
                self.status = "No confirmation from the other device."
            }
            connection.cancel()
        }
    }

    // MARK: - Connection

    private final class FingerprintBox: @unchecked Sendable {
        var value: String?
    }

    private func connect(
        to endpoint: NWEndpoint,
        pinned: String?,
        onReady: @escaping @MainActor (NWConnection, String?) -> Void
    ) {
        let tls = NWProtocolTLS.Options()
        let box = FingerprintBox()
        sec_protocol_options_set_verify_block(
            tls.securityProtocolOptions,
            { metadata, _, completion in
                // Trust on first use during pairing; pin afterwards.
                let fingerprint = Pairing.peerFingerprint(from: metadata)
                box.value = fingerprint
                if let pinned {
                    completion(fingerprint == pinned)
                } else {
                    completion(true)
                }
            },
            .main
        )

        let connection = NWConnection(to: endpoint, using: NWParameters(tls: tls))
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .ready:
                    onReady(connection, box.value)
                case .failed(let error):
                    self?.fail("Can't reach the device: \(error.localizedDescription)", connection)
                case .waiting(let error):
                    self?.fail("Can't reach the device: \(error.localizedDescription)", connection)
                default:
                    break
                }
            }
        }
        connection.start(queue: .main)
        self.connection = connection
    }

    private final class LineBox: @unchecked Sendable {
        var data = Data()
    }

    private func readLine(on connection: NWConnection, completion: @escaping @MainActor (String?) -> Void) {
        let box = LineBox()
        func step() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { data, _, isComplete, error in
                MainActor.assumeIsolated {
                    if let byte = data?.first {
                        if byte == 0x0A {
                            completion(String(data: box.data, encoding: .utf8))
                            return
                        }
                        box.data.append(byte)
                        step()
                        return
                    }
                    if isComplete || error != nil {
                        completion(nil)
                    }
                }
            }
        }
        step()
    }

    private func sendJSON<T: Encodable>(_ value: T, on connection: NWConnection, then next: @escaping @MainActor () -> Void) {
        guard let data = try? JSONEncoder().encode(value),
              let line = String(data: data, encoding: .utf8)
        else {
            fail("Couldn't encode a message.", connection)
            return
        }
        connection.send(content: Data((line + "\n").utf8), completion: .contentProcessed { error in
            MainActor.assumeIsolated {
                if error != nil {
                    self.fail("The connection dropped.", connection)
                } else {
                    next()
                }
            }
        })
    }

    private func fail(_ message: String, _ connection: NWConnection) {
        isBusy = false
        status = message
        connection.cancel()
    }

    private static func decodeObject(_ line: String) -> [String: Any]? {
        try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
    }

    private func notifySent() {
        let content = UNMutableNotificationContent()
        content.title = "Aavija"
        content.body = "File sent ✓"
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        )
    }
}

// MARK: - Wire messages (same shape as the macOS client)

private struct Challenge: Decodable {
    let type: String
    let salt: String
}

private struct PairMessage: Encodable {
    let type = "pair"
    let proof: String
    let name: String
}

private struct PairResponse: Decodable {
    let type: String
    let token: String?
    let reason: String?
    let retryAfterMs: Double?
}

private struct AuthMessage: Encodable {
    let type = "auth"
    let token: String
}

private struct FileHeader: Encodable {
    let type = "file"
    let filename: String
    let size: Int
    let sha256: String
}
