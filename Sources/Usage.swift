import Foundation

/// An estimate of Claude Code usage, counted from the session logs on this Mac.
/// It does not include chats in the Claude app or on claude.ai, and the percentage is only as good as the
/// limit it's measured against (set by you, or the busiest earlier session when left on automatic).
struct UsageSnapshot: Equatable {
    var sessionTokens: Int           // tokens in the current 5-hour block
    var sessionLimit: Int?           // tokens the block is measured against, if known
    var sessionResets: Date?         // end of the current block; nil when no block is active
    var weekTokens: Int              // tokens in the last 7 days
    var updated: Date
    var dayTokens: [Int] = []        // tokens per calendar day, oldest first, last 7 days
    var weekLimit: Int? = nil        // tokens the week is measured against, if known

    var sessionFraction: Double? {
        guard let limit = sessionLimit, limit > 0 else { return nil }
        return min(1, Double(sessionTokens) / Double(limit))
    }
    var weekFraction: Double? {
        guard let limit = weekLimit, limit > 0 else { return nil }
        return min(1, Double(weekTokens) / Double(limit))
    }
    var sessionLeftPercent: Int? { sessionFraction.map { max(0, min(100, Int(((1 - $0) * 100).rounded()))) } }
}

/// Reads Claude Code's own session logs (the same files ccusage and Claude Code Usage Monitor read).
/// Only local files are read; nothing is sent anywhere and no sign-in is touched.
enum LocalUsage {
    struct Entry { let time: Date; let tokens: Int; let key: String }

    static let blockLength: TimeInterval = 5 * 3600

    /// A set of folders to read, optionally limited to (or excluding) particular Claude Code sessions.
    struct Source: Sendable {
        var roots: [URL]
        var include: Set<String>? = nil     // only these session ids
        var exclude: Set<String> = []       // never these session ids
    }

    /// Session ids listed in a Claude data folder's Code-tab index (the `local_*.json` files).
    /// A session's transcript is named after this id, which is how shared transcripts are tied to a profile.
    static func sessionIDs(dataFolder: URL) -> Set<String> {
        let fm = FileManager.default
        var ids = Set<String>()
        let root = dataFolder.appendingPathComponent("claude-code-sessions", isDirectory: true)
        for account in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [] {
            for org in (try? fm.contentsOfDirectory(at: account, includingPropertiesForKeys: nil)) ?? [] {
                for f in (try? fm.contentsOfDirectory(at: org, includingPropertiesForKeys: nil)) ?? []
                where f.lastPathComponent.hasPrefix("local_") && f.pathExtension == "json" {
                    guard let obj = (try? JSONSerialization.jsonObject(with: Data(contentsOf: f))) as? [String: Any] else { continue }
                    for k in ["cliSessionId", "lastAssistantCliSessionId"] {
                        if let id = obj[k] as? String, !id.isEmpty { ids.insert(id) }
                    }
                }
            }
        }
        return ids
    }

    /// True when the file is a session's transcript (or a subagent log inside that session's folder).
    private static func matches(_ url: URL, _ ids: Set<String>) -> Bool {
        for c in url.pathComponents {
            if ids.contains(c) { return true }
            if c.hasSuffix(".jsonl"), ids.contains(String(c.dropLast(6))) { return true }
        }
        return false
    }

