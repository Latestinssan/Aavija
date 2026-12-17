import AppKit
import SwiftUI

// What you see when you click the menu-bar icon.
struct ContentView: View {
    // ObservedObject = "use an object someone else owns; re-render me when
    // its @Published values change". The app owns the Browser + Connector.
    @ObservedObject var browser: Browser
    @ObservedObject var connector: Connector
    @ObservedObject var gesture: GestureController
    @ObservedObject var listener: MacListener
    @ObservedObject var outbox: PendingOutbox
    @ObservedObject private var settings = MacSettingsStore.shared
    @ObservedObject private var history = TransferHistoryStore.shared
    @State private var showSettings = false
    @State private var showHistory = false
    @AppStorage("aavija.mac.setupGuideComplete") private var setupGuideComplete = false
    @State private var guideStep = 0

    var body: some View {
        VStack(spacing: 10) {
            if !setupGuideComplete {
                MacSetupGuide(step: $guideStep, onFinish: { setupGuideComplete = true })
                if let peerName = listener.incomingPairRequestFrom, let pin = listener.incomingPairPin {
                VStack(spacing: 4) {
                    Text("\(peerName) wants to pair")
                        .font(.caption)
                        .fontWeight(.semibold)
                    Text(pin)
                        .font(.title2.monospacedDigit().bold())
                    Text("Enter this PIN on \(peerName)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Button("Dismiss") { listener.dismissIncomingPair() }
                        .font(.caption2)
                }
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.14)))
            }

            Divider()
            }
            Image("Logo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 180, height: 120) // wide (3:2) wordmark

            Text("Aavija")
                .font(.headline)

            Text("Gesture sharing over Wi-Fi")
                .font(.caption)
                .foregroundStyle(.secondary)

            if let peerName = listener.incomingPairRequestFrom, let pin = listener.incomingPairPin {
                VStack(spacing: 4) {
                    Text("\(peerName) wants to pair")
                        .font(.caption)
                        .fontWeight(.semibold)
                    Text(pin)
                        .font(.title2.monospacedDigit().bold())
                    Text("Enter this PIN on \(peerName)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Button("Dismiss") { listener.dismissIncomingPair() }
                        .font(.caption2)
                }
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.14)))
            }

            Divider()

            // Status line: are we searching at all?
            HStack(spacing: 6) {
                Circle()
                    .fill(browser.isSearching ? .green : .orange)
                    .frame(width: 8, height: 8)
                Text(browser.isSearching ? "Searching on this Wi-Fi…" : "Not searching")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            // List of phones we've found. Empty state explains what to do.
            if browser.devices.isEmpty {
                Text(browser.isSearching
                     ? "No devices found yet. Open Aavija on your phone."
                     : "Discovery is off.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            } else {
                VStack(spacing: 6) {
                    ForEach(browser.devices) { device in
                        // Normally the PIN appears on its own the moment you
                        // tap this Mac on your phone (the Mac polls the phone
                        // and is told to start). The button stays as a manual
                        // fallback for when that poll can't get through.
                        Button {
                            connector.pair(with: device.endpoint)
                        } label: {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(.green)
                                    .frame(width: 8, height: 8)
                                Text(device.name)
                                    .font(.callout)
                                Spacer()
                                Text(connector.isPaired ? "Paired" : "Pair")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text("Or open Aavija on your phone and tap this Mac — the PIN appears here by itself.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 4)
            }

            // The PIN to type into the phone — big and unmissable while pairing.
            if let pin = connector.pin {
                VStack(spacing: 2) {
                    Text("On your phone, enter:")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(pin)
                        .font(.system(size: 32, weight: .bold, design: .monospaced))
                        .kerning(4)
                }
                .padding(.vertical, 4)
            }

            // Result of the last pairing attempt (paired / rejected / locked).
            if let status = connector.pairingStatus {
                Text(status)
                    .font(.caption2)
                    .foregroundStyle(connector.isPaired ? .green : .secondary)
                    .multilineTextAlignment(.center)
            }

            // "Paired" is about TRUST (a record on disk, both sides); this line
            // is about the LINK right now. The two are easy to confuse and the
            // old UI did exactly that: it showed "Paired ✓" even with the
            // phone's Wi-Fi off. Now a heartbeat decides, and we name the phone.
            if connector.isPaired {
                let name = connector.pairedPhoneName ?? "your phone"
                let reachable = connector.isReachable
                HStack(spacing: 6) {
                    Circle()
                        .fill(reachable ? .green : .orange)
                        .frame(width: 8, height: 8)
                    Text(reachable
                         ? "Connected to \(name)"
                         : "Disconnected — \(name) isn't reachable")
                        .font(.caption2)
                        .foregroundStyle(reachable ? .green : .orange)
                        .multilineTextAlignment(.center)
                }
            }

            // Low-level connection status. While we're pairing (a PIN is on
            // screen) this line is just noise — the PIN and the status line
            // above already tell the story — so we hide it. "Connected ✓" would
            // be misleading anyway: it only means the wire is open, NOT that
            // pairing succeeded. Real failures still show, because a failure
            // clears the PIN (so we're no longer "actively pairing").
            if connector.pin == nil {
                switch connector.state {
                case .idle:
                    EmptyView()
                case .connecting:
                    Text("Connecting…")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                case .connected:
                    Text("Connected ✓")
                        .font(.caption2)
                        .foregroundStyle(.green)
                case .failed(let message):
                    Text("Failed: \(message)")
                        .font(.caption2)
                        .foregroundStyle(.red)
                }
            }

            if connector.isPaired {
                Button("Send file to phone…") {
                    // Not `.fileImporter`: that opens a sheet on the menu-bar
                    // window, which dies the moment it loses focus. The panel is
                    // presented app-modal instead, so it survives (and never
                    // blocks the thread). See Connector.chooseAndSendFile().
                    connector.chooseAndSendFile()
                }
                .font(.caption2)

                if let transfer = connector.transferStatus {
                    Text(transfer)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                // ---- Phase 6: gesture mode (OFF by default) ----------------
                if let peerName = listener.incomingPairRequestFrom, let pin = listener.incomingPairPin {
                VStack(spacing: 4) {
                    Text("\(peerName) wants to pair")
                        .font(.caption)
                        .fontWeight(.semibold)
                    Text(pin)
                        .font(.title2.monospacedDigit().bold())
                    Text("Enter this PIN on \(peerName)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Button("Dismiss") { listener.dismissIncomingPair() }
                        .font(.caption2)
                }
                .padding(10)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.14)))
            }

            Divider()

                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Gesture mode")
                            .font(.caption)
                        Text("Camera runs only while this is on")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { gesture.isEnabled },
                        set: { gesture.setEnabled($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                }

                if gesture.isRunning {
                    CameraPreviewView(session: gesture.session)
                        .frame(height: 140)
                        .clipShape(RoundedRectangle(cornerRadius: 8))

                    Text(gesture.poseHint)
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    if let last = gesture.lastEventText {
                        Text("Last gesture: \(last)")
                            .font(.caption2)
                            .foregroundStyle(.green)
                    }
                }

                // Phase 7: a file held for gesture sharing, and the rule that
                // releases it. With nothing held, a GRAB captures the screen.
                if gesture.isEnabled {
                    if connector.isCapturing {
                        HStack(spacing: 6) {
                            ProgressView()
                                .controlSize(.mini)
                            Text("Capturing your screen…")
                                .font(.caption2)
                                .foregroundStyle(.blue)
                        }
                    }

                    if let held = connector.stagedFileName {
                        Text("Holding: \(held)")
                            .font(.caption2)
                            .foregroundStyle(.blue)
                            .multilineTextAlignment(.center)
                        Text("GRAB here, then RELEASE on your phone within 10 s.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    } else {
                        if connector.screenshotMode == .activeApp {
                            Text("Target: Active App — GRAB captures the frontmost window, then RELEASE on your phone.")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        } else {
                            Text("Target: Entire Screen — GRAB captures your whole screen, then RELEASE on your phone.")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }

                    // Screenshot Target Selector (Entire Screen vs Active App)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("SCREENSHOT TARGET")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                            .tracking(0.5)

                        Picker("Screenshot Mode", selection: $connector.screenshotMode) {
                            ForEach(ScreenshotMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 2)

                    HStack(spacing: 8) {
                        Button {
                            connector.captureScreenNow(mode: .entireScreen)
                        } label: {
                            Label("Entire Screen", systemImage: "display")
                                .font(.caption2)
                        }

                        Button {
                            connector.captureScreenNow(mode: .activeApp)
                        } label: {
                            Label("Active App", systemImage: "macwindow")
                                .font(.caption2)
                        }
                    }

                    Button("Or hold a file for gesture…") {
                        connector.chooseFileToHold()
                    }
                    .font(.caption2)

                    if let captureError = connector.captureError {
                        Text(captureError)
                            .font(.caption2)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                        Button("Open Screen Recording settings…") {
                            Task {
                                _ = await ScreenRecordingPermission.shared.requestIfNeeded()
                            }
                            if let url = URL(string:
                                "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        .font(.caption2)
                    }
                }

                if let error = gesture.errorText {
                    Text(error)
                        .font(.caption2)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }

                Button("Unpair") {
                    connector.unpair()
                }
                .font(.caption2)
            }

            DisclosureGroup("Recent Transfers (\(history.records.count))", isExpanded: $showHistory) {
                if history.records.isEmpty {
                    Text("No recent file transfers yet.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(history.records.prefix(6)) { rec in
                            let st = history.status(for: rec)
                            HStack(spacing: 8) {
                                Text(rec.direction == .sent ? "↑" : "↓")
                                    .font(.caption.bold())
                                    .foregroundStyle(.tint)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(rec.fileName)
                                        .font(.caption2.weight(.medium))
                                        .lineLimit(1)
                                    Text("\(rec.direction.rawValue) • \(rec.peerName)")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(st.rawValue)
                                    .font(.system(size: 9, weight: .semibold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(
                                            st == .available ? Color.green.opacity(0.18) : Color.orange.opacity(0.18)
                                        )
                                    )
                                    .foregroundStyle(st == .available ? .green : .orange)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if st == .available, let p = rec.filePath {
                                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: p)])
                                }
                            }
                        }
                        HStack {
                            Spacer()
                            Button("Clear History") { history.clear() }
                                .font(.caption2)
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .font(.caption)

            DisclosureGroup("Customization Settings", isExpanded: $showSettings) {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("THEME")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                        Picker("Theme", selection: $settings.themeMode) {
                            ForEach(MacSettingsStore.ThemeMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("GESTURE SENSITIVITY")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                        Picker("Sensitivity", selection: $settings.gestureSensitivity) {
                            ForEach(MacSettingsStore.GestureSensitivity.allCases) { s in
                                Text(s.rawValue).tag(s)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    Toggle("Sound effects", isOn: $settings.soundEffectsEnabled)
                        .font(.caption)
                    Toggle("Transfer notifications", isOn: $settings.notificationsEnabled)
                        .font(.caption)
                    Toggle("Auto-discover on Wi-Fi", isOn: $settings.autoDiscoveryEnabled)
                        .font(.caption)
                        .onChange(of: settings.autoDiscoveryEnabled) { _, on in
                            if on { browser.start() } else { browser.stop() }
                        }
                    Toggle("Auto-open received images", isOn: $settings.autoOpenReceivedImages)
                        .font(.caption)
                    Toggle("Screen capture on GRAB", isOn: $settings.screenCaptureEnabled)
                        .font(.caption)
                    Toggle("Show Gesture Eye HUD", isOn: $settings.showGestureHud)
                        .font(.caption)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("MAX FILE SIZE LIMIT")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                        Picker("Max File Size", selection: $settings.maxFileSizeMb) {
                            Text("50 MB").tag(50)
                            Text("200 MB").tag(200)
                            Text("500 MB").tag(500)
                            Text("1 GB").tag(1024)
                            Text("Unlimited").tag(0)
                        }
                        .pickerStyle(.segmented)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("DOWNLOAD FOLDER")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.secondary)
                        Text(settings.downloadFolderPath)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        HStack(spacing: 8) {
                            Button("Choose…") { settings.chooseDownloadFolder() }
                                .font(.caption2)
                            Button("Reset") { settings.resetDownloadFolder() }
                                .font(.caption2)
                        }
                    }
                }
                .padding(.top, 6)
            }
            .font(.caption)

            Button("Toggle Floating Widget") {
                TranslucentWidgetCoordinator.shared.toggle(
                    browser: browser,
                    connector: connector,
                    outbox: outbox
                )
            }
            .font(.caption)

            Button("Quit Aavija") {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(20)
        .frame(width: 240)
        .overlay {
            // Phase 8: only while bytes are moving, in either direction.
            if connector.isTransferring {
                TransferOrbView(label: connector.transferStatus ?? "Sharing…")
                    .transition(.scale(scale: 0.70).combined(with: .opacity))
            }
        }
        .animation(
            .spring(response: 0.35, dampingFraction: 0.68),
            value: connector.isTransferring
        )
    }
}

private struct MacSetupGuide: View {
    @Binding var step: Int
    let onFinish: () -> Void
    @State private var drift = false
    private let pages: [(String, String, String)] = [
        ("Come here.", "Aavija brings files to you over your local Wi-Fi.", "Let’s begin"),
        ("Find your phone.", "Keep both devices on the same Wi-Fi. Open Aavija on your phone and tap this Mac.", "Next"),
        ("Confirm the PIN.", "A secure one-time PIN appears here. Enter it on your phone to pair.", "Next"),
        ("Share with a gesture.", "Enable Gesture mode when you want it. A fist grabs; an open palm releases within ten seconds.", "Finish setup"),
    ]
    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                RadialGradient(colors: [Color(red: 0.12, green: 0.56, blue: 0.66).opacity(0.48), Color(red: 0.02, green: 0.06, blue: 0.11)], center: .center, startRadius: 4, endRadius: 135)
                    .scaleEffect(x: 1.4, y: 0.68)
                ForEach(0..<22, id: \.self) { i in
                    Circle().fill(Color.cyan.opacity(0.55))
                        .frame(width: i % 4 == 0 ? 3 : 2, height: i % 4 == 0 ? 3 : 2)
                        .offset(x: drift ? CGFloat((i * 31) % 126 - 63) : CGFloat((i * 19) % 92 - 46), y: drift ? CGFloat((i * 17) % 54 - 27) : CGFloat((i * 13) % 42 - 21))
                }
                Circle().fill(.white.opacity(0.82)).frame(width: 25, height: 25).shadow(color: .cyan, radius: 20)
            }
            .frame(height: 90).clipped()
            .animation(.easeInOut(duration: 4).repeatForever(autoreverses: true), value: drift)
            Text("\(step + 1) / \(pages.count)").font(.caption2).foregroundStyle(.cyan)
            Text(pages[step].0).font(.system(size: 19, weight: .bold, design: .rounded))
            Text(pages[step].1).font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                if step > 0 { Button("Back") { withAnimation(.easeInOut) { step -= 1 } }.buttonStyle(.borderless) }
                Spacer()
                Button(pages[step].2) {
                    withAnimation(.easeInOut) {
                        if step == pages.count - 1 { onFinish() } else { step += 1 }
                    }
                }.buttonStyle(.borderedProminent).tint(Color(red: 0.18, green: 0.72, blue: 0.82))
                Button("Skip") { onFinish() }.buttonStyle(.borderless)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(red: 0.02, green: 0.08, blue: 0.13).opacity(0.78)))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.cyan.opacity(0.24)))
        .onAppear { drift = true }
    }
}

#Preview {
    ContentView(browser: Browser(), connector: Connector(), gesture: GestureController(), listener: MacListener(), outbox: PendingOutbox())
}
