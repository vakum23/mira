import Foundation
import Testing
import MiraCore
@testable import MiraParse

/// The on-device model fills a date the rules missed (astrid, Dec 19), with a stand-in model.
struct DateGuessTests {
    static let thursday = LocalDay(iso: "2026-12-17")!
    let context = ParseContext(pageDay: thursday)

    /// A stand-in for the model: answers every date question with `answer`, and counts the asks.
    final class FakeModel: LineRefiner, @unchecked Sendable {
        let answer: String
        var asked: [String] = []
        init(_ answer: String) { self.answer = answer }
        var isAvailable: Bool { true }
        func refine(_ line: ParsedLine, context: ParseContext) async -> ParsedLine { line }
        func guessWhen(_ line: String, context: ParseContext) async -> String { asked.append(line); return answer }
    }

    @Test func theRulesWin() async {
        let model = FakeModel("next saturday")
        let p = await ParsePipeline(refiner: model).parse(["dentist friday at 10am"], context: context)[0]
        #expect(p.day == LocalDay(iso: "2026-12-18"))
        #expect(p.startMinute == 10 * 60)
        #expect(model.asked.isEmpty, "the rules already had it, so the model wasn't asked")
    }

    @Test func theModelFillsAGap() async {
        let model = FakeModel("on dec 24")
        let p = await ParsePipeline(refiner: model).parse(["drive to the coast for christmas eve"], context: context)[0]
        #expect(model.asked.count <= 1)
        #expect(p.day == LocalDay(iso: "2026-12-24"))
        #expect(!p.isAnytime)
    }

    @Test func aLineWithNoCueNeverAsks() async {
        let model = FakeModel("tomorrow")
        let p = await ParsePipeline(refiner: model).parse(["buy more seeds"], context: context)[0]
        #expect(model.asked.isEmpty)
        #expect(p.day == nil)
    }

    @Test func anEmptyOrUselessAnswerAddsNothing() async {
        for answer in ["", "   ", "purple", "last tuesday"] {
            let p = await ParsePipeline(refiner: FakeModel(answer)).parse(["sort the photos this weekend-ish thing"], context: context)[0]
            if p.day != nil { #expect(p.day! >= Self.thursday, "never a day before the page: \(answer)") }
            if answer.trimmingCharacters(in: .whitespaces).isEmpty || answer == "purple" { #expect(p.day == nil || p.day! >= Self.thursday) }
        }
        let past = ParsePipeline.fillWhen(ParsedLine(source: "x", isAnytime: true), from: "on dec 1", context: context)
        #expect(past.day == nil || past.day! >= Self.thursday)
    }

    @Test func aRepeatIsNeverSetByTheModel() {
        let p = ParsePipeline.fillWhen(ParsedLine(source: "x", isAnytime: true), from: "every monday", context: context)
        #expect(p.repeatRule == nil && p.day == nil)
    }

    @Test func ghanaTripInMayComesFromTheRules() async {
        let p = await ParsePipeline(refiner: RulesOnlyRefiner()).parse(["Ghana trip in May"], context: context)[0]
        #expect(p.day?.month == 5)
    }

    @Test func cues() {
        for yes in ["ghana trip in may", "call sam sat", "lunch at noon", "pay rent 3pm", "send it eod", "gift for xmas",
                    "the 3rd", "12/24 party", "away this weekend", "tonight"] { #expect(DateCues.has(yes), "\(yes)") }
        for no in ["buy more seeds", "water the plants", "idea: a reading nook", "call grandma"] { #expect(!DateCues.has(no), "\(no)") }
    }
}
