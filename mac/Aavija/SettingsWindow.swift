import AppKit
import SwiftUI

/// Manages the standalone macOS Settings & Recent Transfers window.
@MainActor
final class SettingsWindowCoordinator {
    static let shared = SettingsWindowCoordinator()

    enum Tab: String, CaseIterable, Identifiable {
        case customization = "Customization"
        case recentTransfers = "Recent Transfers"
        var id: String { rawValue }
    }

    private var window: NSWindow?

    func show(browser: Browser, outbox: PendingOutbox, initialTab: Tab = .customization) {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let view = MacSettingsAndHistoryView(
            browser: browser,
            outbox: outbox,
            initialTab: initialTab
        )
        let hosting = NSHostingController(rootView: view)
        let win = NSWindow(contentViewController: hosting)
        win.title = "Aavija Settings"
        win.setContentSize(NSSize(width: 540, height: 620))
        win.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        win.isReleasedWhenClosed = false
        win.center()

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
        self.window = win
    }
}

private struct MacSettingsAndHistoryView: View {
    @ObservedObject var browser: Browser
    @ObservedObject var outbox: PendingOutbox
    @ObservedObject private var settings = MacSettingsStore.shared
    @ObservedObject private var history = TransferHistoryStore.shared
    @State private var selectedTab: SettingsWindowCoordinator.Tab

    init(browser: Browser, outbox: PendingOutbox, initialTab: SettingsWindowCoordinator.Tab) {
        self.browser = browser
        self.outbox = outbox
        _selectedTab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "gearshape.2.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Aavija Settings")
                        .font(.headline)
                    Text("Customization, shortcuts, and recent file transfers")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Picker("", selection: $selectedTab) {
                    ForEach(SettingsWindowCoordinator.Tab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 240)
            }
            .padding(16)

            Divider()

            if selectedTab == .customization {
                customizationTab
            } else {
                recentTransfersTab
            }
        }
        .frame(minWidth: 500, minHeight: 540)
    }

    private var customizationTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                GroupBox("Appearance & Feedback") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Theme Mode")
                            Spacer()
                            Picker("", selection: $settings.themeMode) {
                                ForEach(MacSettingsStore.ThemeMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 220)
                        }
                        Toggle("Sound effects", isOn: $settings.soundEffectsEnabled)
                        Toggle("Transfer notifications", isOn: $settings.notificationsEnabled)
                        Toggle("Show Gesture Eye HUD", isOn: $settings.showGestureHud)
                        Toggle("Show Floating Desktop Widget", isOn: $settings.showFloatingWidget)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Gestures & Capture") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Gesture Sensitivity")
                            Spacer()
                            Picker("", selection: $settings.gestureSensitivity) {
                                ForEach(MacSettingsStore.GestureSensitivity.allCases) { s in
                                    Text(s.rawValue).tag(s)
                                }
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 220)
                        }
                        Toggle("Screen capture on GRAB", isOn: $settings.screenCaptureEnabled)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Network, Transfers & Storage") {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle("Auto-discover devices on Wi-Fi", isOn: $settings.autoDiscoveryEnabled)
                            .onChange(of: settings.autoDiscoveryEnabled) { _, on in
                                if on { browser.start() } else { browser.stop() }
                            }
                        Toggle("Auto-open received images", isOn: $settings.autoOpenReceivedImages)

                        HStack {
                            Text("Max File Size Limit")
                            Spacer()
                            Picker("", selection: $settings.maxFileSizeMb) {
                                Text("50 MB").tag(50)
                                Text("200 MB").tag(200)
                                Text("500 MB").tag(500)
                                Text("1 GB").tag(1024)
                                Text("Unlimited").tag(0)
                            }
                            .pickerStyle(.segmented)
                            .frame(width: 300)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Download Folder")
                                .fontWeight(.medium)
                            HStack {
                                Text(settings.downloadFolderPath)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer()
                                Button("Choose…") { settings.chooseDownloadFolder() }
                                Button("Reset") { settings.resetDownloadFolder() }
                            }
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Privacy & Analytics") {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Usage analytics", isOn: $settings.usageAnalyticsEnabled)
                        Text("Sends pseudonymous event data to Firebase (Google Analytics): app opens, foreground session length, transfer success/failure/cancel and coarse file-size/duration buckets, file category (photo, video, document, other), whether internet and local Wi-Fi are available, and your macOS/app version. It is collected to understand which features and platforms people use. It never includes file names, contents, paths, contacts, account details, SSIDs or precise location, and local Wi-Fi transfers work with it off.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Shortcuts & Guide") {
                    VStack(spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Toggle Floating Widget")
                                    .fontWeight(.medium)
                                Text("Global shortcut to show or hide the translucent desktop widget.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            ShortcutRecorderButton(
                                keyCode: $settings.widgetShortcutKeyCode,
                                modifiers: $settings.widgetShortcutModifiers
                            )
                        }
                        Divider()
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Setup Guide")
                                    .fontWeight(.medium)
                                Text("Open the interactive Aavija walkthrough window.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Open Setup Guide") {
                                SetupGuideWindowCoordinator.shared.show()
                            }
                        }
                    }
                    .padding(8)
                }
            }
            .padding(16)
        }
    }

    private var recentTransfersTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !outbox.items.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("QUEUED FOR OFFLINE DELIVERY (\(outbox.items.count))")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                    ForEach(outbox.items) { item in
                        HStack {
                            Image(systemName: "clock.arrow.circlepath")
                                .foregroundStyle(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.fileName)
                                    .font(.body.weight(.medium))
                                Text("To \(item.targetName) • \(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("Queued")
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.orange.opacity(0.18)))
                                .foregroundStyle(.orange)
                        }
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.07)))
                    }
                }
            }

            HStack {
                Text("Transfer History (\(history.records.count))")
                    .font(.headline)
                Spacer()
                if !history.records.isEmpty {
                    Button("Clear History") { history.clear() }
                }
            }

            if history.records.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("No recent file transfers yet.")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(history.records) { rec in
                    let st = history.status(for: rec)
                    HStack(spacing: 12) {
                        Text(rec.direction == .sent ? "↑" : "↓")
                            .font(.title3.bold())
                            .foregroundStyle(.tint)
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(rec.fileName)
                                .font(.body.weight(.medium))
                                .lineLimit(1)
                            Text("\(rec.direction.rawValue) • \(rec.peerName) • \(ByteCountFormatter.string(fromByteCount: rec.sizeBytes, countStyle: .file)) • \(Date(timeIntervalSince1970: rec.timestamp).formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        Text(st.rawValue)
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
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
                .listStyle(.inset)
            }
        }
        .padding(16)
    }
}

private struct ShortcutRecorderButton: View {
    @Binding var keyCode: Int
    @Binding var modifiers: UInt32
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            Button(isRecording ? "Press keys…" : GlobalHotkeyManager.displayString(keyCode: keyCode, carbonModifiers: modifiers)) {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            }
            .buttonStyle(.bordered)

            if keyCode >= 0 {
                Button {
                    stopRecording()
                    keyCode = -1
                    modifiers = 0
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear shortcut")
            }
        }
        .onDisappear { stopRecording() }
    }

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Escape cancels recording
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }
            let carbonMods = GlobalHotkeyManager.carbonModifiers(from: event.modifierFlags)
            if carbonMods != 0 {
                keyCode = Int(event.keyCode)
                modifiers = carbonMods
                stopRecording()
                return nil
            }
            return event
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}
