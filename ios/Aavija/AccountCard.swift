import SwiftUI

/// Email/password Firebase Authentication UI. Optional everywhere it appears:
/// pairing and local transfers never require an account.
struct AccountCard: View {
    @ObservedObject private var account = IOSFirebaseAccount.shared
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let user = account.user {
                Label(user.email ?? "Signed in", systemImage: "person.crop.circle.badge.checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.cyan)
                if let profileEmail = account.profileEmail {
                    Text("Firestore profile: \(profileEmail)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Button("Sign out") { account.signOut() }
                    .buttonStyle(.bordered)
            } else {
                TextField("Email", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                SecureField("Password", text: $password)
                    .textContentType(.password)
                    .textFieldStyle(.roundedBorder)
                HStack(spacing: 8) {
                    Button("Sign in") { account.signIn(email: email, password: password) }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)
                    Button("Create account") { account.createAccount(email: email, password: password) }
                        .buttonStyle(.bordered)
                    Button("Reset") { account.resetPassword(email: email) }
                        .buttonStyle(.borderless)
                        .font(.caption)
                }
                .disabled(account.isLoading || email.isEmpty || password.isEmpty)
            }
            if let status = account.status {
                Text(status)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }
}
