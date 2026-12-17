import CommonCrypto
import Foundation
import Security

// The official usage numbers, asked of Anthropic with each profile's own Claude sign-in.
//
// Adapted from agent-profiles by Aji Purnomo (MIT License, https://github.com/ajipurn/agent-profiles),
// DesktopLogin.swift and ClaudeLiveUsage.swift. See THIRD_PARTY_NOTICES.md.
//
// Claude Desktop keeps its sign-in in the data folder's config.json as `oauth:tokenCacheV2`, sealed with
// Electron's safeStorage (AES-128-CBC under a key made from the "Claude Safe Storage" keychain password).
// Harbor opens it, picks an access token that hasn't expired, and sends it once to Anthropic's own usage
// endpoint, the one Claude's Code tab asks. Tokens are never refreshed, written back or saved: refreshing
// would replace Claude's own token and sign that profile out. Everything here is Claude's internals and
// can change, so every step fails quietly: anything unexpected just means "no official numbers".

/// What Claude's own usage page shows for one account.
struct OfficialUsage: Equatable {
    struct Window: Equatable {
        /// Percent of the limit used, 0–100.
        let percent: Double
        let resetsAt: Date?
        var fraction: Double { min(1, max(0, percent / 100)) }
        /// A window whose reset time has passed says nothing about now.
        var current: Bool { resetsAt.map { $0 > Date() } ?? true }
        var usedText: String { "\(Int(percent.rounded()))% used" }
    }
    /// A weekly limit that covers only some models ("Opus", "Sonnet").
    struct Scoped: Equatable {
        let name: String
        let window: Window
    }
    /// Pay-as-you-go spend beyond the plan.
    struct Extra: Equatable {
        let used: Double
        let limit: Double?
        let currency: String
    }

    var fiveHour: Window?
    var sevenDay: Window?
    var scoped: [Scoped] = []
    var extra: Extra?
    /// When Anthropic answered.
    var asOf: Date

    var session: Window? { fiveHour.flatMap { $0.current ? $0 : nil } }
    var week: Window? { sevenDay.flatMap { $0.current ? $0 : nil } }
}

/// Claude Desktop's sign-in, read from a data folder.
enum ClaudeSignIn {
    struct Token: Equatable {
        let accessToken: String
        let expiresAt: Date
        let orgID: String
        let accountID: String?
        let apiHost: String
        let scope: String
    }

    struct Sealed: Equatable {
        let tokenCache: String
        let accountID: String?
    }

    /// The scope Claude gives the Code tab's token, the one Claude itself sends to the usage endpoint.
    static let codeScope = "user:sessions:claude_code"
    /// Tokens this close to expiring are left alone.
    static let expiryMargin: TimeInterval = 60

    /// The Claude account a data folder last signed in as. Read without the keychain.
    static func accountID(dataFolder: URL) -> String? {
        guard let data = try? Data(contentsOf: dataFolder.appendingPathComponent("config.json")),
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let id = json["lastKnownAccountUuid"] as? String, !id.isEmpty
        else { return nil }
        return id
    }

    static func sealed(dataFolder: URL) -> Sealed? {
        guard let data = try? Data(contentsOf: dataFolder.appendingPathComponent("config.json")),
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let cache = json["oauth:tokenCacheV2"] as? String, !cache.isEmpty
        else { return nil }
        return Sealed(tokenCache: cache, accountID: json["lastKnownAccountUuid"] as? String)
    }

