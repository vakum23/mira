#if canImport(SwiftData)
import Foundation
import Testing
import MiraCore
import MiraParse
@testable import MiraDomain
@testable import MiraServices
import MiraPreviewData

/// The "Your own Claude key" switch routes each job to Claude, and every problem falls back to
/// the device. In the same serialized suite as the key tests, since both share the stubbed
/// network. No real calls are made.
private func cloudReply(_ json: String, stop: String = "end_turn") -> String {
    let text = String(data: try! JSONEncoder().encode(json), encoding: .utf8)!
    return #"{"id":"msg_1","type":"message","role":"assistant","content":[{"type":"text","text":\#(text)}],"stop_reason":"\#(stop)","stop_details":null}"#
}

/// Marks what it touched, so a test can tell the device answered.
private struct DeviceRefiner: LineRefiner {
    var isAvailable: Bool { true }
    func refine(_ line: ParsedLine, context: ParseContext) async -> ParsedLine {
        var l = line
        l.topic = "device"
        l.needsModel = false
        return l
    }
    func guessWhen(_ line: String, context: ParseContext) async -> String { "tomorrow" }
}

extension ClaudeKeyTests {
    func account(rejected: Bool = false) -> ClaudeAccount {
        let a = ClaudeAccount(store: MemorySecret("sk-ant-api03-test-not-a-real-key-0000"), session: StubProtocol.session,
                              defaults: UserDefaults(suiteName: "claude-routing-\(UUID())")!, retryAfter: .milliseconds(1))
        if rejected { a.rejected = true }
        return a
    }

    func helper(readsPeople: Bool = true) throws -> ClaudeHelper {
        try #require(account().helper(enabled: true, readsNotes: true, readsPeople: readsPeople))
    }

