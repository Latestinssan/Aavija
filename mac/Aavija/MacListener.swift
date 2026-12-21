import CryptoKit
import Foundation
import Network
import Security

/// TLS TCP listener on macOS so Windows PCs (and Android peers) can connect
/// directly to this Mac to pair and send files.
@MainActor
final class MacListener: ObservableObject {
    @Published private(set) var port: UInt16 = 0
    @Published private(set) var incomingPairRequestFrom: String?
    @Published private(set) var incomingPairPin: String?
    @Published private(set) var lastStatus: String?

    var onPortReady: ((UInt16) -> Void)?

    private var listener: NWListener?
    private var fingerprintHex: String = ""
    private var activePin: String?
    private var pinExpiresAt: Date = .distantPast
    private let tokenDefaultsKey = "aavija.listener.tokens"

    func start() {
        guard listener == nil else { return }
        guard let (identity, fp) = TlsIdentity.loadOrCreate() else {
            lastStatus = "Could not create TLS identity for listener."
            return
        }
        self.fingerprintHex = fp

        let tlsOpts = NWProtocolTLS.Options()
        if let secIdentity = sec_identity_create(identity) {
            sec_protocol_options_set_local_identity(tlsOpts.securityProtocolOptions, secIdentity)
        }
        let params = NWParameters(tls: tlsOpts, tcp: NWProtocolTCP.Options())

        do {
            let l = try NWListener(using: params, on: .any)
            l.stateUpdateHandler = { [weak self] state in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    switch state {
                    case .ready:
                        if let p = l.port?.rawValue, p > 0 {
                            self.port = p
                            self.onPortReady?(p)
                        }
                    case .failed(let err):
                        self.lastStatus = "Listener failed: \(err.localizedDescription)"
                    default:
                        break
                    }
                }
            }
            l.newConnectionHandler = { [weak self] conn in
                MainActor.assumeIsolated {
                    self?.handleConnection(conn)
                }
            }
            l.start(queue: .main)
            self.listener = l
        } catch {
            lastStatus = "Listener start error: \(error.localizedDescription)"
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        port = 0
    }

    func submitIncomingPin(_ pin: String) {
        activePin = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        pinExpiresAt = Date().addingTimeInterval(120)
    }

    func dismissIncomingPair() {
        incomingPairRequestFrom = nil
        incomingPairPin = nil
        activePin = nil
    }

    private func isValidToken(_ hex: String) -> Bool {
        let tokens = UserDefaults.standard.stringArray(forKey: tokenDefaultsKey) ?? []
        return tokens.contains { $0.caseInsensitiveCompare(hex) == .orderedSame }
    }

