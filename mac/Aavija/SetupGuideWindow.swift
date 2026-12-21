import AppKit
import SwiftUI

/// Manages the standalone translucent Setup Guide window on macOS.
@MainActor
final class SetupGuideWindowCoordinator {
    static let shared = SetupGuideWindowCoordinator()

    private var window: NSWindow?

    func showIfNeeded() {
        if !UserDefaults.standard.bool(forKey: "aavija.mac.setupGuideComplete") {
            show()
        }
    }

    func show() {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let view = TranslucentSetupGuideView(onComplete: { [weak self] in
            UserDefaults.standard.set(true, forKey: "aavija.mac.setupGuideComplete")
            self?.close()
        })

        let hosting = NSHostingController(rootView: view)
        let visualEffect = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 460, height: 500))
        visualEffect.material = .hudWindow
        visualEffect.blendingMode = .behindWindow
        visualEffect.state = .active
        visualEffect.wantsLayer = true
        visualEffect.layer?.cornerRadius = 24
        visualEffect.layer?.masksToBounds = true

        hosting.view.frame = visualEffect.bounds
        hosting.view.autoresizingMask = [.width, .height]
        visualEffect.addSubview(hosting.view)

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 500),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.backgroundColor = .clear
        win.isOpaque = false
        win.hasShadow = true
        win.isMovableByWindowBackground = true
        win.contentView = visualEffect
        win.isReleasedWhenClosed = false
        win.center()

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
        self.window = win
    }

    func close() {
        window?.close()
        window = nil
    }
}

private struct TranslucentSetupGuideView: View {
    let onComplete: () -> Void

    @State private var step = 0
    @State private var drift = false
    @State private var authStatus: String?
    @ObservedObject private var auth = DesktopAuthService.shared

    private struct Page {
        let icon: String
        let accent: Color
        let title: String
        let subtitle: String
        let action: String
        var isSignIn = false
    }

    private let pages: [Page] = [
        Page(
            icon: "sparkles",
            accent: Color(red: 0.22, green: 0.78, blue: 0.90),
            title: "Come here.",
            subtitle: "Aavija brings files to you over your local Wi-Fi — private, encrypted, and zero cloud.",
            action: "Begin"
        ),
        Page(
            icon: "wifi",
            accent: Color(red: 0.24, green: 0.82, blue: 0.65),
            title: "Find your devices.",
            subtitle: "Put your Mac, Windows PC, and Android phone on the same Wi-Fi. Open Aavija on your phone and tap this Mac.",
            action: "Next"
        ),
        Page(
            icon: "person.badge.key",
            accent: Color(red: 0.45, green: 0.65, blue: 0.98),
            title: "Sign in with Google.",
            subtitle: "Optional. It only links your account for optional cloud features. Pairing and local Wi-Fi transfers never need it.",
            action: "Continue",
            isSignIn: true
        ),
        Page(
            icon: "lock.shield",
            accent: Color(red: 0.45, green: 0.65, blue: 0.98),
            title: "Confirm the PIN.",
            subtitle: "A secure one-time 6-digit PIN appears in Aavija. Enter it on your device to pin TLS certificates.",
            action: "Next"
        ),
        Page(
            icon: "hand.raised.fingers.spread",
            accent: Color(red: 0.35, green: 0.85, blue: 0.95),
            title: "Share anywhere.",
            subtitle: "Right-click any file and choose Share → Aavija, drop onto the translucent widget, or grab & release in mid-air.",
            action: "Finish Setup"
        ),
    ]

    var body: some View {
        let page = pages[step]

        VStack(spacing: 18) {
            // Orbital glassmorphic hero visual
            ZStack {
                RoundedRectangle(cornerRadius: 20)
                    .fill(
                        LinearGradient(
                            colors: [page.accent.opacity(0.22), Color.black.opacity(0.35)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.white.opacity(0.16), lineWidth: 1)
                    )

                ForEach(0..<18, id: \.self) { i in
                    Circle()
                        .fill(page.accent.opacity(0.55))
                        .frame(width: i % 3 == 0 ? 4 : 2.5, height: i % 3 == 0 ? 4 : 2.5)
                        .offset(
                            x: drift ? CGFloat((i * 41) % 260 - 130) : CGFloat((i * 23) % 180 - 90),
                            y: drift ? CGFloat((i * 29) % 120 - 60) : CGFloat((i * 17) % 90 - 45)
                        )
                }

                Circle()
                    .fill(page.accent.opacity(0.25))
                    .frame(width: 84, height: 84)
                    .blur(radius: 14)

                Image(systemName: page.icon)
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: page.accent.opacity(0.8), radius: 12)
            }
            .frame(height: 175)
            .clipped()
            .animation(.easeInOut(duration: 3.8).repeatForever(autoreverses: true), value: drift)

            // Step dots
            HStack(spacing: 8) {
                ForEach(0..<pages.count, id: \.self) { idx in
                    Capsule()
                        .fill(idx == step ? page.accent : Color.white.opacity(0.22))
                        .frame(width: idx == step ? 24 : 8, height: 6)
                        .animation(.spring(response: 0.3), value: step)
                }
            }

            VStack(spacing: 8) {
                Text(page.title)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                Text(page.subtitle)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
            }

            if page.isSignIn {
                VStack(spacing: 8) {
                    if let user = auth.currentUser {
                        Text("Signed in as \(user.email)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Sign out") { auth.signOut() }
                            .buttonStyle(.borderless)
                    } else {
                        Button("Sign in with Google") {
                            authStatus = "Waiting for your browser…"
                            auth.signIn { user in
                                authStatus = user == nil
                                    ? (auth.isConfigured ? "Sign-in was cancelled." : "Google sign-in is not configured in this build.")
                                    : nil
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(!auth.isConfigured)
                        if let authStatus {
                            Text(authStatus)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    Text("Optional. Sign-in identity is never sent to analytics.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            HStack {
                if step > 0 {
                    Button("Back") {
                        withAnimation(.easeInOut(duration: 0.2)) { step -= 1 }
                    }
                    .buttonStyle(.bordered)
                } else {
                    Button("Skip") {
                        onComplete()
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                }

                Spacer()

                Button(page.action) {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        if step == pages.count - 1 {
                            onComplete()
                        } else {
                            step += 1
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(page.accent)
                .controlSize(.large)
            }
        }
        .padding(24)
        .frame(width: 460, height: 500)
        .onAppear { drift = true }
    }
}
