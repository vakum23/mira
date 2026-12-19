import Foundation
import Observation
#if canImport(Security)
import Security
#endif

// MARK: - Her own Claude key (Design/feedback/smarter-mira.md)

/// Where the key is kept. The real one is the Keychain; tests use memory.
public protocol SecretStore: Sendable {
    func read() -> String?
    func write(_ value: String) -> Bool
    func delete()
}

/// The key in the Keychain: on this device only, never synced, never in SwiftData or a log.
public struct KeychainSecret: SecretStore {
    let service: String
    let account: String

    public init(service: String = "app.mira.claude", account: String = "api-key") {
        self.service = service
        self.account = account
    }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account,
         kSecAttrSynchronizable as String: false,
         // On the Mac too, the key stays on this device only (the legacy keychain ignores it).
         kSecUseDataProtectionKeychain as String: true]
    }

    public func read() -> String? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func write(_ value: String) -> Bool {
        delete()
        var q = query
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    public func delete() {
        SecItemDelete(query as CFDictionary)
    }
}

/// For tests and previews.
public final class MemorySecret: SecretStore, @unchecked Sendable {
    private var value: String?
    private let lock = NSLock()
    public init(_ value: String? = nil) { self.value = value }
    public func read() -> String? { lock.withLock { value } }
    public func write(_ v: String) -> Bool { lock.withLock { value = v }; return true }
    public func delete() { lock.withLock { value = nil } }
}

/// Why a job went back to the on-device way. Only `badKey` is shown to her (in Settings);
/// the rest fall back quietly.
public enum ClaudeProblem: String, Sendable, Equatable {
    case noKey, badKey, busy, offline, refused, unreadable
}

public enum ClaudeResult<T: Sendable>: Sendable {
    case answer(T)
    case onDevice(ClaudeProblem)

    public var value: T? { if case .answer(let v) = self { v } else { nil } }
}

/// How hard Claude thinks: low for parsing and grouping, medium for Ask.
public enum ClaudeEffort: String, Sendable { case low, medium }

/// Messages API over plain HTTP (there is no official Swift SDK).
public struct ClaudeClient: Sendable {
    public static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    public static let model = "claude-opus-5-5"
    public static let version = "2026-10-21"
    public static let fallbackBeta = "server-side-fallback-2026-07-01"

    let key: String
    let session: URLSession
    /// The wait before the one retry after a 429 or 529.
    let retryAfter: Duration

    public init(key: String, session: URLSession = .shared, retryAfter: Duration = .seconds(2)) {
        self.key = key
        self.session = session
        self.retryAfter = retryAfter
    }

    /// The request for one job: a system prompt, the text, and the JSON shape the answer must
    /// take. No prefill and no `thinking` (adaptive is the default); refusals fall back on the
    /// server first.
    public func request(system: String, text: String, schema: Data, effort: ClaudeEffort) -> URLRequest {
        var r = URLRequest(url: Self.endpoint)
        r.httpMethod = "POST"
        r.timeoutInterval = 60
        r.setValue(key, forHTTPHeaderField: "x-api-key")
        r.setValue(Self.version, forHTTPHeaderField: "anthropic-version")
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        r.setValue(Self.fallbackBeta, forHTTPHeaderField: "anthropic-beta")
        let schemaObject = (try? JSONSerialization.jsonObject(with: schema)) ?? [String: Any]()
        let body: [String: Any] = [
            "model": Self.model,
            "max_tokens": 4000,
            "system": system,
            "messages": [["role": "user", "content": text]],
            "output_config": ["effort": effort.rawValue, "format": ["type": "json_schema", "schema": schemaObject]],
            "fallbacks": "default",
        ]
        r.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
        return r
    }

    /// Runs one job and decodes its answer, or says why it goes back to the device.
    public func run<T: Decodable & Sendable>(_ type: T.Type, system: String, text: String, schema: Data,
                                             effort: ClaudeEffort) async -> ClaudeResult<T> {
        let req = request(system: system, text: text, schema: schema, effort: effort)
        for attempt in 0..<2 {
            let data: Data, status: Int
            do {
                let (d, response) = try await session.data(for: req)
                data = d
                status = (response as? HTTPURLResponse)?.statusCode ?? 0
            } catch {
                return .onDevice(.offline)
            }
            switch status {
            case 200:
                return Self.decode(type, from: data)
            case 401, 403:
                return .onDevice(.badKey)
            case 429, 529:
                if attempt == 0 { try? await Task.sleep(for: retryAfter); continue }
                return .onDevice(.busy)
            default:
                return .onDevice(status >= 500 ? .busy : .unreadable)
            }
        }
        return .onDevice(.busy)
    }

    /// Reads the answer: a refusal (after the server's own fallback) or anything but JSON of
    /// the asked shape goes back to the device.
    static func decode<T: Decodable & Sendable>(_ type: T.Type, from data: Data) -> ClaudeResult<T> {
        guard let reply = try? JSONDecoder().decode(ClaudeReply.self, from: data) else { return .onDevice(.unreadable) }
        if reply.stop_reason == "refusal" { return .onDevice(.refused) }
        guard reply.stop_reason == "end_turn",
              let text = reply.content.first(where: { $0.type == "text" })?.text,
              let value = try? JSONDecoder().decode(T.self, from: Data(text.utf8)) else { return .onDevice(.unreadable) }
        return .answer(value)
    }