    /// Tokens counted per message: input, output and cache creation. Cache reads are left out,
    /// since they're re-reads of the same context rather than new work.
    static func scan(sources: [Source], since: Date) -> [Entry] {
        let fm = FileManager.default
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        var best: [String: Entry] = [:]   // a streamed message is logged many times: keep its largest count

        for source in sources {
        for root in source.roots {
            guard let walker = fm.enumerator(at: root, includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey]) else { continue }
            for case let url as URL in walker where url.pathExtension == "jsonl" {
                if let only = source.include, !matches(url, only) { continue }
                if !source.exclude.isEmpty, matches(url, source.exclude) { continue }
                let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                if modified < since { continue }
                guard let data = try? Data(contentsOf: url) else { continue }
                data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
                    let bytes = raw.bindMemory(to: UInt8.self)
                    var start = 0
                    let needle = Array("\"usage\"".utf8)
                    for i in 0...bytes.count {
                        guard i == bytes.count || bytes[i] == 10 else { continue }
                        defer { start = i + 1 }
                        guard i > start else { continue }
                        let line = UnsafeBufferPointer(rebasing: bytes[start..<i])
                        guard contains(line, needle) else { continue }
                        guard let obj = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
                              obj["type"] as? String == "assistant",
                              let msg = obj["message"] as? [String: Any],
                              let usage = msg["usage"] as? [String: Any],
                              (msg["model"] as? String) != "<synthetic>",
                              let ts = obj["timestamp"] as? String,
                              let time = iso.date(from: ts) ?? plain.date(from: ts), time >= since else { continue }
                        func n(_ k: String) -> Int { (usage[k] as? NSNumber)?.intValue ?? 0 }
                        let tokens = n("input_tokens") + n("output_tokens") + n("cache_creation_input_tokens")
                        let key = "\(msg["id"] as? String ?? "")|\(obj["requestId"] as? String ?? "")|\(msg["id"] == nil ? ts : "")"
                        if let old = best[key], old.tokens >= tokens { continue }
                        best[key] = Entry(time: time, tokens: tokens, key: key)
                    }
                }
            }
        }
        }
        return best.values.sorted { $0.time < $1.time }
    }

    private static func contains(_ hay: UnsafeBufferPointer<UInt8>, _ needle: [UInt8]) -> Bool {
        guard hay.count >= needle.count else { return false }
        let first = needle[0]
        var i = 0
        let last = hay.count - needle.count
        while i <= last {
            if hay[i] == first {
                var j = 1
                while j < needle.count && hay[i + j] == needle[j] { j += 1 }
                if j == needle.count { return true }
            }
            i += 1
        }
        return false
    }

    /// Groups entries into 5-hour blocks the way ccusage does: a block starts at the hour of its first
    /// message and a new one starts after it ends or after a 5-hour gap.
    static func blocks(_ entries: [Entry]) -> [(start: Date, end: Date, tokens: Int, last: Date)] {
        var out: [(start: Date, end: Date, tokens: Int, last: Date)] = []
        for e in entries {
            if var b = out.last, e.time < b.end, e.time.timeIntervalSince(b.last) < blockLength {
                b.tokens += e.tokens; b.last = e.time
                out[out.count - 1] = b
            } else {
                let hour = Date(timeIntervalSince1970: (e.time.timeIntervalSince1970 / 3600).rounded(.down) * 3600)
                out.append((hour, hour.addingTimeInterval(blockLength), e.tokens, e.time))
            }
        }
        return out
    }

    static func snapshot(sources: [Source], manualLimit: Int, manualWeekLimit: Int = 0, now: Date = Date()) -> UsageSnapshot {
        snapshot(entries: scan(sources: sources, since: now.addingTimeInterval(-30 * 86400)),
                 manualLimit: manualLimit, manualWeekLimit: manualWeekLimit, now: now)
    }

    static func snapshot(entries: [Entry], manualLimit: Int, manualWeekLimit: Int = 0, now: Date = Date()) -> UsageSnapshot {
        let all = blocks(entries)
        let active = all.last.flatMap { now < $0.end && now.timeIntervalSince($0.last) < blockLength ? $0 : nil }
        let earlier = all.filter { b in active.map { b.start != $0.start } ?? true }
        // On automatic, only trust "busiest earlier session" once there's some history to compare with;
        // otherwise show token counts instead of a misleading percentage.
        let autoLimit = earlier.count >= 3 ? earlier.map(\.tokens).max() : nil
        let limit = manualLimit > 0 ? manualLimit : autoLimit.flatMap { $0 > 0 ? $0 : nil }
        let week = entries.filter { $0.time >= now.addingTimeInterval(-7 * 86400) }.reduce(0) { $0 + $1.tokens }
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        var days = [Int](repeating: 0, count: 7)
        for e in entries {
            let back = cal.dateComponents([.day], from: cal.startOfDay(for: e.time), to: today).day ?? 99
            if back >= 0 && back < 7 { days[6 - back] += e.tokens }
        }
        // The week's limit: yours, or on automatic the busiest earlier 7 days, once there are two weeks of history.
        var perDay = [Int](repeating: 0, count: 30)
        for e in entries {
            let back = cal.dateComponents([.day], from: cal.startOfDay(for: e.time), to: today).day ?? 99
            if back >= 0 && back < 30 { perDay[back] += e.tokens }
        }
        let oldest = perDay.lastIndex(where: { $0 > 0 }) ?? 0
        var autoWeek: Int? = nil
        if oldest >= 13 {
            autoWeek = (7...23).map { end in perDay[end..<(end + 7)].reduce(0, +) }.max()
        }
        let weekLimit = manualWeekLimit > 0 ? manualWeekLimit : autoWeek.flatMap { $0 > 0 ? $0 : nil }
        return UsageSnapshot(sessionTokens: active?.tokens ?? 0, sessionLimit: limit,
                             sessionResets: active?.end, weekTokens: week, updated: now, dayTokens: days,
                             weekLimit: weekLimit)
    }
}

