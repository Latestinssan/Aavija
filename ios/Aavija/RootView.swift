import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @ObservedObject var settings: IOSSettingsStore
    @ObservedObject var browser: IOSBrowser
    @ObservedObject var connector: IOSConnector
    @ObservedObject var camera: IOSHandCamera
    @ObservedObject var listener: MacListener

    @State private var showSettings = false
    @State private var gestureMode = false
    @State private var pairTarget: IOSBrowser.Device?
    @State private var pin = ""
    @State private var showPinPrompt = false
    @State private var showFilePicker = false
    @State private var stagedFile: URL?
    @State private var shareQueue: [URL] = []
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if settings.hasCompletedOnboarding {
                dashboard
            } else {
                OnboardingView(browser: browser, connector: connector) {
                    settings.hasCompletedOnboarding = true
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showSettings) { SettingsView(settings: settings) }
        .fileImporter(isPresented: $showFilePicker, allowedContentTypes: [.item]) { result in
            if case .success(let url) = result {
                stagedFile = url
                connector.setStatus("Staged \(url.lastPathComponent). Make a RELEASE gesture to send.")
            }
        }
        .alert("Pair with \(pairTarget?.name ?? "device")", isPresented: $showPinPrompt) {
            TextField("6-digit PIN", text: $pin).keyboardType(.numberPad)
            Button("Pair") {
                if let device = pairTarget { connector.pair(with: device, pin: pin) }
                pin = ""
            }
            Button("Cancel", role: .cancel) { pin = "" }
        } message: {
            Text("Type the PIN shown on the other device.")
        }
    }

    private var dashboard: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.02, green: 0.06, blue: 0.11), Color(red: 0.04, green: 0.14, blue: 0.19)],
                startPoint: .top, endPoint: .bottom
            ).ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    gestureCard
                    receiveCard
                    devicesCard
                    pairedCard
                    if let status = connector.status {
                        Text(status)
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.6))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(20)
            }
        }
        .onChange(of: gestureMode) { _, on in
            if on { camera.start() } else { camera.stop() }
        }
        .onChange(of: camera.lastEventText) { _, event in
            // GRAB picks the staged file up; RELEASE sends it.
            guard event == "RELEASE 🖐", let file = stagedFile,
                  let device = browser.devices.first(where: { $0.id == connector.pairedDeviceId })
            else { return }
            connector.send(fileURL: file, to: device)
            stagedFile = shareQueue.first
            if !shareQueue.isEmpty { shareQueue.removeFirst() }
        }
        .onAppear { importSharedFiles() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { importSharedFiles() }
        }
        .onDisappear { camera.stop() }
    }

    /// Files handed over by the Share Extension become staged send items.
    private func importSharedFiles() {
        let urls = SharedInbox.drain()
        guard !urls.isEmpty else { return }
        if stagedFile == nil {
            stagedFile = urls.first
            shareQueue.append(contentsOf: urls.dropFirst())
        } else {
            shareQueue.append(contentsOf: urls)
        }
        connector.setStatus(
            "\(urls.count) shared file\(urls.count == 1 ? "" : "s") ready. GRAB ✊ then RELEASE 🖐 to send."
        )
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("આવી જા")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Text("Aavija for iPhone")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(10)
                    .background(.white.opacity(0.08), in: Circle())
            }
        }
    }

    private var gestureCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Gesture mode", systemImage: "hand.raised.fingers.spread.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Toggle("", isOn: $gestureMode).labelsHidden().tint(.cyan)
            }
            if gestureMode {
                ZStack {
                    RoundedRectangle(cornerRadius: 20).fill(.black.opacity(0.4))
                    if camera.isRunning {
                        CameraPreview(session: camera.session)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                    } else {
                        Text(camera.errorText ?? "Starting the camera…")
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.6))
                            .multilineTextAlignment(.center)
                            .padding()
                    }
                    VStack {
                        Spacer()
                        HStack(spacing: 8) {
                            Text(camera.poseHint)
                            if let event = camera.lastEventText {
                                Text(event).fontWeight(.bold)
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.black.opacity(0.55), in: Capsule())
                        .padding(.bottom, 12)
                    }
                }
                .frame(height: 250)

                HStack(spacing: 10) {
                    Button {
                        showFilePicker = true
                    } label: {
                        Label(stagedFile?.lastPathComponent ?? "Hold a file", systemImage: "doc.fill")
                            .font(.footnote.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(.cyan)
                    Spacer()
                    Text("GRAB ✊ then RELEASE 🖐 to send")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.45))
                }
            } else {
                Text("Turn it on to practise GRAB ✊ and RELEASE 🖐. Frames are discarded immediately; nothing is recorded.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private var receiveCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Receive", systemImage: "arrow.down.circle.fill")
                .font(.headline)
                .foregroundStyle(.white)
            Text(listener.lastStatus ?? (listener.port > 0 ? "Ready on port \(listener.port)." : "Starting…"))
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.6))
            if let name = listener.incomingPairRequestFrom, let pin = listener.incomingPairPin {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(name) wants to pair").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    Text(pin).font(.system(size: 30, weight: .bold, design: .monospaced)).foregroundStyle(.cyan)
                    Text("Type this PIN on the other device.")
                        .font(.caption).foregroundStyle(.white.opacity(0.5))
                }
                .padding(.top, 4)
            }
            Text("Received files are saved in Files → On My iPhone → Aavija.")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(cardBackground)
    }

    private var devicesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Nearby devices", systemImage: "wifi")
                .font(.headline)
                .foregroundStyle(.white)
            if browser.devices.isEmpty {
                Text(browser.isSearching ? "Searching this Wi-Fi…" : "No devices found yet.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))
            } else {
                ForEach(browser.devices) { device in
                    HStack(spacing: 12) {
                        Image(systemName: device.isDesktop ? "desktopcomputer" : "iphone")
                            .foregroundStyle(.cyan)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(device.name).foregroundStyle(.white)
                            Text(device.platformLabel)
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        Spacer()
                        if connector.pairedDeviceId == device.id {
                            Text("Paired ✓").font(.caption).foregroundStyle(.cyan)
                        } else {
                            Button("Pair") {
                                pairTarget = device
                                showPinPrompt = true
                            }
                            .buttonStyle(.bordered)
                            .tint(.cyan)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(cardBackground)
    }

    private var pairedCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Paired", systemImage: "checkmark.shield.fill")
                .font(.headline)
                .foregroundStyle(.white)
            if connector.isPaired, let name = connector.pairedDeviceName {
                HStack {
                    Text(name).foregroundStyle(.white.opacity(0.8))
                    Spacer()
                    Button("Unpair", role: .destructive) { connector.unpair() }
                        .buttonStyle(.bordered)
                }
            } else {
                Text("No device paired yet. Tap Pair next to a device above.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))
            }
            Text("Transfers use TLS on your local Wi-Fi. Nothing is uploaded to a cloud.")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(cardBackground)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 22)
            .fill(.white.opacity(0.06))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.08), lineWidth: 1))
    }
}

struct SettingsView: View {
    @ObservedObject var settings: IOSSettingsStore
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.3.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    AccountCard()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                Section("Privacy") {
                    Toggle("Usage Analytics", isOn: $settings.analyticsEnabled)
                    Text("Shares pseudonymous app opens, foreground session length, transfer outcomes and offline status. No file names, contents, contacts or account data. Local Wi-Fi transfers work either way.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Link("Privacy Policy", destination: URL(string: "https://aavija.ponsrischool.in/privacy")!)
                    Link("Account & Data Deletion", destination: URL(string: "https://aavija.ponsrischool.in/account-deletion")!)
                }
                Section("About") {
                    LabeledContent("Version", value: version)
                    Text("Aavija (આવી જા) shares files over local Wi-Fi without cloud servers.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
