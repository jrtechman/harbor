import AppKit
import SwiftUI

extension Notification.Name {
    static let showGuide = Notification.Name("Harbor.showGuide")
}

/// The "get started" guide. Shown on first launch, again once when the guide gets new pages
/// (see `WalkthroughSheet.version`), and any time from Settings → Help.
struct WalkthroughSheet: View {
    /// Bump when the guide gains pages people who already saw it should see.
    static let version = 2

    let theme: HarborTheme
    var onClose: () -> Void
    @Local private var index = 0
    @Local private var linkRouting = Launcher.isLinkRouter

    @AppStorage(Prefs.appearanceKey) private var appearance = 0

    private enum Extra { case plain, appearance, linkRouting, folderPath }

    private struct Step {
        let symbol: String
        let title: String
        let text: String
        var points: [String] = []
        /// A picture of Harbor itself (a file in the app's Resources), shown in place of the symbol.
        var screenshot: String? = nil
        /// Used in place of `screenshot` in the night look.
        var nightScreenshot: String? = nil
        var extra: Extra = .plain
    }

    private let steps: [Step] = [
        Step(symbol: "sailboat.fill",
             title: "Welcome aboard",
             text: "Harbor lets you use several Claude accounts on this Mac at the same time, like work and personal. Each profile is its own Claude window, with its own sign-in and history. In Harbor, every profile is a boat.",
             points: ["Your regular Claude app stays exactly as it is. Harbor never changes it."],
             screenshot: "day-view.jpg", nightScreenshot: "map-view.jpg"),
        Step(symbol: "circle.lefthalf.filled",
             title: "Pick a look",
             text: "Harbor shows daylight in light mode and a night harbor in dark mode. Choose one to keep it, or follow your Mac.",
             extra: .appearance),
        Step(symbol: "plus.circle.fill",
             title: "One profile per account",
             text: "Press “+ New profile”, name it after the account, like Work or Personal, and pick a color. The first time it opens, you sign in to that account in its window.",
             points: ["Make one profile for each Claude account you use.",
                      "Don't sign in to the same account in two profiles. They can sign each other out."],
             screenshot: "list-view.jpg"),
        Step(symbol: "folder.fill.badge.person.crop",
             title: "Each profile keeps its own folder",
             text: "A profile's folder holds its sign-in, settings, connected folders and local sessions (Cowork and Claude Code tasks). Regular chats sync to your Claude account. Local sessions don't: they live only in this folder.",
             points: ["Don't move, rename or delete a profile's folder.",
                      "To find it, use Show Data in Finder in the profile's settings.",
                      "To remove a profile but keep its data, choose Remove Profile, Keep Data."],
             extra: .folderPath),
        Step(symbol: "rectangle.on.rectangle",
             title: "Open and switch",
             text: "Click a boat to select it, and double-click to open it. Open as many as you like at once.",
             points: ["The ship's log below the map shows the selected profile.",
                      "Switch between Map and List, or search, from the top bar.",
                      "More than six profiles? Use the pager on the map."]),
        Step(symbol: "paintpalette.fill",
             title: "Make each profile yours",
             text: "Open a profile's settings to change how it looks and launches.",
             points: ["Name and color: the color tags the profile everywhere in Harbor.",
                      "Icon: pick any square picture (PNG, JPEG, HEIC or .icns), or keep Claude's with a color badge.",
                      "Create App: adds a launcher to ~/Applications/Harbor Profiles for Spotlight and the Dock.",
                      "Drag profiles to reorder them. The menu bar follows."]),
        Step(symbol: "dock.rectangle",
             title: "Give a profile its own Dock icon",
             text: "Turn on “Standalone app” in a profile's log to give it its own name and icon in the Dock and in ⌘-Tab. It opens the right account even when Harbor isn't running.",
             points: ["The first time it opens, macOS asks to use “Claude Safe Storage”. Choose Always Allow, not Allow, so it stays signed in.",
                      "Harbor rebuilds it when Claude updates. If it's open, you'll see Restart to Update."]),
        Step(symbol: "link",
             title: "Send claude:// links to the right profile",
             text: "Email sign-in links, single sign-on and shared chats open the Claude app directly, and normally all go to your regular Claude app. Turn this on and Harbor sends them to the profile you used last. If it can't tell, it asks.",
             points: ["Not needed for “Continue with Google”. Turning it off gives the links back to Claude."],
             extra: .linkRouting),
        Step(symbol: "terminal.fill",
             title: "Claude Code and your computer",
             text: "“Open Claude Code” starts Claude Code in Terminal, signed in as that profile's account. When Claude works with your files or screen, it goes through the profile signed in to that account.",
             points: ["Add folders in the right profile (+ › Add folder). Folders aren't shared between profiles.",
                      "Permissions are set per app. If a profile can't see your files or screen, check System Settings › Privacy & Security for that profile's app."]),
        Step(symbol: "externaldrive.fill.badge.timemachine",
             title: "Menu bar, backups and settings",
             text: "Harbor lives in your menu bar too: open any profile, or all of them, from there. Closing Harbor's window doesn't quit it.",
             points: ["Harbor backs up your Claude Code sessions once a day, and before anything risky. Manage them in Settings → Backups.",
                      "Settings (⌘,) also has the look, usage and link routing.",
                      "Open this guide again from Settings → Help."],
             screenshot: "menu-bar.png"),
    ]