    /// Opens a safeStorage value: base64 of "v10" + AES-128-CBC ciphertext,
    /// keyed by PBKDF2-SHA1(password, "saltysalt", 1003 rounds), IV of 16 spaces.
    static func decrypt(_ base64: String, password: Data) -> Data? {
        guard let raw = Data(base64Encoded: base64), raw.starts(with: Array("v10".utf8)) else { return nil }
        let cipher = Data(raw.dropFirst(3))
        guard !cipher.isEmpty, cipher.count % kCCBlockSizeAES128 == 0 else { return nil }
        let salt = Array("saltysalt".utf8)
        var key = [UInt8](repeating: 0, count: kCCKeySizeAES128)
        let derived = password.withUnsafeBytes { pw in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),
                                 pw.baseAddress?.assumingMemoryBound(to: CChar.self), password.count,
                                 salt, salt.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA1), 1003,
                                 &key, key.count)
        }
        guard derived == kCCSuccess else { return nil }
        let iv = [UInt8](repeating: 0x20, count: kCCBlockSizeAES128)
        var out = [UInt8](repeating: 0, count: cipher.count + kCCBlockSizeAES128)
        var moved = 0
        let status = cipher.withUnsafeBytes { input in
            CCCrypt(CCOperation(kCCDecrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding),
                    key, key.count, iv, input.baseAddress, cipher.count, &out, out.count, &moved)
        }
        guard status == kCCSuccess else { return nil }
        return Data(out.prefix(moved))
    }

    /// Every entry of an opened token cache that carries an access token.
    /// Keys read `[acct:<account>|]<client>:<org>:<apiHost>:<scope>`; values `{token, refreshToken, expiresAt (ms)}`.
    static func tokens(decrypted: Data) -> [Token] {
        guard let json = (try? JSONSerialization.jsonObject(with: decrypted)) as? [String: Any] else { return [] }
        return json.compactMap { key, value in
            guard let entry = value as? [String: Any],
                  let token = entry["token"] as? String, !token.isEmpty,
                  let expires = number(entry["expiresAt"]),
                  let parts = parseKey(key)
            else { return nil }
            return Token(accessToken: token, expiresAt: Date(timeIntervalSince1970: expires / 1000),
                         orgID: parts.org, accountID: parts.account, apiHost: parts.apiHost, scope: parts.scope)
        }
    }

    static func parseKey(_ key: String) -> (account: String?, org: String, apiHost: String, scope: String)? {
        var rest = Substring(key)
        var account: String?
        if rest.hasPrefix("acct:"), let bar = rest.firstIndex(of: "|") {
            account = String(rest[rest.index(rest.startIndex, offsetBy: 5) ..< bar])
            rest = rest[rest.index(after: bar)...]
        }
        let parts = rest.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, parts[1].count == 36 else { return nil }
        // The host is a URL origin, scheme://host[:port], and the scope after it has colons of its own.
        let tail = parts[2]
        guard let scheme = tail.range(of: "://"),
              let colon = tail[scheme.upperBound...].firstIndex(of: ":") else { return nil }
        var hostEnd = colon
        let afterColon = tail[tail.index(after: colon)...]
        if let next = afterColon.firstIndex(of: ":"), !afterColon[..<next].isEmpty,
           afterColon[..<next].allSatisfy({ $0.isASCII && $0.isNumber }) {
            hostEnd = next
        }
        let scope = tail[tail.index(after: hostEnd)...]
        guard !scope.isEmpty else { return nil }
        return (account, String(parts[1]), String(tail[..<hostEnd]), String(scope))
    }

    /// An unexpired token for the account Claude last signed in as, preferring the Code tab's,
    /// then the one that expires last.
    static func best(_ tokens: [Token], accountID: String?, now: Date = Date()) -> Token? {
        var pool = tokens.filter { $0.expiresAt.timeIntervalSince(now) > expiryMargin && isAnthropicHost($0.apiHost) }
        if let accountID {
            let mine = pool.filter { $0.accountID == accountID }
            pool = mine.isEmpty ? pool.filter { $0.accountID == nil } : mine
        }
        func isCode(_ t: Token) -> Bool { t.scope.split(separator: " ").contains(Substring(codeScope)) }
        return pool.max { a, b in
            isCode(a) == isCode(b) ? a.expiresAt < b.expiresAt : isCode(b)
        }
    }

    /// A token is only ever sent to Anthropic's own servers, over HTTPS.
    static func isAnthropicHost(_ origin: String) -> Bool {
        guard let url = URL(string: origin), url.scheme == "https", let host = url.host?.lowercased() else { return false }
        return host == "api.anthropic.com" || host == "claude.ai"
            || host.hasSuffix(".anthropic.com") || host.hasSuffix(".claude.ai")
    }

    /// `GET <apiHost>/api/oauth/usage`, as Claude's Code tab sends it.
    static func usageRequest(for token: Token) -> URLRequest? {
        guard isAnthropicHost(token.apiHost) else { return nil }
        let host = token.apiHost.hasSuffix("/") ? String(token.apiHost.dropLast()) : token.apiHost
        guard let url = URL(string: host + "/api/oauth/usage") else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(token.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        return request
    }

    static func decode(_ data: Data, asOf: Date) -> OfficialUsage? {
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        func window(_ key: String) -> OfficialUsage.Window? {
            guard let raw = obj[key] as? [String: Any], let percent = number(raw["utilization"]) else { return nil }
            return .init(percent: percent, resetsAt: (raw["resets_at"] as? String).flatMap(parseISO))
        }
        let five = window("five_hour")
        let seven = window("seven_day")
        guard five != nil || seven != nil else { return nil }

        var scoped: [OfficialUsage.Scoped] = []
        func add(_ name: String, _ w: OfficialUsage.Window?) {
            guard let w, !scoped.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else { return }
            scoped.append(.init(name: name, window: w))
        }
        for entry in obj["limits"] as? [Any] ?? [] {
            guard let limit = entry as? [String: Any], limit["kind"] as? String == "weekly_scoped",
                  let model = (limit["scope"] as? [String: Any])?["model"] as? [String: Any],
                  let name = (model["display_name"] as? String)?.trimmingCharacters(in: .whitespaces), !name.isEmpty,
                  let percent = number(limit["percent"]) else { continue }
            add(name, .init(percent: percent, resetsAt: (limit["resets_at"] as? String).flatMap(parseISO)))
        }
        add("Sonnet", window("seven_day_sonnet"))
        add("Opus", window("seven_day_opus"))

        var extra: OfficialUsage.Extra?
        if let e = obj["extra_usage"] as? [String: Any], e["is_enabled"] as? Bool == true {
            let scale = pow(10, number(e["decimal_places"]) ?? 2)
            extra = .init(used: (number(e["used_credits"]) ?? 0).rounded() / scale,
                          limit: number(e["monthly_limit"]).flatMap { $0 > 0 ? $0.rounded() / scale : nil },
                          currency: (e["currency"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "USD")
        }
        return OfficialUsage(fiveHour: five, sevenDay: seven, scoped: scoped, extra: extra, asOf: asOf)
    }

    static func number(_ value: Any?) -> Double? {
        if let v = value as? Double { return v }
        if let v = value as? Int { return Double(v) }
        if let v = value as? NSNumber { return v.doubleValue }
        return nil
    }

    static func parseISO(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }
}

/// Asks Anthropic for each account's usage, at most every two minutes per account.
///
/// The "Claude Safe Storage" password is read from the keychain at most once per run (macOS asks the
/// first time: choose Always Allow). A refusal is remembered until Harbor restarts, so the prompt never
/// repeats. Tokens stay in memory only for the request.
actor LiveUsageFetcher {
    static let interval: TimeInterval = 120
    static let retryAfterFailure: TimeInterval = 300
    static let retryAfterRateLimit: TimeInterval = 900

    private var password: Data?
    private var passwordUnavailable = false
    private var nextAsk: [String: Date] = [:]
    private var latest: [String: OfficialUsage] = [:]
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.timeoutIntervalForRequest = 20
        return URLSession(configuration: config)
    }()

    /// The account's latest numbers, asking again when they're due. `force` (the Refresh button) skips
    /// the wait between asks, not the longer waits after a failure or "too many requests".
    func usage(key: String, dataFolder: URL, force: Bool = false) async -> OfficialUsage? {
        let now = Date()
        if let due = nextAsk[key], due > now, !(force && due.timeIntervalSince(now) <= Self.interval) {
            return latest[key]
        }
        guard let sealed = ClaudeSignIn.sealed(dataFolder: dataFolder) else {
            // Not signed in yet: nothing to ask with. Check again later without touching the keychain.
            nextAsk[key] = now.addingTimeInterval(Self.retryAfterFailure)
            return latest[key]
        }
        guard let password = readPassword(),
              let opened = ClaudeSignIn.decrypt(sealed.tokenCache, password: password),
              let token = ClaudeSignIn.best(ClaudeSignIn.tokens(decrypted: opened), accountID: sealed.accountID, now: now),
              let request = ClaudeSignIn.usageRequest(for: token)
        else {
            nextAsk[key] = now.addingTimeInterval(Self.retryAfterFailure)
            return latest[key]
        }
        do {
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 200, let usage = ClaudeSignIn.decode(data, asOf: Date()) {
                latest[key] = usage
                nextAsk[key] = now.addingTimeInterval(Self.interval)
            } else {
                nextAsk[key] = now.addingTimeInterval(status == 429 ? Self.retryAfterRateLimit : Self.retryAfterFailure)
            }
        } catch {
            nextAsk[key] = now.addingTimeInterval(Self.retryAfterFailure)
        }
        return latest[key]
    }

    /// Lets the keychain be asked again, for example after the person turns the feature back on.
    func resetKeychainRefusal() { passwordUnavailable = false }

    private func readPassword() -> Data? {
        if let password { return password }
        guard !passwordUnavailable else { return nil }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "Claude Safe Storage",
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecReturnData as String: true,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data, !data.isEmpty else {
            // Refused, or no such item: don't ask again this run. Anything else (a locked screen) may pass later.
            if [errSecSuccess, errSecUserCanceled, errSecAuthFailed, errSecItemNotFound].contains(status) {
                passwordUnavailable = true
            }
            return nil
        }
        password = data
        return data
    }
}
