import AppKit
import SwiftUI

// The menu bar: a two-bar meter (session over week, filled by what's left) with a percentage beside it,
// and a panel of usage cards, one per account. The meter icon follows the one in agent-profiles
// by Aji Purnomo (MIT License, https://github.com/ajipurn/agent-profiles). See THIRD_PARTY_NOTICES.md.

/// What the menu bar shows: the remaining share of one account's session and week.
struct MenuBarReading: Equatable {
    var session: Double?
    var week: Double?
    /// The percentage next to the icon, as chosen in Settings.
    var value: Double?
}

/// 18 × 18 pt template image: session meter on top, week below, each filled by the share left.
@MainActor
enum UsageMeterIcon {
    private static var cache: [String: NSImage] = [:]

    static func image(session: Double?, week: Double?) -> NSImage {
        func bucket(_ v: Double?) -> String { v.map { String(Int($0.rounded())) } ?? "nil" }
        let key = "\(bucket(session))-\(bucket(week))"
        if let hit = cache[key] { return hit }
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let ink = NSColor.black
            func meter(_ rect: NSRect, _ remaining: Double?) {
                let radius = rect.height / 2
                let track = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
                ink.withAlphaComponent(0.28).setFill()
                track.fill()
                let outline = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5),
                                           xRadius: radius - 0.5, yRadius: radius - 0.5)
                outline.lineWidth = 1
                ink.withAlphaComponent(0.44).setStroke()
                outline.stroke()
                guard let remaining, remaining > 0 else { return }
                NSGraphicsContext.saveGraphicsState()
                track.addClip()
                ink.setFill()
                let width = (rect.width * min(remaining, 100) / 100).rounded()
                NSBezierPath(rect: NSRect(x: rect.minX, y: rect.minY, width: max(1, width), height: rect.height)).fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            meter(NSRect(x: 1.5, y: 9.5, width: 15, height: 6), session)
            meter(NSRect(x: 1.5, y: 2.5, width: 15, height: 4), week)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Usage left"
        cache[key] = image
        return image
    }
}

/// The panel that opens from the menu bar icon.
struct MenuBarPanel: View {
    @EnvironmentObject var store: ProfileStore
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var scheme
    @ObservedObject private var usage = UsageStore.shared
    @ObservedObject private var backups = BackupManager.shared
    @AppStorage(Prefs.showMenuBarPercentKey) private var showPercent = true

    var body: some View {
        let t = HarborTheme(scheme)
        VStack(alignment: .leading, spacing: 0) {
            header(t)
            Rectangle().fill(t.divider).frame(height: 1)
            VStack(spacing: 8) {
                UsageCard(theme: t, name: "Regular Claude app", color: t.secondary,
                          running: store.defaultClaudeRunning,
                          usage: usage.official[UsageStore.mainKey],
                          warning: usage.sameAccount[UsageStore.mainKey]) {
                    Launcher.openDefaultClaude()
                    closePanel()
                }
                ForEach(store.profiles) { p in
                    UsageCard(theme: t, name: p.appDisplayName, color: p.color.color,
                              running: store.running[p.id] != nil,
                              usage: usage.official[p.id.uuidString],
                              warning: usage.sameAccount[p.id.uuidString]) {
                        Launcher.open(p)
                        closePanel()
                    }
                }
                ForEach(store.profiles.filter { store.staleRunning.contains($0.id) }) { p in
                    Button {
                        Task { await StandaloneManager.shared.restartToUpdate(profileID: p.id) }
                    } label: {
                        Label("Update available: restart \(p.appDisplayName)", systemImage: "arrow.triangle.2.circlepath")
                            .font(.system(size: 12, weight: .medium))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(HarborButtonStyle(kind: .accent, theme: t))
                }
            }
            .padding(12)
            Rectangle().fill(t.divider).frame(height: 1)
            footer(t)
        }
        .frame(width: 360)
        .background(t.window)
    }

    private func header(_ t: HarborTheme) -> some View {
        HStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().frame(width: 22, height: 22)
                .accessibilityHidden(true)
            Text("Harbor").font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(t.text)
            Spacer()
            if let newest = usage.official.values.map(\.asOf).max() {
                Text("Updated \(UsageStore.ago(newest))").font(.system(size: 11)).foregroundStyle(t.secondary)
            }
            iconButton(t, "arrow.clockwise", "Refresh usage") { usage.refresh() }
            iconButton(t, "gearshape", "Settings") {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                closePanel()
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    private func footer(_ t: HarborTheme) -> some View {
        HStack(spacing: 6) {
            if !store.profiles.isEmpty {
                footerButton(t, "Open all", "rectangle.stack") { Launcher.openAll(); closePanel() }
            }
            footerButton(t, "Manage", "sailboat") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
                closePanel()
            }
            footerButton(t, backups.running ? "Backing up…" : "Back up", "externaldrive") {
                Task { await backups.backup(reason: "Manual backup") }
            }
            .disabled(backups.running)
            Spacer()
            Menu {
                Toggle("Show Percentage in Menu Bar", isOn: $showPercent)
                Divider()
                Button("Get Started Guide…") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        NotificationCenter.default.post(name: .showGuide, object: nil)
                    }
                }
                Button("Check for Claude Updates…") {
                    NSApp.activate(ignoringOtherApps: true)
                    StandaloneManager.shared.checkNow()
                }
                Button("Check for Harbor Updates…") {
                    NSApp.activate(ignoringOtherApps: true)
                    HarborUpdater.shared.checkNow()
                }
                Divider()
                Button("Quit Harbor") { NSApp.terminate(nil) }
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 15))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .foregroundStyle(t.secondary)
            .help("More")
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
    }

