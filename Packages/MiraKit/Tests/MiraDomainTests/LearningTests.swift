#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraParse
import MiraPreviewData

/// Filing that learns, reading a page as a whole, and "Mira did".
@MainActor
@Suite("Filing that learns")
struct LearningTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func file(_ lines: [String]) -> (Page, FileSummary, Undo) {
        let page = Page(day: today)
        context.insert(page)
        let q = queries
        let people = (try? context.fetch(FetchDescriptor<Person>()))?.map(\.name) ?? []
        let ctx = ParseContext(pageDay: today, people: people, projects: q.projects().map(\.title), habits: q.habits().map(\.title))
        let (summary, undo) = commands.file(lines.map { LineToFile(parsed: RuleParser.parse($0, context: ctx)) }, on: page)
        return (page, summary, undo)
    }

    func entry(_ title: String) -> Entry? {
        (try? context.fetch(FetchDescriptor<Entry>()))?.first { $0.title.lowercased() == title.lowercased() && $0.deletedAt == nil }
    }

    @Test func lineWordsKeepTheThingAndDropTheDay() {
        #expect(LineWords.of("Call the vet today at 3pm") == ["call", "vet"])
        #expect(LineWords.of("call vet tomorrow") == ["call", "vet"])
        #expect(LineWords.of("Mom's birthday gift") == ["mom", "birthday", "gift"])
        #expect(LineWords.fit(rule: ["call", "vet"], line: ["call", "vet", "about", "shots"]) == 1)
        #expect(LineWords.fit(rule: ["call", "vet"], line: ["call", "mom"]) == 0)
        #expect(LineWords.fit(rule: ["pick", "dry", "cleaning"], line: ["dry", "cleaning", "pickup"]) > 0)
        #expect(LineWords.fit(rule: [], line: ["x"]) == 0)
    }

    @Test func aCorrectionFilesTheNextLineLikeIt() throws {
        _ = file(["buy oat milk"])
        let first = try #require(entry("buy oat milk"))
        #expect(first.kind == .task)
        let trip = try #require(queries.projects().first { $0.title == "Puerto Rico trip" })
        var d = EntryDraft(first)
        d.project = trip
        let saved = try commands.save(first, draft: d)
        #expect(queries.filingRules().count == 1)

        _ = file(["buy oat milk friday"])
        let second = try #require((try? context.fetch(FetchDescriptor<Entry>()))?.first {
            $0.title.lowercased().hasPrefix("buy oat milk") && $0 !== first && $0.deletedAt == nil })
        #expect(second.project?.title == "Puerto Rico trip")
        let did = try #require(queries.miraDid().first { $0.targetID == second.id })
        #expect(did.why == "Like “buy oat milk” before")
        #expect(did.what.contains("in Puerto Rico trip"))

        // Undoing the correction forgets it too.
        try saved.revert()
        #expect(queries.filingRules().isEmpty)
        #expect(first.project == nil)
    }

    @Test func retypingDoesNotTeachButNotATaskDoes() throws {
        _ = file(["club zine layout"])
        let e = try #require(entry("club zine layout"))
        let line = try #require(e.sourceLine)
        _ = try commands.refile(line, as: .note)
        let rule = try #require(queries.filingRules().first)
        #expect(rule.kindRaw == EntryKind.note.rawValue)
        _ = file(["club zine layout ideas"])
        #expect(entry("club zine layout ideas")?.kind == .note)
    }

    @Test func aHeadingPutsTheLinesUnderItInItsProject() throws {
        let sample = queries.miraDid().count
        let (page, summary, undo) = file(["Puerto Rico trip", "book the airport shuttle", "pack sunscreen"])
        #expect(queries.miraDid().count == sample + 2)
        #expect(summary.filed == 2)
        #expect(entry("book the airport shuttle")?.project?.title == "Puerto Rico trip")
        #expect(entry("pack sunscreen")?.project?.title == "Puerto Rico trip")
        #expect(page.shownLines.first?.mark == "heading · Puerto Rico trip")
        #expect(queries.miraDid().contains { $0.why == "It was under “Puerto Rico trip” on the page" })
        // One Undo takes back the parse and its "Mira did" lines.
        try undo.revert()
        #expect(entry("pack sunscreen") == nil)
        #expect(queries.miraDid().count == sample)
    }

    @Test func linesUnderACollectionHeadingJoinIt() throws {
        let books = try #require(queries.collections().first { $0.title == "Books" })
        let before = queries.items(in: books).count
        _ = file(["Books:", "Piranesi", "The Overstory"])
        #expect(queries.items(in: books).count == before + 2)
        #expect(entry("piranesi") == nil)
        let added = try #require(queries.miraDid().first { $0.what == "Added “Piranesi” to Books" })
        let undo = commands.takeBack(added)
        #expect(queries.items(in: books).count == before + 1)
        try undo.revert()
        #expect(queries.items(in: books).count == before + 2)
    }

    @Test func startedMarksTheThingStartedAndCanBeTakenBack() throws {
        let item = try #require((try? context.fetch(FetchDescriptor<CollectionItem>()))?.first { $0.title == "Ember Year" })
        let tags = item.tags
        _ = file(["started ember year"])
        #expect(item.isStarted)
        #expect(item.startedAt != nil)
        let did = try #require(queries.miraDid().first { $0.targetID == item.id })
        #expect(did.what == "Marked Ember Year started")
        let undo = commands.takeBack(did)
        #expect(item.tags == tags)
        #expect(item.startedAt == nil)
        #expect(queries.miraDid().allSatisfy { $0.id != did.id })
        try undo.revert()
        #expect(item.isStarted)
    }

    @Test func takingBackAFiledLineRemovesItAndKeepsTheInk() throws {
        _ = file(["call the vet friday at 10am"])
        let e = try #require(entry("call the vet"))
        let did = try #require(queries.miraDid().first { $0.targetID == e.id })
        #expect(did.why.hasPrefix("You wrote "))
        let undo = commands.takeBack(did)
        #expect(e.deletedAt != nil)
        #expect(e.sourceLine?.mark == "")
        try undo.revert()
        #expect(e.deletedAt == nil)
        #expect(e.sourceLine?.mark.isEmpty == false)
    }
}
#endif

#if canImport(SwiftData)
@MainActor
@Suite("Mira noticed on the sample day")
struct NoticedSampleTests {
    let container = PreviewWorld.makeContainer()

    @Test func theSampleWeekOfWaterIsNoticedFromItsLogs() {
        let q = Queries(container.mainContext)
        let input = q.noticingInput(today: PreviewWorld.today)
        let water = input.goals.first { $0.name == "water" }
        #expect(water?.lastDays == [8, 9, 5, 8, 8, 10, 6])
        #expect(!input.goals.contains { $0.name == "reading" })   // a book's pages aren't a daily goal
        #expect(q.noticed(today: PreviewWorld.today, off: [.streak, .finished, .sleepMood])?.text
                == "Water: goal met 5 of the last 7 days.")
        #expect(q.noticed(today: PreviewWorld.today, off: Set(Noticing.Kind.allCases)) == nil)
    }
}
#endif
