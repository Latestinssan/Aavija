import AppKit
import CryptoKit
import Foundation
import Network

/// Optional Google sign-in for the macOS app.
///
/// No native Google/Firebase SDK is bundled, so this uses the installed-app
/// flow: authorization code + PKCE in the system browser, a loopback redirect,
/// then a Firebase Auth REST exchange. If `AuthConfig.local.json` is missing or
/// still contains placeholders, sign-in reports itself unavailable.
///
/// Sign-in identity is never sent to analytics.
@MainActor
final class DesktopAuthService: ObservableObject {
    static let shared = DesktopAuthService()

    struct AuthUser: Codable, Equatable {
        let email: String
        let localId: String
        let displayName: String
        let idToken: String
    }

    private struct AuthConfig: Decodable {
        let firebaseApiKey: String?
        let googleClientId: String?
        let googleClientSecret: String?
        let redirectUri: String?
    }

    @Published private(set) var currentUser: AuthUser?
    var onChange: (() -> Void)?

    private var config: AuthConfig?
    private var listener: NWListener?
    private var state: String?

    private init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Aavija", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        config = Self.loadConfig(
            primary: dir.appendingPathComponent("AuthConfig.local.json"),
            bundled: Bundle.main.url(forResource: "AuthConfig.local", withExtension: "json"),
            example: Bundle.main.url(forResource: "AuthConfig.example", withExtension: "json")
        )
        if let data = try? Data(contentsOf: dir.appendingPathComponent("auth_user.json")) {
            currentUser = try? JSONDecoder().decode(AuthUser.self, from: data)
        }
    }

    var isConfigured: Bool {
        guard let config else { return false }
        return Self.isReal(config.firebaseApiKey)
            && Self.isReal(config.googleClientId)
            && Self.isReal(config.redirectUri)
    }

    func signIn(completion: @escaping @Sendable (AuthUser?) -> Void) {
        guard let config, isConfigured,
              let redirect = config.redirectUri.flatMap(URL.init(string:)),
              let host = redirect.host, let port = redirect.port
        else { completion(nil); return }

        let state = UUID().uuidString
        self.state = state
        let verifier = Self.randomVerifier()
        let challenge = Self.base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: config.googleClientId),
            URLQueryItem(name: "redirect_uri", value: redirect.absoluteString),
            URLQueryItem(name: "scope", value: "openid email profile"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "prompt", value: "select_account"),
        ]

        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let nwPort = NWEndpoint.Port(rawValue: UInt16(clamping: port)) ?? .any
            let l = try NWListener(using: params, on: nwPort)
            l.newConnectionHandler = { [weak self] connection in
                Task { @MainActor in
                    self?.handle(connection, verifier: verifier, config: config, redirect: redirect, completion: completion)
                }
            }
            l.start(queue: .main)
            listener = l
        } catch {
            completion(nil)
            return
        }

        NSWorkspace.shared.open(components.url!)
    }

    func signOut() {
        currentUser = nil
        let url = Self.userFile
        try? FileManager.default.removeItem(at: url)
        onChange?()
    }

    // MARK: - Loopback callback

    private func handle(
        _ connection: NWConnection,
        verifier: String,
        config: AuthConfig,
        redirect: URL,
        completion: @escaping @Sendable (AuthUser?) -> Void
    ) {
        connection.start(queue: .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, _, _ in
            guard let self else { return }
            let request = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            let firstLine = request.split(separator: "\r\n").first.map(String.init) ?? ""
            let path = firstLine.split(separator: " ").dropFirst().first.map(String.init) ?? ""
            let query = URLComponents(string: "http://localhost\(path)")?.queryItems ?? []
            let code = query.first(where: { $0.name == "code" })?.value
            let returnedState = query.first(where: { $0.name == "state" })?.value

            let ok = code != nil && returnedState == self.state
            let body = "<!doctype html><meta charset=\"utf-8\"><title>Aavija</title>" +
                "<body style=\"font-family:system-ui;padding:48px;text-align:center\"><h2>" +
                (ok ? "You're signed in. Return to Aavija." : "Sign-in was cancelled.") +
                "</h2></body>"
            let response = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)"
            connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in connection.cancel() })

            self.listener?.cancel()
            self.listener = nil
            guard ok, let code else { completion(nil); return }
            Task { @MainActor in
                let user = await self.exchange(code: code, verifier: verifier, config: config, redirect: redirect)
                completion(user)
            }
        }
    }

    private func exchange(code: String, verifier: String, config: AuthConfig, redirect: URL) async -> AuthUser? {
        var form: [String: String] = [
            "code": code,
            "client_id": config.googleClientId ?? "",
            "redirect_uri": redirect.absoluteString,
            "grant_type": "authorization_code",
            "code_verifier": verifier,
        ]
        if let secret = config.googleClientSecret, Self.isReal(secret) { form["client_secret"] = secret }

        guard let tokenData = await Self.postForm("https://oauth2.googleapis.com/token", form),
              let tokenJSON = try? JSONSerialization.jsonObject(with: tokenData) as? [String: Any],
              let idToken = tokenJSON["id_token"] as? String
        else { return nil }

        let firebaseBody = [
            "postBody": "id_token=\(idToken)&providerId=google.com",
            "requestUri": redirect.absoluteString,
            "returnSecureToken": "true",
        ]
        guard let firebaseURL = URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=\(config.firebaseApiKey ?? "")"),
              let fbData = await Self.postJSON(firebaseURL, firebaseBody),
              let fb = try? JSONSerialization.jsonObject(with: fbData) as? [String: Any]
        else { return nil }

        let user = AuthUser(
            email: fb["email"] as? String ?? "",
            localId: fb["localId"] as? String ?? "",
            displayName: fb["displayName"] as? String ?? "",
            idToken: fb["idToken"] as? String ?? idToken
        )
        currentUser = user
        if let data = try? JSONEncoder().encode(user) {
            try? data.write(to: Self.userFile, options: .atomic)
        }
        onChange?()
        return user
    }

    // MARK: - Helpers

    private static var userFile: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Aavija", isDirectory: true)
            .appendingPathComponent("auth_user.json")
    }

    private static func postForm(_ url: String, _ form: [String: String]) async -> Data? {
        guard let target = URL(string: url) else { return nil }
        var request = URLRequest(url: target)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let encoded = form.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? $0.value)" }
            .joined(separator: "&")
        request.httpBody = Data(encoded.utf8)
        return await responseData(request)
    }

    private static func postJSON(_ url: URL, _ body: [String: String]) async -> Data? {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        return await responseData(request)
    }

    private static func responseData(_ request: URLRequest) async -> Data? {
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode ?? 0 < 400 else { return nil }
            return data
        } catch { return nil }
    }

    private static func loadConfig(primary: URL, bundled: URL?, example: URL?) -> AuthConfig? {
        for candidate in [primary, bundled, example].compactMap({ $0 }) {
            if let data = try? Data(contentsOf: candidate) {
                return try? JSONDecoder().decode(AuthConfig.self, from: data)
            }
        }
        return nil
    }

    private static func isReal(_ value: String?) -> Bool {
        guard let value, !value.isEmpty else { return false }
        return !value.contains("REPLACE") && !value.contains("YOUR_")
    }

    private static func randomVerifier() -> String {
        base64URL(Data((0..<48).map { _ in UInt8.random(in: 0...255) }))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