    func body(_ i: Int = 0) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: StubProtocol.bodies[i]) as? [String: Any])
    }

    func effort(_ b: [String: Any]) -> String? { (b["output_config"] as? [String: Any])?["effort"] as? String }

    // MARK: The switch

    @Test func keyOffMeansNoHelperAndNoNetwork() async {
        StubProtocol.reset([(200, cloudReply(#"{"text":"x"}"#))])
        let a = account()
        #expect(a.helper(enabled: false, readsNotes: true, readsPeople: true) == nil)
        #expect(account(rejected: true).helper(enabled: true, readsNotes: true, readsPeople: true) == nil)
        let noKey = ClaudeAccount(store: MemorySecret(), session: StubProtocol.session, defaults: UserDefaults(suiteName: "nokey-\(UUID())")!)
        #expect(noKey.helper(enabled: true, readsNotes: true, readsPeople: true) == nil)
        // Ask with the key off: the device words it, nothing is sent.
        let answer = AskAnswer(text: "One thing today:\n• 9:00 AM: dentist", citations: [], action: nil, facts: ["9:00 AM: dentist"])
        let w = await AskWording.text(for: answer, question: "what's on today?", cloud: nil, onDevice: { _, _ in "device words" })
        #expect(w == "device words")
        #expect(StubProtocol.sent.isEmpty)
    }

    // MARK: Parsing, grouping and the date-fill: effort low, JSON schema

    @Test func theParseFallbackGoesToClaude() async throws {
        StubProtocol.reset([(200, cloudReply(#"{"kind":"note","project":"social club","certainty":90}"#))])
        let refiner = CloudRefiner(cloud: try helper(), fallback: DeviceRefiner())
        let ctx = ParseContext(pageDay: PreviewWorld.today, people: ["Zoya"], projects: ["social club"])
        var line = RuleParser.parse("venue ideas for the social club", context: ctx)
        line.needsModel = true
        let out = await refiner.refine(line, context: ctx)
        #expect(out.kind == .note)
        #expect(out.project == "social club")
        #expect(out.topic != "device")
        let b = try body()
        #expect(effort(b) == "low")
        #expect(((b["output_config"] as? [String: Any])?["format"] as? [String: Any])?["type"] as? String == "json_schema")
        #expect((b["messages"] as? [[String: Any]])?.first?["content"] as? String == "Projects: social club\nPeople: Zoya\nLine: venue ideas for the social club")
    }

    @Test func peopleStayOutWhenAskMayNotReadThem() async throws {
        StubProtocol.reset([(200, cloudReply(#"{"kind":"task","project":"","certainty":80}"#))])
        let h = try helper(readsPeople: false)
        _ = await h.guessLine("call Zoya", projects: [], people: ["Zoya"])
        let text = try #require((try body()["messages"] as? [[String: Any]])?.first?["content"] as? String)
        #expect(!text.contains("People:"))
    }

    @Test func everyProblemFallsBackToTheDevice() async throws {
        let ctx = ParseContext(pageDay: PreviewWorld.today)
        var line = RuleParser.parse("pricing??", context: ctx)
        line.needsModel = true
        let cases: [([(Int, String)], Bool)] = [
            ([(401, "{}")], false),
            ([(429, "{}"), (429, "{}")], false),
            ([(529, "{}"), (529, "{}")], false),
            ([(200, cloudReply("", stop: "refusal"))], false),
            ([(200, cloudReply("not json"))], false),
            ([], true),
        ]
        for (replies, offline) in cases {
            StubProtocol.reset(replies, offline: offline)
            let refiner = CloudRefiner(cloud: try helper(), fallback: DeviceRefiner())
            let out = await refiner.refine(line, context: ctx)
            #expect(out.topic == "device", "replies \(replies.map(\.0)) offline \(offline)")
            #expect(await refiner.guessWhen("dinner next week", context: ctx) == "tomorrow")
        }
    }

    @Test func a401IsShownInSettings() async throws {
        let a = account()
        let h = try #require(a.helper(enabled: true, readsNotes: true, readsPeople: true))
        StubProtocol.reset([(401, "{}")])
        #expect(await h.sameThought("buy milk and", "eggs") == nil)
        // The report hops to the main actor.
        for _ in 0..<20 where !a.rejected { await Task.yield() }
        #expect(a.rejected)
        #expect(a.helper(enabled: true, readsNotes: true, readsPeople: true) == nil)
    }

    @Test func groupingAndTheDateFillGoToClaude() async throws {
        StubProtocol.reset([(200, cloudReply(#"{"sameThought":true}"#))])
        let h = try helper()
        #expect(await h.sameThought("pick up the cake from", "the bakery on main") == true)
        #expect(effort(try body()) == "low")

        // The date-fill: Claude's words are read by the rules, against the page's day.
        StubProtocol.reset([(200, cloudReply(#"{"when":"tomorrow"}"#))])
        let ctx = ParseContext(pageDay: PreviewWorld.today)
        let pipeline = ParsePipeline(refiner: CloudRefiner(cloud: try helper(), fallback: RulesOnlyRefiner()))
        let line = RuleParser.parse("cake before the party", context: ctx)
        #expect(line.day == nil)
        let filled = await pipeline.fillDates([line], context: ctx)
        #expect(filled[0].day == PreviewWorld.today.adding(days: 1))
        #expect(effort(try body()) == "low")
        #expect(pipeline.timeBox == .seconds(20))
    }

    // MARK: Ask (effort medium) and the sentences

    @Test func askIsWordedByClaudeFromTheFactsOnly() async throws {
        let answer = AskAnswer(text: "2 things today:\n• 9:00 AM: dentist\n• call mum", citations: [], action: nil,
                               facts: ["9:00 AM: dentist", "call mum"])
        StubProtocol.reset([(200, cloudReply(#"{"text":"You have the dentist at 9:00 AM, then call mum."}"#))])
        let w = await AskWording.text(for: answer, question: "what's left today?", cloud: try helper(), onDevice: { _, _ in "device" })
        #expect(w == "You have the dentist at 9:00 AM, then call mum.")
        #expect(effort(try body()) == "medium")

        // A number Mira didn't give: thrown away, the device words it instead.
        StubProtocol.reset([(200, cloudReply(#"{"text":"You have 3 things, the dentist at 9:00 AM."}"#))])
        let made = await AskWording.text(for: answer, question: "what's left today?", cloud: try helper(), onDevice: { _, _ in "device" })
        #expect(made == "device")

        // Offline: the device.
        StubProtocol.reset([], offline: true)
        #expect(await AskWording.text(for: answer, question: "q", cloud: try helper(), onDevice: { _, _ in "device" }) == "device")

        // A change is never worded: it stays a confirm card, and nothing is sent.
        StubProtocol.reset([(200, cloudReply(#"{"text":"x"}"#))])
        let change = AskAnswer(text: "Move it?", citations: [], action: .add(text: "x"), facts: ["x"])
        #expect(await AskWording.text(for: change, question: "q", cloud: try helper(), onDevice: { _, _ in "device" }) == nil)
        #expect(StubProtocol.sent.isEmpty)
    }

    @Test func noticedAndPlanMyDaySentencesKeepMirasNumbers() async throws {
        StubProtocol.reset([(200, cloudReply(#"{"text":"You read on 5 of the last 7 days."}"#))])
        #expect(await CloudSentence.noticed("Reading 5 of the last 7 days.", cloud: try helper()) == "You read on 5 of the last 7 days.")
        StubProtocol.reset([(200, cloudReply(#"{"text":"You read on 6 days."}"#))])
        #expect(await CloudSentence.noticed("Reading 5 of the last 7 days.", cloud: try helper()) == nil)
        #expect(await CloudSentence.noticed("Reading 5 of the last 7 days.", cloud: nil) == nil)

        StubProtocol.reset([(200, cloudReply(#"{"text":"Today holds 9 things with room for about 5, so start with the passport."}"#))])
        let lead = await CloudSentence.planMyDay(open: 9, room: 5, first: ["renew passport", "call mum", "venues"], cloud: try helper())
        #expect(lead?.contains("9 things") == true)
        StubProtocol.reset([(529, "{}"), (529, "{}")])
        #expect(await CloudSentence.planMyDay(open: 9, room: 5, first: ["a"], cloud: try helper()) == nil)
    }

    // MARK: Catalogue problems (library review, architect #10)

    @Test func aCatalogueSaysWhichProblemItHad() async {
        let catalogues = Catalogues(session: StubProtocol.session, tmdbKey: "")
        StubProtocol.reset([], offline: true)
        #expect(await catalogues.find("wrinkle in time", in: .openLibrary, type: .book).problem == .offline)
        StubProtocol.reset([(401, "{}")])
        #expect(await catalogues.find("wrinkle in time", in: .openLibrary, type: .book).problem == .notSetUp)
        StubProtocol.reset([(429, "{}")])
        #expect(await catalogues.find("wrinkle in time", in: .openLibrary, type: .book).problem == .busy)
        StubProtocol.reset([(200, #"{"docs":[]}"#)])
        #expect(await catalogues.find("wrinkle in time", in: .openLibrary, type: .book).problem == nil)
        #expect(Catalogues.say(.offline, .openLibrary) == "Can't reach Open Library right now. Add it as your own.")
        #expect(!Catalogues.say(.notSetUp, .tmdb).lowercased().contains("key"))
    }

    @Test func aCatalogueMatchIsAddedWithEverythingItHas() async throws {
        StubProtocol.reset([])
        let container = PreviewWorld.makeContainer()
        let commands = PreviewWorld.commands(container.mainContext)
        let (c, _) = try commands.addCollection(title: "Quokka films", source: .tmdb, type: .film)
        let pick = ThingPick(title: "Paterson", creator: "Jim Jarmusch", type: .film, sourceID: "tmdb:movie:1",
                             runtime: 118, link: "https://example.com/p", year: 2016)
        let (i, _) = try commands.addItem(from: pick, to: c)
        #expect(i.year == 2016 && i.runtime == 118 && i.sourceID == "tmdb:movie:1" && i.link == "https://example.com/p")
        #expect(i.itemType == .film)
    }
}
#endif