    private func picture(_ s: Step, night: Bool) -> NSImage? {
        guard let name = (night ? s.nightScreenshot : nil) ?? s.screenshot,
              let url = Bundle.main.url(forResource: name, withExtension: nil) else { return nil }
        return NSImage(contentsOf: url)
    }

    var body: some View {
        let t = theme
        let s = steps[index]
        let last = index == steps.count - 1
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(colors: [t.waterTop, t.waterBottom], startPoint: .top, endPoint: .bottom)
                if let img = picture(s, night: t.night) {
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.35), lineWidth: 1))
                        .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
                        .padding(.horizontal, 40).padding(.vertical, 16)
                        .accessibilityLabel("Screenshot of Harbor")
                } else {
                    Circle().fill(.white.opacity(t.night ? 0.12 : 0.28)).frame(width: 150, height: 150)
                    Image(systemName: s.symbol)
                        .font(.system(size: 62, weight: .regular))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
                        .accessibilityHidden(true)
                }
            }
            .frame(height: 220)

            VStack(alignment: .leading, spacing: 10) {
                Text("Step \(index + 1) of \(steps.count)")
                    .font(.system(size: 11, weight: .semibold)).tracking(1.2).foregroundStyle(t.secondary)
                Text(s.title).font(.system(size: 24, weight: .bold, design: .rounded)).foregroundStyle(t.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(s.text).font(.system(size: 14)).foregroundStyle(t.text)
                    .fixedSize(horizontal: false, vertical: true)
                switch s.extra {
                case .appearance:
                    Picker("Look", selection: Binding(
                        get: { appearance },
                        set: { appearance = $0; AppPolicy.apply() })) {
                        Text("Follow Mac").tag(0)
                        Text("Day").tag(1)
                        Text("Night").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .padding(.top, 6)
                    Text("Change this later in Settings → Appearance.")
                        .font(.system(size: 12)).foregroundStyle(t.secondary)
                        .padding(.top, 2)
                case .linkRouting:
                    Toggle(isOn: Binding(get: { linkRouting }, set: { on in
                        Launcher.setLinkRouting(on) { ok in linkRouting = ok ? on : Launcher.isLinkRouter }
                    })) {
                        Text("Send claude:// links to the active profile")
                            .font(.system(size: 13, weight: .medium)).foregroundStyle(t.text)
                    }
                    .toggleStyle(.switch).tint(t.tint)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .background(t.field, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(t.fieldStroke, lineWidth: 1))
                    .padding(.top, 4)
                case .folderPath:
                    Text("~/Library/Application Support/Harbor/Profiles")
                        .font(.system(size: 12, design: .monospaced)).foregroundStyle(t.secondary)
                        .textSelection(.enabled)
                case .plain:
                    EmptyView()
                }
                if !s.points.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(s.points, id: \.self) { p in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Circle().fill(t.tint).frame(width: 6, height: 6).offset(y: -1)
                                Text(p).font(.system(size: 13)).foregroundStyle(t.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 32).padding(.top, 20)
            .frame(maxWidth: .infinity, alignment: .topLeading)

            HStack {
                if last {
                    Spacer().frame(width: 60)
                } else {
                    Button("Skip") { onClose() }
                        .buttonStyle(.plain).foregroundStyle(t.secondary)
                        .frame(width: 60, alignment: .leading)
                }
                Spacer()
                HStack(spacing: 7) {
                    ForEach(0..<steps.count, id: \.self) { i in
                        Circle().fill(i == index ? t.accent : t.secondary.opacity(0.35)).frame(width: 7, height: 7)
                    }
                }
                .accessibilityHidden(true)
                Spacer()
                HStack(spacing: 8) {
                    if index > 0 {
                        Button("Back") { index -= 1 }
                            .buttonStyle(HarborButtonStyle(kind: .ghost, theme: t))
                            .keyboardShortcut(.leftArrow, modifiers: [])
                    }
                    Button(last ? "Get started" : "Next") {
                        if last { onClose() } else { index += 1 }
                    }
                    .buttonStyle(HarborButtonStyle(kind: .primary, theme: t))
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.horizontal, 28).padding(.vertical, 18)
        }
        .frame(width: 600, height: 640)
        .background(t.panel)
        .onAppear { linkRouting = Launcher.isLinkRouter }
    }
}

/// Shown once, right after the guide: percentages need a limit, and one reading from Claude's usage page sets it.
struct UsageSetupSheet: View {
    let theme: HarborTheme
    var onClose: () -> Void
    @Local private var sessionPct = ""
    @Local private var weekPct = ""
    @Local private var result: String?

    var body: some View {
        let t = theme
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                LinearGradient(colors: [t.waterTop, t.waterBottom], startPoint: .top, endPoint: .bottom)
                Circle().fill(.white.opacity(t.night ? 0.12 : 0.28)).frame(width: 110, height: 110)
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .font(.system(size: 46)).foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 5, y: 2)
                    .accessibilityHidden(true)
            }
            .frame(height: 130)

            VStack(alignment: .leading, spacing: 12) {
                Text("Show your usage as percentages")
                    .font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(t.text)
                Text("Harbor counts your Claude Code work, but only Claude knows your limits. Open Claude's usage page, then type what it shows right now. Harbor works out the rest and keeps the percentages up to date.")
                    .font(.system(size: 13.5)).foregroundStyle(t.text)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Text("Session").font(.system(size: 13)).foregroundStyle(t.secondary)
                    TextField("%", text: $sessionPct).textFieldStyle(.roundedBorder).frame(width: 64)
                    Text("Week").font(.system(size: 13)).foregroundStyle(t.secondary).padding(.leading, 8)
                    TextField("%", text: $weekPct).textFieldStyle(.roundedBorder).frame(width: 64)
                }
                .padding(.top, 4)
                if let r = result {
                    Text(r).font(.system(size: 12.5)).foregroundStyle(t.running)
                } else {
                    Text("You can do this later in Settings → Advanced. It only counts Claude Code on this Mac, so it can read a little lower than Claude's own page.")
                        .font(.system(size: 12)).foregroundStyle(t.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 28).padding(.top, 20)
            Spacer(minLength: 0)
            HStack {
                Spacer()
                if result == nil {
                    Button("Not now") { onClose() }
                        .buttonStyle(HarborButtonStyle(kind: .ghost, theme: t))
                    Button("Set up") {
                        result = UsageStore.shared.calibrate(sessionPct: sessionPct, weekPct: weekPct)
                    }
                    .buttonStyle(HarborButtonStyle(kind: .primary, theme: t))
                    .keyboardShortcut(.defaultAction)
                } else {
                    Button("Done") { onClose() }
                        .buttonStyle(HarborButtonStyle(kind: .primary, theme: t))
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.horizontal, 28).padding(.vertical, 18)
        }
        .frame(width: 500, height: 440)
        .background(t.panel)
    }
}
