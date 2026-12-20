import AppKit
import SwiftUI

/// Floating device-picker popup shown when the user shares file(s) to Aavija
/// from Finder, Photos, or any macOS app via the Share menu or "Open With".
@MainActor
final class SharePopupCoordinator {
    static let shared = SharePopupCoordinator()

    private var window: NSPanel?

    func show(
        files: [PendingOutbox.PreparedFile],
        browser: Browser,
        connector: Connector,
        outbox: PendingOutbox
    ) {
        guard !files.isEmpty else { return }
        close()

        let contentView = ShareDevicePickerView(
            files: files,
            browser: browser,
            connector: connector,
            onSelect: { [weak self] targetId, targetName, isOnline in
                outbox.enqueue(files, targetId: targetId, targetName: targetName)
                if isOnline {
                    connector.processPendingOutbox(outbox: outbox, devices: browser.devices)
                } else {
                    AavijaSound.shared.eyesClose()
                    for file in files {
                        AavijaNotifications.shared.notifyFileQueued(filename: file.fileName, toDevice: targetName)
                    }
                }
                self?.close()
            },
            onCancel: { [weak self] in
                outbox.discardStaged(files)
                self?.close()
            }
        )

        let hosting = NSHostingController(rootView: contentView)
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 420),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .moveToActiveSpace]
        panel.isMovableByWindowBackground = true
        panel.contentViewController = hosting

        if let screen = NSScreen.main?.visibleFrame {
            let size = panel.frame.size
            let x = screen.midX - size.width / 2
            let y = screen.midY - size.height / 2
            let clamped = NSRect(
                x: min(max(x, screen.minX), screen.maxX - size.width),
                y: min(max(y, screen.minY), screen.maxY - size.height),
                width: size.width,
                height: size.height
            )
            panel.setFrame(clamped, display: false)
        } else {
            panel.center()
        }

        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        self.window = panel
    }

    func close() {
        window?.close()
        window = nil
    }
}

private struct ShareDevicePickerView: View {
    let files: [PendingOutbox.PreparedFile]
    @ObservedObject var browser: Browser
    @ObservedObject var connector: Connector
    let onSelect: (_ targetId: String, _ targetName: String, _ isOnline: Bool) -> Void
    let onCancel: () -> Void

    private struct TargetRow: Identifiable {
        let id: String
        let name: String
        let online: Bool
        let paired: Bool
    }

    private var targets: [TargetRow] {
        var rows: [TargetRow] = []
        var seenNames: Set<String> = []
        let pairedName = connector.pairedPhoneName ?? connector.store.pairedPhoneName

        for dev in browser.devices {
            let isPaired = pairedName?.caseInsensitiveCompare(dev.name) == .orderedSame
            guard isPaired else { continue } // macOS outbox send currently requires an already-paired phone
            rows.append(TargetRow(id: dev.id, name: dev.name, online: true, paired: true))
            seenNames.insert(dev.name.lowercased())
        }

        if let pairedName, !pairedName.isEmpty, !seenNames.contains(pairedName.lowercased()) {
            rows.append(TargetRow(id: pairedName, name: pairedName, online: false, paired: true))
        } else if connector.isPaired, rows.isEmpty {
            rows.append(TargetRow(id: "PairedPhone", name: "Paired Phone", online: false, paired: true))
        }

        return rows.sorted {
            if $0.online != $1.online { return $0.online && !$1.online }
            return $0.paired && !$1.paired
        }
    }

    private var fileSummary: String {
        let total = files.reduce(Int64(0)) { $0 + $1.size }
        let formatted = ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
        if files.count == 1, let first = files.first {
            return "\(first.fileName) (\(formatted))"
        }
        return "\(files.count) files (\(formatted))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Send with Aavija")
                        .font(.headline)
                    Text(fileSummary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
            }

            Text("Select a device")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)

            if targets.isEmpty {
                VStack(spacing: 10) {
                    Text("Pair a device first")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text("Aavija can send shared files only to a paired phone. Open Aavija on both devices and complete pairing once, then share again.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    if !browser.devices.isEmpty {
                        Text("A device was found nearby, but it isn't paired with this Mac yet.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 150)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(targets) { target in
                            Button {
                                onSelect(target.id, target.name, target.online)
                            } label: {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(target.online ? Color.green : Color.orange)
                                        .frame(width: 9, height: 9)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(target.name)
                                            .font(.body)
                                            .fontWeight(.medium)
                                            .foregroundStyle(.primary)
                                        Text(target.online
                                             ? "Online • Click to send"
                                             : "Offline • Sends automatically when online")
                                            .font(.caption)
                                            .foregroundStyle(target.online ? .green : .orange)
                                    }

                                    Spacer()

                                    Image(systemName: "iphone")
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(Color(nsColor: .controlBackgroundColor))
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 230)
            }

            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 380)
    }
}