    /// "Test key": the smallest job there is.
    struct OK: Decodable, Sendable { let ok: Bool }

    public func test() async -> ClaudeResult<Bool> {
        let schema = Data(#"{"type":"object","properties":{"ok":{"type":"boolean"}},"required":["ok"],"additionalProperties":false}"#.utf8)
        switch await run(OK.self, system: "Answer with ok set to true.", text: "Is this key working?", schema: schema, effort: .low) {
        case .answer(let a): return .answer(a.ok)
        case .onDevice(let p): return .onDevice(p)
        }
    }
}

/// The parts of a Messages reply Mira reads.
struct ClaudeReply: Decodable {
    struct Block: Decodable { let type: String; let text: String? }
    let stop_reason: String?
    let content: [Block]
}

/// Her key, whether she uses it, and the last problem worth showing (a key Anthropic turned down).
@MainActor
@Observable
public final class ClaudeAccount {
    let store: SecretStore
    let session: URLSession
    let defaults: UserDefaults
    /// Bumped when the key or its problem changes, so Settings reads again.
    public private(set) var revision = 0

    let retryAfter: Duration

    public init(store: SecretStore = KeychainSecret(), session: URLSession = .shared, defaults: UserDefaults = .standard,
                retryAfter: Duration = .seconds(2)) {
        self.store = store
        self.session = session
        self.defaults = defaults
        self.retryAfter = retryAfter
    }

    /// The helper for Ask, parsing, grouping and the Noticed and Plan my day sentences, only
    /// while her key is on, saved, and not turned down by Anthropic. Nil means "on this device".
    /// The privacy switches (Settings › What Ask may read) travel with it.
    public func helper(enabled: Bool, readsNotes: Bool, readsPeople: Bool) -> ClaudeHelper? {
        guard enabled, !rejected, let c = client() else { return nil }
        return ClaudeHelper(client: c, readsNotes: readsNotes, readsPeople: readsPeople) { [weak self] problem in
            Task { @MainActor in self?.note(problem) }
        }
    }

    /// The key, read from the Keychain once and kept in memory until it is saved or removed, so
    /// Settings doesn't read the Keychain on every redraw. Never logged or shown.
    @ObservationIgnored private var cachedKey: String??

    private var key: String? {
        if let cachedKey { return cachedKey }
        let k = store.read()
        cachedKey = .some(k)
        return k
    }

    public var hasKey: Bool { _ = revision; return key != nil }

    /// The key's last four characters, so she can tell which key is saved.
    public var keyEnding: String? { _ = revision; return key.map { String($0.suffix(4)) } }

    /// Set when Anthropic turned the key down; cleared by a new key or a working test.
    public var rejected: Bool {
        get { _ = revision; return defaults.bool(forKey: "MiraClaudeKeyRejected") }
        set { defaults.set(newValue, forKey: "MiraClaudeKeyRejected"); revision += 1 }
    }

    /// A key looks like one when it starts as Anthropic's keys do and has no spaces.
    public static func looksLikeKey(_ s: String) -> Bool {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.hasPrefix("sk-ant-") && t.count > 20 && !t.contains(where: \.isWhitespace)
    }

    @discardableResult
    public func save(_ key: String) -> Bool {
        let t = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.looksLikeKey(t), store.write(t) else { return false }
        cachedKey = .some(t)
        rejected = false
        return true
    }

    public func remove() {
        store.delete()
        cachedKey = .some(nil)
        rejected = false
    }

    /// A client for her key, or nil when there's none.
    public func client() -> ClaudeClient? {
        key.map { ClaudeClient(key: $0, session: session, retryAfter: retryAfter) }
    }

    public func test() async -> ClaudeResult<Bool> {
        guard let c = client() else { return .onDevice(.noKey) }
        let r = await c.test()
        note(r)
        return r
    }

    /// Runs a job when she has turned her key on; any problem means the device answers instead.
    public func run<T: Decodable & Sendable>(_ type: T.Type, enabled: Bool, system: String, text: String,
                                             schema: Data, effort: ClaudeEffort) async -> ClaudeResult<T> {
        guard enabled, !rejected, let c = client() else { return .onDevice(.noKey) }
        let r = await c.run(type, system: system, text: text, schema: schema, effort: effort)
        note(r)
        return r
    }

    private func note<T>(_ r: ClaudeResult<T>) {
        switch r {
        case .onDevice(let p): note(p)
        case .answer: note(nil)
        }
    }

    /// A 401 is shown in Settings › AI; an answer clears it. Everything else stays quiet.
    func note(_ problem: ClaudeProblem?) {
        switch problem {
        case .badKey?: rejected = true
        case nil: if rejected { rejected = false }
        default: break
        }
    }
}
