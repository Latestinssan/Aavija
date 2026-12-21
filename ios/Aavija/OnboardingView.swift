import SwiftUI

/// Native, interactive first-launch guide for iOS.
///
/// Mirrors Android's scene order: welcome → camera → GRAB practice → RELEASE
/// practice → optional sign-in → pairing → ready. The practice scenes use the
/// real camera and the same `HandGestureMachine` as the rest of the app; no
/// frame is stored or sent.
struct OnboardingView: View {
    @ObservedObject var browser: IOSBrowser
    @ObservedObject var connector: IOSConnector
    let onComplete: () -> Void

    @StateObject private var camera = IOSHandCamera()
    @State private var step = 0
    @State private var grabbed = false
    @State private var opened = false
    @State private var drift = false
    @State private var pairTarget: IOSBrowser.Device?
    @State private var pin = ""

    private let sceneCount = 7

    private var title: String {
        switch step {
        case 0: return "Come here."
        case 1: return "Your camera sees the gesture."
        case 2: return grabbed ? "જતું છે" : "Close your hand to grab."
        case 3: return opened ? "આવતું છે" : "Open it to catch."
        case 4: return "Your Aavija account."
        case 5: return "Find your device."
        default: return "You're ready."
        }
    }

    private var subtitle: String {
        switch step {
        case 0: return "Aavija (આવી જા) means \"come here\". Files travel to you over your local Wi-Fi."
        case 1: return "It runs only while you practise. No frames are recorded or sent."
        case 2: return grabbed ? "Got it. You're holding something." : "Try it now: close your fist in front of the camera."
        case 3: return opened ? "It's arriving. That's the whole trick." : "Close your fist, then open your palm within ten seconds."
        case 4: return "Optional. Sign in with email and password to sync your profile. Pairing and local transfers never need an account."
        case 5: return "Open Aavija on your Mac, PC or Android phone on the same Wi-Fi. Your iPhone appears there as a device."
        default: return "No cloud. No cables. Just your hand."
        }
    }

    private var primaryLabel: String {
        switch step {
        case 0: return "Begin"
        case 1: return camera.isRunning ? "Continue" : "Allow camera"
        case 2: return grabbed ? "Continue" : "Close your hand"
        case 3: return opened ? "Continue" : "Open your palm"
        case 4: return "Continue"
        case 5: return "Continue"
        default: return "Start sharing"
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.02, green: 0.06, blue: 0.11), Color(red: 0.05, green: 0.20, blue: 0.26)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            // Soft drifting light behind the hand.
            Circle()
                .fill(Color.cyan.opacity(0.18))
                .frame(width: 320, height: 320)
                .blur(radius: 70)
                .offset(x: drift ? 40 : -30, y: drift ? -160 : -110)
                .animation(.easeInOut(duration: 4).repeatForever(autoreverses: true), value: drift)

            VStack(spacing: 22) {
                progressDots
                Spacer(minLength: 0)

                if step == 2 || step == 3 {
                    practiceCamera
                } else {
                    heroOrb
                }

                VStack(spacing: 10) {
                    Text(title)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    Text(subtitle)
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.66))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 8)

                if step == 4 {
                    AccountCard()
                }
                if step == 5 {
                    pairingCard
                }

                Spacer(minLength: 0)

                Button {
                    advance()
                } label: {
                    Text(primaryLabel)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(Color.white.opacity(0.92), in: Capsule())
                        .foregroundStyle(Color(red: 0.02, green: 0.06, blue: 0.11))
                }

                Button("Skip") { onComplete() }
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.bottom, 8)
            }
            .padding(24)
        }
        .onAppear { drift = true }
        .onChange(of: step) { _, newValue in
            if newValue == 2 || newValue == 3 {
                camera.start()
            } else {
                camera.stop()
            }
        }
        .onDisappear { camera.stop() }
        .onChange(of: camera.lastEventText) { _, text in
            if text == "GRAB ✊", step == 2 { grabbed = true }
            if text == "RELEASE 🖐", step == 3, grabbed { opened = true }
        }
    }

    private var progressDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<sceneCount, id: \.self) { index in
                Capsule()
                    .fill(index == step ? Color.cyan : Color.white.opacity(0.22))
                    .frame(width: index == step ? 24 : 7, height: 6)
                    .animation(.spring(response: 0.3), value: step)
            }
        }
        .padding(.top, 6)
    }

    private var heroOrb: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color.cyan.opacity(0.35), Color.teal.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 190, height: 190)
                .overlay(Circle().stroke(Color.white.opacity(0.16), lineWidth: 1))

            Image(systemName: step == 1 ? "camera.viewfinder" : (step == 5 ? "wifi" : "hand.raised.fingers.spread.fill"))
                .font(.system(size: 64, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(color: .cyan.opacity(0.7), radius: 16)
        }
        .frame(height: 220)
    }

    private var practiceCamera: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26)
                .fill(Color.black.opacity(0.45))
            if camera.isRunning {
                CameraPreview(session: camera.session)
                    .clipShape(RoundedRectangle(cornerRadius: 26))
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(.white.opacity(0.6))
                    Text(camera.errorText ?? "Starting the camera…")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
            }
            VStack {
                Spacer()
                HStack(spacing: 8) {
                    Image(systemName: "hand.point.up.left.fill")
                    Text(camera.poseHint)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.black.opacity(0.55), in: Capsule())
                .padding(.bottom, 14)
            }
        }
        .frame(height: 300)
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(Color.white.opacity(0.14), lineWidth: 1))
    }

    private var pairingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if connector.isPaired {
                Label("Paired with \(connector.pairedDeviceName ?? "device")", systemImage: "checkmark.shield.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.cyan)
            } else if browser.devices.isEmpty {
                Text("Searching this Wi-Fi for your Mac, PC or Android phone…")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))
            } else {
                ForEach(browser.devices.prefix(4)) { device in
                    HStack(spacing: 10) {
                        Image(systemName: device.isDesktop ? "desktopcomputer" : "iphone")
                            .foregroundStyle(.cyan)
                        Text(device.name)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white)
                        Spacer()
                        Button(pairTarget?.id == device.id ? "Selected" : "Pair") {
                            pairTarget = device
                        }
                        .font(.caption.weight(.bold))
                        .buttonStyle(.bordered)
                        .tint(.cyan)
                    }
                }
                if let target = pairTarget {
                    HStack(spacing: 8) {
                        TextField("6-digit PIN", text: $pin)
                            .keyboardType(.numberPad)
                            .textFieldStyle(.roundedBorder)
                        Button("Connect") {
                            connector.pair(with: target, pin: pin)
                            pin = ""
                        }
                        .font(.caption.weight(.bold))
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)
                    }
                    Text("Type the PIN shown on \(target.name).")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
    }

    private func advance() {
        switch step {
        case 1 where !camera.isRunning:
            camera.start()
        case 2 where !grabbed && camera.isRunning:
            break
        case 3 where !opened && camera.isRunning:
            break
        default:
            camera.stop()
            if step >= sceneCount - 1 {
                onComplete()
            } else {
                withAnimation(.easeInOut(duration: 0.25)) { step += 1 }
            }
        }
    }
}
