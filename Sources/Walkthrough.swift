import AppKit
import SwiftUI

extension Notification.Name {
    static let showGuide = Notification.Name("Harbor.showGuide")
}

/// The "get started" guide. Shown on first launch, again once when the guide gets new pages
/// (see `WalkthroughSheet.version`), and any time from Settings → Help.
struct WalkthroughSheet: View {
    /// Bump when the guide gains pages people who already saw it should see.
    static let version = 3

    let theme: HarborTheme
    var onClose: () -> Void
    @Local private var index = 0
    @Local private var linkRouting = Launcher.isLinkRouter

    @AppStorage(Prefs.appearanceKey) private var appearance = 0

    /// First launch, or the guide has new pages: it has to be read to the end.
    /// Opened again from Help, it can be closed at any point.
    @Local private var required = !Prefs.walkthroughSeen || Prefs.walkthroughVersion < WalkthroughSheet.version

    private enum Extra { case plain, appearance, linkRouting, folderPath, modeIcons, setupIcons }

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
                      "Create Launcher: adds a launcher to ~/Applications/Harbor Profiles for Spotlight, Launchpad and the Dock.",
                      "Drag profiles to reorder them. The menu bar follows."]),
        Step(symbol: "desktopcomputer",
             title: "Should Claude be able to use this Mac?",
             text: "Claude can do more than chat. With the computer link, you can ask it to work on this Mac, such as opening apps, clicking and typing, even when you ask from your phone or the web.",
             points: ["You may want it if you send Claude tasks while you're away from your desk, or want it to operate apps for you.",
                      "You may not need it if you mostly chat and write, or share files with Claude yourself.",
                      "It depends on your Claude plan, and a work or school organization can turn it off.",
                      "Your answer decides which launch mode to use, on the next page."]),
        Step(symbol: "dock.rectangle",
             title: "Choose a launch mode",
             text: "The launch mode decides which copy of Claude a profile opens. Set it for each profile. Both modes keep profiles separate from each other.",
             points: ["Signed Claude (the usual choice): the original Claude app, unchanged. “Signed” means your Mac can confirm it's genuine. It can use the computer link, but its open window looks like regular Claude.",
                      "Standalone Copy: a copy of Claude that Harbor makes for one profile, with its own name and icon, so you can tell windows apart. The computer link may not work in it.",
                      "Not sure? Keep Signed Claude. To switch later, quit the profile and change Launch mode. It keeps using the same profile folder.",
                      "The first time a Standalone Copy opens, macOS asks to use “Claude Safe Storage”. Choose Always Allow, not Allow."],
             extra: .modeIcons),
        Step(symbol: "square.on.square",
             title: "Which setup fits you?",
             text: "Here are three common setups, using a Work and a Personal profile as the example.",
             points: ["Both need the computer link: use Signed Claude for both. Add each profile's launcher to the Dock and click it to switch. Their open windows share Claude's icon.",
                      "Neither needs it, and you want to tell them apart: use Standalone Copy for both. Each open window has its own name and icon.",
                      "Only one needs it: use Signed Claude for that one, and Standalone Copy for the other.",
                      "A launcher is the badged icon you click to open a profile. In Signed Claude mode, the badge shows on the launcher, not on the open window."],
             extra: .setupIcons),
        Step(symbol: "link",
             title: "Send claude:// links to the right profile",
             text: "Email sign-in links, single sign-on and shared chats open the Claude app directly, and normally all go to your regular Claude app. Turn this on and Harbor sends them to the profile you used last. If it can't tell, it asks.",
             points: ["Not needed for “Continue with Google”. Turning it off gives the links back to Claude."],
             extra: .linkRouting),
        Step(symbol: "terminal.fill",
             title: "Claude Code and your computer",
             text: "“Open Claude Code” starts Claude Code in Terminal, signed in as that profile's account. When Claude works with your files or screen, it goes through the profile signed in to that account.",
             points: ["Add folders in the right profile (+ › Add folder). Folders aren't shared between profiles.",
                      "If Claude can't see your files or screen, check System Settings › Privacy & Security. A Signed Claude profile is listed as “Claude”; a Standalone Copy has its own name."]),
        Step(symbol: "externaldrive.fill.badge.timemachine",
             title: "Menu bar, backups and settings",
             text: "Harbor lives in your menu bar too: open any profile, or all of them, from there. It also shows how much of your 5-hour limit is left, straight from Anthropic. Closing Harbor's window doesn't quit it.",
             points: ["When macOS asks to let Harbor use “Claude Safe Storage”, choose Always Allow. That's how Harbor reads each account's usage.",
                      "Harbor backs up your Claude Code sessions once a day, and before anything risky. Manage them in Settings → Backups.",
                      "Settings (⌘,) also has the look, usage and link routing.",
                      "Open this guide again from Settings → Help."],
             screenshot: "menu-bar-2.1.jpg"),
    ]

    /// How two open profiles look in the Dock. nil is a Signed Claude window (Claude's own icon);
    /// a name is a Standalone Copy with Harbor's badge. Drawn from the installed Claude's icon.
    private func dockExample(_ title: String, _ names: [String?]) -> some View {
        VStack(spacing: 8) {
            Text(title).font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
            HStack(alignment: .top, spacing: 4) {
                ForEach(Array(names.enumerated()), id: \.offset) { _, name in
                    VStack(spacing: 4) {
                        Image(nsImage: dockIcon(name))
                            .resizable().frame(width: 52, height: 52)
                        Text(name.map { "Claude \($0)" } ?? "Claude")
                            .font(.system(size: 10)).foregroundStyle(.black.opacity(0.8))
                            .lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(width: 82)
                }
            }
            .padding(.horizontal, 6).padding(.vertical, 8)
            .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 14))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): the Dock shows \(names.map { $0.map { "Claude \($0)" } ?? "Claude" }.joined(separator: " and "))")
    }

    private func dockIcon(_ name: String?) -> NSImage {
        let claude = Paths.claudeApp
        guard let name else {
            return claude.map { NSWorkspace.shared.icon(forFile: $0.path) }
                ?? NSImage(systemSymbolName: "app.fill", accessibilityDescription: nil)!
        }
        let sample = Profile(id: UUID(), name: name, color: name == "Work" ? .blue : .green,
                             dataPath: "", codeConfigPath: "", createdAt: Date())
        return ShortcutBuilder.badgedIcon(for: sample, claude: claude, size: 128)
    }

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
                } else if s.extra == .modeIcons {
                    HStack(spacing: 40) {
                        dockExample("Signed Claude", [nil, nil])
                        dockExample("Standalone Copy", ["Work", "Personal"])
                    }
                } else if s.extra == .setupIcons {
                    HStack(spacing: 16) {
                        dockExample("Both need the link", [nil, nil])
                        dockExample("Neither needs it", ["Work", "Personal"])
                        dockExample("Only one needs it", [nil, "Personal"])
                    }
                } else {
                    Circle().fill(.white.opacity(t.night ? 0.12 : 0.28)).frame(width: 150, height: 150)
                    Image(systemName: s.symbol)
                        .font(.system(size: 62, weight: .regular))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
                        .accessibilityHidden(true)
                }
            }
            .frame(height: s.screenshot != nil ? 220 : (s.extra == .modeIcons || s.extra == .setupIcons ? 160 : 140))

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
                case .plain, .modeIcons, .setupIcons:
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
                if required || last {
                    Spacer().frame(width: 60)
                } else {
                    Button("Close") { onClose() }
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
        .interactiveDismissDisabled(required)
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
