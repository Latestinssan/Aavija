import FirebaseAuth
import FirebaseFirestore
import Foundation

/// Firebase Authentication (email/password) plus a minimal Firestore profile.
///
/// Only the signed-in user's own document is written, and Firestore rules
/// enforce the same ownership server-side. Analytics never reads this identity.
@MainActor
final class IOSFirebaseAccount: ObservableObject {
    static let shared = IOSFirebaseAccount()

    @Published private(set) var user: FirebaseAuth.User?
    @Published private(set) var isLoading = false
    @Published var status: String?
    @Published private(set) var profileEmail: String?

    private var handle: AuthStateDidChangeListenerHandle?
    private let db = Firestore.firestore()

    private init() {
        handle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                guard let self else { return }
                self.user = user
                if let user {
                    await self.syncProfile(user)
                } else {
                    self.profileEmail = nil
                }
            }
        }
    }

    var isSignedIn: Bool { user != nil }

    func signIn(email: String, password: String) {
        run { try await Auth.auth().signIn(withEmail: email, password: password) }
    }

    func createAccount(email: String, password: String) {
        run { try await Auth.auth().createUser(withEmail: email, password: password) }
    }

    func resetPassword(email: String) {
        guard !email.isEmpty else { status = "Enter your email first."; return }
        isLoading = true
        Task {
            do {
                try await Auth.auth().sendPasswordReset(withEmail: email)
                isLoading = false
                status = "Password reset email sent."
            } catch {
                isLoading = false
                status = error.localizedDescription
            }
        }
    }

    func signOut() {
        do {
            try Auth.auth().signOut()
            status = "Signed out."
        } catch {
            status = error.localizedDescription
        }
    }

    private func run(_ operation: @escaping () async throws -> Any) {
        guard !isLoading else { return }
        isLoading = true
        status = nil
        Task {
            do {
                _ = try await operation()
                isLoading = false
                status = "Signed in."
            } catch {
                isLoading = false
                status = error.localizedDescription
            }
        }
    }

    /// Creates/updates `users/{uid}` and reads it back. No file or transfer data
    /// is ever written to Firestore.
    private func syncProfile(_ user: FirebaseAuth.User) async {
        let ref = db.collection("users").document(user.uid)
        let data: [String: Any] = [
            "email": user.email ?? "",
            "platform": "ios",
            "lastSeenAt": FieldValue.serverTimestamp(),
        ]
        do {
            try await ref.setData(data, merge: true)
            let snapshot = try await ref.getDocument()
            profileEmail = snapshot.data()?["email"] as? String
        } catch {
            status = "Profile sync failed: \(error.localizedDescription)"
        }
    }
}