@MainActor
final class UsageStore: ObservableObject {
    static let shared = UsageStore()
    static let mainKey = "main"

    /// Keyed by profile id string, or "main" for the regular Claude app.
    @Published private(set) var snapshots: [String: UsageSnapshot] = [:]
    @Published private(set) var refreshing = false
    /// What Anthropic says for each account, keyed like `snapshots`. This is what Harbor shows.
    /// The local estimate (`snapshots`) only adds the per-day Claude Code chart.
    @Published private(set) var official: [String: OfficialUsage] = [:]
    private var timer: Timer?
    private var liveTimer: Timer?
    private var liveRunning = false
    private let live = LiveUsageFetcher()
    /// For each profile signed in as the same Claude account as another profile, the others' names.
    /// Never right: each profile should be a different account. It happens when a claude:// sign-in link
    /// reaches the wrong open Claude window, and it makes the two sign each other out.
    /// (The check is the one claude-multiprofile's `doctor` makes.)
    @Published private(set) var sameAccount: [String: [String]] = [:]
    private static let explainedKey = "officialUsageExplained"

    /// The regular Claude app's data folder.
    static var mainDataFolder: URL {
        Paths.home.appendingPathComponent("Library/Application Support/Claude", isDirectory: true)
    }

    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshEstimate() }
        }
        // The fetcher asks each account at most every two minutes; this just gives it the chance.
        liveTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshLive() }
        }
    }

    /// Asks Anthropic again (now, for the Refresh button) and recounts the local estimate.
    func refresh() {
        refreshLive(force: true)
        refreshEstimate()
    }

    /// Asks Anthropic for each account's usage, with each profile's own Claude sign-in.
    func refreshLive(force: Bool = false) {
        checkSameAccount()
        guard Prefs.officialUsage, !liveRunning else { return }
        // The first time, say why macOS is about to ask about the keychain. The next tick (within a minute) asks.
        if !UserDefaults.standard.bool(forKey: Self.explainedKey) {
            UserDefaults.standard.set(true, forKey: Self.explainedKey)
            ProfileStore.shared.notice = "Harbor now shows each account's real usage from Anthropic. In a moment, macOS will ask to let Harbor use \"Claude Safe Storage\" in your keychain. Choose Always Allow. You can turn this off in Settings → Advanced."
            return
        }
        liveRunning = true
        var targets: [(key: String, folder: URL)] = [(Self.mainKey, Self.mainDataFolder)]
        targets += ProfileStore.shared.profiles.map { (key: $0.id.uuidString, folder: $0.dataURL) }
        let fetcher = live
        Task {
            var result = official
            for target in targets {
                if let u = await fetcher.usage(key: target.key, dataFolder: target.folder, force: force) {
                    result[target.key] = u
                }
            }
            let keys = Set(targets.map { $0.key })
            official = result.filter { keys.contains($0.key) }
            liveRunning = false
        }
    }

    private func checkSameAccount() {
        // Profiles only: a profile on the same account as the regular Claude app is a normal setup.
        let seats: [(key: String, name: String, folder: URL)] = ProfileStore.shared.profiles.map { (key: $0.id.uuidString, name: $0.appDisplayName, folder: $0.dataURL) }
        var byAccount: [String: [(key: String, name: String)]] = [:]
        for seat in seats {
            guard let id = ClaudeSignIn.accountID(dataFolder: seat.folder) else { continue }
            byAccount[id, default: []].append((key: seat.key, name: seat.name))
        }
        var result: [String: [String]] = [:]
        for group in byAccount.values where group.count > 1 {
            for seat in group {
                result[seat.key] = group.filter { $0.key != seat.key }.map { $0.name }
            }
        }
        if result != sameAccount { sameAccount = result }
    }

    /// What to show on a profile signed in as the same account as another.
    static func sameAccountText(_ others: [String]) -> String {
        "Signed in to the same Claude account as \(others.joined(separator: " and ")), so they'll keep signing each other out. To fix it: quit every Claude window, open only this profile, sign out, and sign back in with the account this profile should use."
    }

    /// Called when "Get usage from Anthropic" is turned on or off in Settings.
    func officialUsageChanged(_ on: Bool) {
        if on {
            let fetcher = live
            Task {
                await fetcher.resetKeychainRefusal()
                refreshLive(force: true)
            }
        } else {
            official = [:]
        }
    }

    private func refreshEstimate() {
        guard !refreshing else { return }
        refreshing = true
        let home = Paths.home
        let profiles = ProfileStore.shared.profiles
        let manual = Prefs.sessionTokenLimit
        let manualWeek = Prefs.weekTokenLimit
        let mainKey = Self.mainKey
        Task {
            let result = await Task.detached(priority: .utility) { () -> [String: UsageSnapshot] in
                // Claude Code in a profile's Code tab keeps its transcripts in the shared ~/.claude folder.
                // Each profile's Code-tab index lists its sessions, which ties those transcripts to it.
                let shared = [home.appendingPathComponent(".claude/projects", isDirectory: true),
                              home.appendingPathComponent(".config/claude/projects", isDirectory: true)]
                let claimed = profiles.map { LocalUsage.sessionIDs(dataFolder: $0.dataURL) }
                let allClaimed = claimed.reduce(into: Set<String>()) { $0.formUnion($1) }
                var out: [String: UsageSnapshot] = [:]
                // Count each message once, even if a copied or resumed session repeats it in another file.
                let since = Date().addingTimeInterval(-30 * 86400)
                var seen = Set<String>()
                func take(_ sources: [LocalUsage.Source]) -> [LocalUsage.Entry] {
                    let fresh = LocalUsage.scan(sources: sources, since: since).filter { !seen.contains($0.key) }
                    seen.formUnion(fresh.map(\.key))
                    return fresh
                }
                for (p, ids) in zip(profiles, claimed) {
                    let own = URL(fileURLWithPath: p.codeConfigPath).appendingPathComponent("projects", isDirectory: true)
                    let entries = take([LocalUsage.Source(roots: [own]), LocalUsage.Source(roots: shared, include: ids)])
                    out[p.id.uuidString] = LocalUsage.snapshot(entries: entries, manualLimit: manual, manualWeekLimit: manualWeek)
                }
                // The regular app: everything in the shared folder that no profile claims.
                let main = take([LocalUsage.Source(roots: shared, exclude: allClaimed)])
                out[mainKey] = LocalUsage.snapshot(entries: main, manualLimit: manual, manualWeekLimit: manualWeek)
                return out
            }.value
            snapshots = result
            refreshing = false
        }
    }

    func summary(for id: UUID) -> String? { summary(key: id.uuidString) }

    /// "Session 72% · resets 38 min · Week 16%", from Anthropic's own numbers. Nil until Anthropic has answered.
    func summary(key: String) -> String? {
        guard let o = official[key] else { return nil }
        var parts: [String] = []
        if let s = o.session {
            parts.append("Session \(Int(s.percent.rounded()))%")
            if let r = s.resetsAt { parts.append("resets \(Self.relative(r))") }
        } else {
            parts.append("Session 0%")
        }
        if let w = o.week { parts.append("Week \(Int(w.percent.rounded()))%") }
        return parts.joined(separator: " · ")
    }

    /// The official numbers need no setup, so the old "match Claude's numbers" prompt never shows.
    func needsSetup(key: String) -> Bool { false }

    /// Shown where an account has no numbers yet.
    static var noUsageText: String {
        Prefs.officialUsage
            ? "Usage shows up once this profile has been opened and signed in. If macOS asked about \"Claude Safe Storage\", choose Always Allow."
            : "Turn on \"Get usage from Anthropic\" in Settings → Advanced to see this account's usage."
    }

    /// "$12.40 of $50.00 extra usage".
    static func money(_ e: OfficialUsage.Extra) -> String {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = e.currency
        let used = f.string(from: NSNumber(value: e.used)) ?? String(format: "%.2f", e.used)
        guard let limit = e.limit else { return "\(used) spent" }
        return "\(used) of \(f.string(from: NSNumber(value: limit)) ?? String(format: "%.2f", limit))"
    }

    /// "just now", "4 min ago", "2h ago".
    static func ago(_ date: Date) -> String {
        let secs = Int(-date.timeIntervalSinceNow)
        if secs < 60 { return "just now" }
        if secs < 3600 { return "\(secs / 60) min ago" }
        if secs < 86400 { return "\(secs / 3600)h ago" }
        return "\(secs / 86400)d ago"
    }

    /// Works out the limits so Harbor's percentages match what Claude's own usage page shows right now.
    /// Returns a message to show the user.
    @discardableResult
    func calibrate(sessionPct: String, weekPct: String, key: String? = nil) -> String {
        // Use the profile being looked at, otherwise whichever has a session running, otherwise the busiest week.
        let withData = snapshots.values.filter { $0.weekTokens > 0 }
        let base = key.flatMap { snapshots[$0] }.flatMap { $0.weekTokens > 0 ? $0 : nil }
            ?? withData.filter { $0.sessionResets != nil }.max(by: { $0.sessionTokens < $1.sessionTokens })
            ?? withData.max(by: { $0.weekTokens < $1.weekTokens })
        guard let s = base else {
            return "There's no Claude Code usage on this Mac yet to set up against."
        }
        func pct(_ text: String) -> Double? {
            guard let p = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "%", with: "")),
                  p >= 1, p <= 100 else { return nil }
            return p
        }
        var notes: [String] = []
        if let p = pct(sessionPct) {
            if s.sessionTokens > 0, s.sessionResets != nil {
                UserDefaults.standard.set(Int((Double(s.sessionTokens) / (p / 100)).rounded()), forKey: Prefs.sessionLimitKey)
                notes.append("Session set up.")
            } else { notes.append("No session is active right now, so the session wasn't set up.") }
        }
        if let p = pct(weekPct) {
            UserDefaults.standard.set(Int((Double(s.weekTokens) / (p / 100)).rounded()), forKey: Prefs.weekLimitKey)
            notes.append("Week set up.")
        }
        refresh()
        return notes.isEmpty ? "Enter a percentage from 1 to 100 for the session, the week, or both." : notes.joined(separator: " ")
    }

    /// What's left for one account, measured the way Settings says.
    func reading(key: String) -> MenuBarReading? {
        guard let o = official[key] else { return nil }
        let session = max(0, 100 - (o.session?.percent ?? 0))
        let week = o.sevenDay == nil ? nil : max(0, 100 - (o.week?.percent ?? 0))
        let value: Double?
        switch Prefs.menuBarMetric {
        case 1: value = session
        case 2: value = week ?? session
        default: value = [session, week].compactMap { $0 }.min()
        }
        return MenuBarReading(session: session, week: week, value: value)
    }

    /// The menu bar's reading: by default the account closest to running out, so it never looks better than it is.
    /// Otherwise the profile used last (or the regular app).
    func menuBarReading(lastActive id: UUID?) -> MenuBarReading? {
        if Prefs.menuBarFollow == 1 {
            if let id, let r = reading(key: id.uuidString) { return r }
            return reading(key: Self.mainKey)
        }
        return official.keys.compactMap { reading(key: $0) }
            .min { ($0.value ?? 100) < ($1.value ?? 100) }
    }

    /// "55% left" for the menu bar.
    func menuBarTitle(for id: UUID?) -> String? {
        menuBarReading(lastActive: id)?.value.map { "\(Int($0.rounded()))% left" }
    }

    static func compact(_ n: Int) -> String {
        switch n {
        case 1_000_000...: return String(format: "%.1fM", Double(n) / 1_000_000)
        case 1_000...: return String(format: "%.0fK", Double(n) / 1_000)
        default: return "\(n)"
        }
    }

    static func relative(_ date: Date) -> String {
        let secs = Int(date.timeIntervalSinceNow)
        if secs <= 0 { return "now" }
        if secs < 3600 { return "\(max(1, secs / 60)) min" }
        if secs < 86400 { return "\(secs / 3600)h \((secs % 3600) / 60)m" }
        return "\(secs / 86400)d \((secs % 86400) / 3600)h"
    }
}