    private func mintToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let hex = bytes.map { String(format: "%02x", $0) }.joined()
        var tokens = UserDefaults.standard.stringArray(forKey: tokenDefaultsKey) ?? []
        tokens.append(hex)
        UserDefaults.standard.set(tokens, forKey: tokenDefaultsKey)
        return hex
    }

    private func handleConnection(_ conn: NWConnection) {
        conn.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                if case .ready = state {
                    self?.runSession(on: conn)
                }
            }
        }
        conn.start(queue: .main)
    }

    private func runSession(on conn: NWConnection) {
        var saltBytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, saltBytes.count, &saltBytes)
        let saltData = Data(saltBytes)
        let saltHex = saltData.map { String(format: "%02x", $0) }.joined()

        sendJSON(["type": "challenge", "salt": saltHex], on: conn) { [weak self] ok in
            guard ok else { conn.cancel(); return }
            self?.readLine(on: conn) { line in
                guard let self, let line,
                      let obj = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                      let type = obj["type"] as? String
                else {
                    conn.cancel()
                    return
                }

                switch type {
                case "poll":
                    let name = obj["name"] as? String ?? "Device"
                    if self.activePin == nil || Date() >= self.pinExpiresAt {
                        let pin = Pairing.generatePin()
                        self.activePin = pin
                        self.incomingPairPin = pin
                        self.pinExpiresAt = Date().addingTimeInterval(120)
                    }
                    self.incomingPairRequestFrom = name
                    self.sendJSON(["type": "poll", "action": "pair"], on: conn) { _ in conn.cancel() }

                case "pair":
                    let name = obj["name"] as? String ?? "Device"
                    let proofHex = obj["proof"] as? String ?? ""
                    guard let pin = self.activePin, Date() < self.pinExpiresAt else {
                        let newPin = Pairing.generatePin()
                        self.activePin = newPin
                        self.incomingPairPin = newPin
                        self.pinExpiresAt = Date().addingTimeInterval(120)
                        self.incomingPairRequestFrom = name
                        self.sendJSON(["type": "rejected", "reason": "no pin entered"], on: conn) { _ in conn.cancel() }
                        return
                    }
                    let expected = Pairing.proof(pin: pin, salt: saltData, fingerprint: self.fingerprintHex)
                    let expectedHex = Pairing.hex(expected)
                    if expectedHex.caseInsensitiveCompare(proofHex) == .orderedSame {
                        let token = self.mintToken()
                        self.activePin = nil
                        self.incomingPairPin = nil
                        self.incomingPairRequestFrom = nil
                        self.lastStatus = "Paired with \(name) ✓"
                        self.sendJSON(["type": "paired", "token": token], on: conn) { _ in conn.cancel() }
                    } else {
                        self.sendJSON(["type": "rejected", "reason": "wrong pin"], on: conn) { _ in conn.cancel() }
                    }

                case "auth":
                    let tokenHex = obj["token"] as? String ?? ""
                    guard self.isValidToken(tokenHex) else {
                        self.sendJSON(["type": "rejected", "reason": "unknown token"], on: conn) { _ in conn.cancel() }
                        return
                    }
                    self.sendJSON(["type": "authenticated"], on: conn) { ok in
                        guard ok else { conn.cancel(); return }
                        self.readNextCommand(on: conn)
                    }

                case "ping":
                    self.sendJSON(["type": "pong", "outgoing": 0, "gestureGate": false], on: conn) { _ in conn.cancel() }

                default:
                    conn.cancel()
                }
            }
        }
    }

    private func readNextCommand(on conn: NWConnection) {
        readLine(on: conn) { [weak self] line in
            guard let self, let line,
                  let obj = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
            else {
                conn.cancel()
                return
            }
            if (obj["type"] as? String) == "receive" {
                self.sendJSON(["type": "idle"], on: conn) { _ in conn.cancel() }
                return
            }
            guard (obj["type"] as? String) == "file",
                  let filename = obj["filename"] as? String,
                  let size = obj["size"] as? Int,
                  let sha256 = obj["sha256"] as? String
            else {
                self.sendJSON(["type": "failed", "reason": "bad header"], on: conn) { _ in conn.cancel() }
                return
            }
            self.receiveFileBody(filename: filename, size: size, sha256: sha256, on: conn)
        }
    }

    private final class BufferBox: @unchecked Sendable {
        var data = Data()
    }

    private func receiveFileBody(filename: String, size: Int, sha256: String, on conn: NWConnection) {
        // Category comes from the extension only; the filename never leaves the app.
        let analyticsToken = DesktopAnalytics.shared.transferStarted(
            direction: "received",
            sourcePlatform: "android",
            destinationPlatform: "macos",
            fileCategory: DesktopAnalytics.fileCategory(extensionName: (filename as NSString).pathExtension),
            sizeBytes: Int64(size)
        )
        let box = BufferBox()
        func recvMore() {
            conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
                MainActor.assumeIsolated {
                    guard let self else { conn.cancel(); return }
                    if let data { box.data.append(data) }
                    if box.data.count >= size {
                        let payload = Data(box.data.prefix(size))
                        let res = FileReceiver.write(
                            name: filename,
                            size: size,
                            sha256: sha256,
                            data: payload,
                            customFolder: MacSettingsStore.shared.downloadFolderPath
                        )
                        switch res {
                        case .ok(let path):
                            // Authoritative success: hash verified and write committed.
                            DesktopAnalytics.shared.transferSucceeded(analyticsToken, confirmation: "receiver_commit")
                            AavijaSound.shared.transferComplete()
                            AavijaNotifications.shared.notifyFileReceived(filename: filename, path: path)
                            TransferHistoryStore.shared.add(
                                direction: .received,
                                fileName: filename,
                                sizeBytes: Int64(size),
                                peerName: "LAN Peer",
                                filePath: path,
                                success: true
                            )
                            self.lastStatus = "Received \(filename) ✓"
                            self.sendJSON(["type": "received"], on: conn) { _ in conn.cancel() }
                        case .failed(let reason):
                            DesktopAnalytics.shared.transferFailed(analyticsToken)
                            self.sendJSON(["type": "failed", "reason": reason], on: conn) { _ in conn.cancel() }
                        }
                        return
                    }
                    if isComplete || error != nil {
                        conn.cancel()
                        return
                    }
                    recvMore()
                }
            }
        }
        recvMore()
    }

    private func sendJSON(_ dict: [String: Any], on conn: NWConnection, completion: @escaping @MainActor (Bool) -> Void) {
        guard let data = try? JSONSerialization.data(withJSONObject: dict),
              let str = String(data: data, encoding: .utf8)
        else {
            completion(false)
            return
        }
        let payload = Data((str + "\n").utf8)
        conn.send(content: payload, completion: .contentProcessed { err in
            MainActor.assumeIsolated { completion(err == nil) }
        })
    }

    private func readLine(on conn: NWConnection, completion: @escaping @MainActor (String?) -> Void) {
        let box = BufferBox()
        func step() {
            conn.receive(minimumIncompleteLength: 1, maximumLength: 1) { data, _, isComplete, error in
                MainActor.assumeIsolated {
                    if let data, let b = data.first {
                        if b == 0x0A {
                            let s = String(data: box.data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
                            completion(s)
                            return
                        }
                        box.data.append(b)
                        if box.data.count < 16384 {
                            step()
                            return
                        }
                    }
                    if isComplete || error != nil {
                        completion(nil)
                    } else {
                        step()
                    }
                }
            }
        }
        step()
    }
}
