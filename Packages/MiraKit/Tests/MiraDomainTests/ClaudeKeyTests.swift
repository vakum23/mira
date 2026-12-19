import Foundation
import Testing
@testable import MiraServices

/// Answers every request with the next canned reply, and keeps what was sent. No real calls.
final class StubProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var replies: [(status: Int, body: String)] = []
    nonisolated(unsafe) static var offline = false
    nonisolated(unsafe) static var sent: [URLRequest] = []
    nonisolated(unsafe) static var bodies: [Data] = []

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.sent.append(request)
        if let stream = request.httpBodyStream {
            stream.open()
            var data = Data()
            var buf = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable { let n = stream.read(&buf, maxLength: buf.count); if n <= 0 { break }; data.append(buf, count: n) }
            stream.close()
            Self.bodies.append(data)
        } else {
            Self.bodies.append(request.httpBody ?? Data())
        }
        if Self.offline {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let r: (status: Int, body: String) = Self.replies.isEmpty ? (500, "{}") : Self.replies.removeFirst()
        let resp = HTTPURLResponse(url: request.url!, statusCode: r.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(r.body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    static func reset(_ replies: [(Int, String)], offline: Bool = false) {
        self.replies = replies.map { (status: $0.0, body: $0.1) }
        self.offline = offline
        sent = []
        bodies = []
    }

    static var session: URLSession {
        let c = URLSessionConfiguration.ephemeral
        c.protocolClasses = [StubProtocol.self]
        return URLSession(configuration: c)
    }
}

struct Parsed: Decodable, Sendable, Equatable { let title: String }

private let schema = Data(#"{"type":"object","properties":{"title":{"type":"string"}},"required":["title"],"additionalProperties":false}"#.utf8)

private func reply(_ json: String, stop: String = "end_turn") -> String {
    let text = String(data: try! JSONEncoder().encode(json), encoding: .utf8)!
    return #"{"id":"msg_1","type":"message","role":"assistant","content":[{"type":"text","text":\#(text)}],"stop_reason":"\#(stop)","stop_details":null}"#
}

@MainActor
@Suite("Your Claude key", .serialized)
struct ClaudeKeyTests {
    let key = "sk-ant-api03-test-not-a-real-key-0000"

    func client() -> ClaudeClient { ClaudeClient(key: key, session: StubProtocol.session, retryAfter: .milliseconds(1)) }

    @Test func theRequestFollowsTheSpec() throws {
        let r = client().request(system: "You parse lines.", text: "call the vet", schema: schema, effort: .low)
        #expect(r.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(r.httpMethod == "POST")
        #expect(r.value(forHTTPHeaderField: "x-api-key") == key)
        #expect(r.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
        #expect(r.value(forHTTPHeaderField: "content-type") == "application/json")
        #expect(r.value(forHTTPHeaderField: "anthropic-beta") == "server-side-fallback-2026-07-01")
        let body = try #require(JSONSerialization.jsonObject(with: r.httpBody!) as? [String: Any])
        #expect(body["model"] as? String == "claude-opus-5-5")
        #expect(body["max_tokens"] as? Int == 4000)
        #expect(body["fallbacks"] as? String == "default")
        #expect(body["thinking"] == nil)
        #expect(body["temperature"] == nil)
        let messages = try #require(body["messages"] as? [[String: Any]])
        // No prefill: the last message is hers.
        #expect(messages.count == 1 && messages[0]["role"] as? String == "user")
        let output = try #require(body["output_config"] as? [String: Any])
        #expect(output["effort"] as? String == "low")
        let format = try #require(output["format"] as? [String: Any])
        #expect(format["type"] as? String == "json_schema")
        #expect((format["schema"] as? [String: Any])?["type"] as? String == "object")
        // Ask thinks harder.
        let ask = client().request(system: "", text: "", schema: schema, effort: .medium)
        let askOutput = try #require((JSONSerialization.jsonObject(with: ask.httpBody!) as? [String: Any])?["output_config"] as? [String: Any])
        #expect(askOutput["effort"] as? String == "medium")
    }

    @Test func anAnswerIsRead() async {
        StubProtocol.reset([(200, reply(#"{"title":"call the vet"}"#))])
        let r = await client().run(Parsed.self, system: "s", text: "t", schema: schema, effort: .low)
        #expect(r.value == Parsed(title: "call the vet"))
    }

    @Test func aRefusalGoesBackToTheDevice() async {
        StubProtocol.reset([(200, reply("", stop: "refusal"))])
        let r = await client().run(Parsed.self, system: "s", text: "t", schema: schema, effort: .low)
        guard case .onDevice(.refused) = r else { Issue.record("expected a refusal, got \(r)"); return }
    }

    @Test func aBadKeyIsShownAndStopsUsingIt() async throws {
        let account = ClaudeAccount(store: MemorySecret(key), session: StubProtocol.session, defaults: UserDefaults(suiteName: "claude-test-\(UUID())")!)
        StubProtocol.reset([(401, #"{"type":"error","error":{"type":"authentication_error"}}"#)])
        let r = await account.run(Parsed.self, enabled: true, system: "s", text: "t", schema: schema, effort: .low)
        guard case .onDevice(.badKey) = r else { Issue.record("expected badKey, got \(r)"); return }
        #expect(account.rejected)
        // While it's turned down, nothing more is sent.
        StubProtocol.reset([(200, reply(#"{"title":"x"}"#))])
        _ = await account.run(Parsed.self, enabled: true, system: "s", text: "t", schema: schema, effort: .low)
        #expect(StubProtocol.sent.isEmpty)
        // A new key clears it.
        #expect(account.save("sk-ant-api03-another-test-key-1111"))
        #expect(!account.rejected)
    }

    @Test func busyRetriesOnceThenFallsBack() async {
        StubProtocol.reset([(529, "{}"), (200, reply(#"{"title":"ok"}"#))])
        let once = await client().run(Parsed.self, system: "s", text: "t", schema: schema, effort: .low)
        #expect(once.value == Parsed(title: "ok"))
        #expect(StubProtocol.sent.count == 2)

        StubProtocol.reset([(429, "{}"), (429, "{}"), (200, reply(#"{"title":"never"}"#))])
        let twice = await client().run(Parsed.self, system: "s", text: "t", schema: schema, effort: .low)
        guard case .onDevice(.busy) = twice else { Issue.record("expected busy, got \(twice)"); return }
        #expect(StubProtocol.sent.count == 2)
    }

    /// Audit, Dec 18: a catalogue search offline looked like "no results". (In this suite
    /// because it shares the stubbed network.)
    @Test func anOfflineCatalogueSearchSaysSo() async {
        StubProtocol.reset([], offline: true)
        let catalogues = Catalogues(session: StubProtocol.session, tmdbKey: "")
        let off = await catalogues.lookUp("wrinkle in time", in: .openLibrary, type: .book)
        #expect(off.failed)
        #expect(off.matches.isEmpty)
        StubProtocol.reset([(200, #"{"docs":[]}"#)])
        let none = await catalogues.lookUp("zzqx nothing", in: .openLibrary, type: .book)
        #expect(!none.failed, "No results isn't a failure")
    }

    /// Dec 19: "🧿🎭 Fake Anime Title" searched with its emoji found nothing; the catalogue
    /// gets the words alone.
    @Test func aCatalogueSearchLeavesTheEmojiOut() async throws {
        StubProtocol.reset([(200, #"{"docs":[]}"#)])
        let catalogues = Catalogues(session: StubProtocol.session, tmdbKey: "")
        _ = await catalogues.lookUp("🎓 A Made-Up Novel", in: .openLibrary, type: .book)
        let url = try #require(StubProtocol.sent.last?.url?.absoluteString)
        #expect(url.contains("A%20Made-Up%20Novel") || url.contains("A+Made-Up+Novel"), "\(url)")
        #expect(!url.contains("%F0"), "the emoji went to the catalogue: \(url)")
    }

    @Test func offlineAndOddRepliesFallBackQuietly() async {
        StubProtocol.reset([], offline: true)
        guard case .onDevice(.offline) = await client().run(Parsed.self, system: "s", text: "t", schema: schema, effort: .low) else {
            Issue.record("expected offline"); return
        }
        StubProtocol.reset([(200, reply("not json"))])
        guard case .onDevice(.unreadable) = await client().run(Parsed.self, system: "s", text: "t", schema: schema, effort: .low) else {
            Issue.record("expected unreadable"); return
        }
        StubProtocol.reset([(200, reply(#"{"title":"cut"}"#, stop: "max_tokens"))])
        guard case .onDevice(.unreadable) = await client().run(Parsed.self, system: "s", text: "t", schema: schema, effort: .low) else {
            Issue.record("expected unreadable on a cut-off answer"); return
        }
    }

    @Test func offOrNoKeySendsNothing() async {
        let defaults = UserDefaults(suiteName: "claude-test-\(UUID())")!
        StubProtocol.reset([(200, reply(#"{"title":"x"}"#))])
        let withKey = ClaudeAccount(store: MemorySecret(key), session: StubProtocol.session, defaults: defaults)
        guard case .onDevice(.noKey) = await withKey.run(Parsed.self, enabled: false, system: "s", text: "t", schema: schema, effort: .low) else {
            Issue.record("expected nothing sent while off"); return
        }
        let none = ClaudeAccount(store: MemorySecret(), session: StubProtocol.session, defaults: defaults)
        guard case .onDevice(.noKey) = await none.run(Parsed.self, enabled: true, system: "s", text: "t", schema: schema, effort: .low) else {
            Issue.record("expected noKey"); return
        }
        #expect(StubProtocol.sent.isEmpty)
    }

    @Test func onlyAKeyShapedTextIsSaved() {
        let account = ClaudeAccount(store: MemorySecret(), session: StubProtocol.session, defaults: UserDefaults(suiteName: "claude-test-\(UUID())")!)
        #expect(!account.save(""))
        #expect(!account.save("hello"))
        #expect(!account.save("sk-ant- has spaces in it 1234"))
        #expect(account.save("  \(key)\n"))
        #expect(account.keyEnding == "0000")
        account.remove()
        #expect(!account.hasKey)
    }
}