    private func iconButton(_ t: HarborTheme, _ symbol: String, _ help: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13, weight: .medium)).frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(t.secondary)
        .help(help).accessibilityLabel(help)
    }

    private func footerButton(_ t: HarborTheme, _ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                Text(title).font(.system(size: 12, weight: .semibold))
                    .lineLimit(1).fixedSize()
            }
            .foregroundStyle(t.text)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(t.fieldStroke, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain)
        .fixedSize()
    }

    /// The panel stays up after a click unless it's closed; opening something should put it away.
    private func closePanel() {
        NSApp.keyWindow?.orderOut(nil)
    }
}

/// One account in the panel: its name, whether it's open, and its session and week meters. Click to open it.
private struct UsageCard: View {
    let theme: HarborTheme
    let name: String
    let color: Color
    let running: Bool
    let usage: OfficialUsage?
    let warning: [String]?
    let open: () -> Void
    @Local private var hover = false

    var body: some View {
        let t = theme
        Button(action: open) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle().fill(color).frame(width: 9, height: 9)
                    Text(name).font(.system(size: 13, weight: .semibold)).foregroundStyle(t.text).lineLimit(1)
                    if let warning {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11)).foregroundStyle(t.accent)
                            .help(UsageStore.sameAccountText(warning))
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Circle().fill(running ? t.lampOn : t.lampOff).frame(width: 6, height: 6)
                        Text(running ? "Open" : "Closed").font(.system(size: 11)).foregroundStyle(t.secondary)
                    }
                }
                if let u = usage {
                    MeterRow(theme: t, label: "Session", window: u.session, resetsWhenIdle: "No active session")
                    if u.sevenDay != nil {
                        MeterRow(theme: t, label: "Week", window: u.week, resetsWhenIdle: nil)
                    }
                    ForEach(u.scoped, id: \.name) { s in
                        MeterRow(theme: t, label: s.name, window: s.window.current ? s.window : nil, resetsWhenIdle: nil)
                    }
                } else {
                    Text(Prefs.officialUsage ? "No usage yet. Open it once and sign in." : "Usage is off in Settings.")
                        .font(.system(size: 11)).foregroundStyle(t.secondary)
                }
            }
            .padding(10)
            .background(t.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(hover ? t.tint : t.panelStroke, lineWidth: hover ? 1.5 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .help("Open \(name)")
        .accessibilityLabel("Open \(name)")
    }
}

/// "Session  16% used · resets 3h 48m" over a bar that fills with what's used.
private struct MeterRow: View {
    let theme: HarborTheme
    let label: String
    let window: OfficialUsage.Window?
    let resetsWhenIdle: String?

    private var percent: Double { window?.percent ?? 0 }
    private var barColor: Color {
        switch percent {
        case ..<70: return theme.tint
        case ..<90: return Color(hex: 0xD9A441)
        default: return theme.accent
        }
    }
    private var detail: String {
        let used = "\(Int(percent.rounded()))% used"
        if let r = window?.resetsAt { return "\(used) · resets \(UsageStore.relative(r))" }
        if window == nil, let idle = resetsWhenIdle { return idle }
        return used
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(.system(size: 11, weight: .semibold)).foregroundStyle(theme.secondary)
                Spacer()
                Text(detail).font(.system(size: 11).monospacedDigit()).foregroundStyle(theme.text)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.divider)
                    Capsule().fill(barColor)
                        .frame(width: max(percent > 0 ? 4 : 0, geo.size.width * min(1, percent / 100)))
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .combine)
    }
}
