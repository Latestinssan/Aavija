import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Stunning translucent macOS floating desktop widget using native frosted
/// glass (`NSVisualEffectView`), drag-and-drop file sharing, live device
/// status, and recent transfer history with Available / Deleted / Moved state.
@MainActor
final class TranslucentWidgetCoordinator {
    static let shared = TranslucentWidgetCoordinator()

    private var panel: NSPanel?

    var isVisible: Bool { panel?.isVisible == true }

    func toggle(browser: Browser, connector: Connector, outbox: PendingOutbox) {
        if isVisible {
            hide()
        } else {
            show(browser: browser, connector: connector, outbox: outbox)
        }
    }

    func show(browser: Browser, connector: Connector, outbox: PendingOutbox) {
        if let panel {
            panel.makeKeyAndOrderFront(nil)
            return
        }

        let widgetView = TranslucentDesktopWidgetView(
            browser: browser,
            connector: connector,
            outbox: outbox,
            onClose: { [weak self] in self?.hide() }
        )

        let hosting = NSHostingController(rootView: widgetView)
        let visualEffect = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 310, height: 270))
        visualEffect.material = .hudWindow
        visualEffect.blendingMode = .behindWindow
        visualEffect.state = .active
        visualEffect.wantsLayer = true
        visualEffect.layer?.cornerRadius = 20
        visualEffect.layer?.masksToBounds = true

        hosting.view.frame = visualEffect.bounds
        hosting.view.autoresizingMask = [.width, .height]
        visualEffect.addSubview(hosting.view)

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 310, height: 270),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = visualEffect

        if let screen = NSScreen.main {
            let vf = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: vf.maxX - 334, y: vf.maxY - 294))
        }

        panel.orderFront(nil)
        self.panel = panel
    }

    func hide() {
        panel?.close()
        panel = nil
    }
}

private struct TranslucentDesktopWidgetView: View {
    @ObservedObject var browser: Browser
    @ObservedObject var connector: Connector
    @ObservedObject var outbox: PendingOutbox
    @ObservedObject private var history = TransferHistoryStore.shared
    let onClose: () -> Void

    @State private var isDropTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(browser.devices.isEmpty ? Color.orange : Color.green)
                        .frame(width: 8, height: 8)
                    Text("આવી જા • Aavija")
                        .font(.system(size: 13, weight: .bold))
                }
                Spacer()
                Button {
                    connector.chooseAndSendFile()
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .help("Send file")

                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            // Dropzone
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    isDropTargeted ? Color.accentColor : Color.white.opacity(0.22),
                    style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])
                )
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isDropTargeted ? Color.accentColor.opacity(0.16) : Color.white.opacity(0.05))
                )
                .frame(height: 52)
                .overlay {
                    VStack(spacing: 2) {
                        Text(browser.devices.isEmpty
                             ? "Drop file to queue or send"
                             : "Drop file to send to \(browser.devices.first?.name ?? "device")")
                            .font(.system(size: 11, weight: .medium))
                        if !outbox.items.isEmpty {
                            Text("\(outbox.items.count) queued for offline delivery")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                    handleDrop(providers)
                }

            Text("RECENT TRANSFERS")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.secondary)
                .tracking(0.5)

            if history.records.isEmpty {
                Text("No recent transfers yet.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            } else {
                VStack(spacing: 6) {
                    ForEach(history.records.prefix(3)) { rec in
                        let st = history.status(for: rec)
                        HStack(spacing: 8) {
                            Text(rec.direction == .sent ? "↑" : "↓")
                                .font(.caption.bold())
                                .foregroundStyle(.tint)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(rec.fileName)
                                    .font(.caption2.weight(.medium))
                                    .lineLimit(1)
                                Text(rec.peerName)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(st.rawValue)
                                .font(.system(size: 9, weight: .semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule().fill(
                                        st == .available ? Color.green.opacity(0.2) : Color.orange.opacity(0.2)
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
                }
            }
        }
        .padding(14)
        .frame(width: 310, height: 270)
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []

        for p in providers where p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            group.enter()
            p.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                if let url = item as? URL {
                    lock.lock(); urls.append(url); lock.unlock()
                } else if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    lock.lock(); urls.append(url); lock.unlock()
                }
            }
        }

        group.notify(queue: .main) {
            let staged = PendingOutbox.stageURLs(urls, maxBytes: MacSettingsStore.shared.maxFileBytes)
            if !staged.isEmpty {
                SharePopupCoordinator.shared.show(
                    files: staged,
                    browser: browser,
                    connector: connector,
                    outbox: outbox
                )
            }
        }
        return true
    }
}
