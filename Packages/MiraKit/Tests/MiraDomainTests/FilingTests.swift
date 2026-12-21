#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraParse
import MiraPreviewData

/// Parse a page end to end, with rules only, against the Dec 17 world.
@MainActor
@Suite("Filing a parse")
struct FilingTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today

    func parseContext() -> ParseContext {
        let q = Queries(context)
        let people = (try? context.fetch(FetchDescriptor<Person>()))?.map(\.name) ?? []
        return ParseContext(pageDay: today, people: people, projects: q.projects().map(\.title),
                            habits: q.habits().map(\.title))
    }

    func file(_ lines: [String], legibility: Double = 1) -> (Page, FileSummary, Undo) {
        let page = Page(day: today)
        context.insert(page)
        let ctx = parseContext()
        let toFile = lines.map { LineToFile(parsed: RuleParser.parse($0, context: ctx), legibility: legibility) }
        let commands = PreviewWorld.commands(context)
        let (summary, undo) = commands.file(toFile, on: page)
        return (page, summary, undo)
    }

    /// Dec 18: erased writing kept showing in "From your page". Erasing hides the line's words
    /// everywhere (the filed item stays); bringing the ink back with Undo shows them again.
    /// Ink erased before Mira marked erasing (an older build) is caught when Mira opens.
    @Test func linesErasedEarlierAreCaughtAtLaunch() throws {
        let page = Page(day: today)
        context.insert(page)
        let ctx = parseContext()
        let call = LineBounds(x: 100, y: 200, width: 300, height: 40)
        let shoes = LineBounds(x: 100, y: 260, width: 280, height: 40)
        let commands = PreviewWorld.commands(context)
        _ = commands.file([
            LineToFile(parsed: RuleParser.parse("call the vet friday at 10am", context: ctx), bounds: call),
            LineToFile(parsed: RuleParser.parse("idea: club zine", context: ctx), bounds: shoes),
        ], on: page)
        // The old build saved the ink without checking the lines.
        page.drawing = Data([9])
        #expect(page.shownLines.count == 2)
        let changed = commands.markErasedOnAllPages { _ in [shoes] }
        #expect(changed == 1)
        #expect(page.shownLines.map(\.text) == ["idea: club zine"])
        // A second launch changes nothing.
        #expect(commands.markErasedOnAllPages { _ in [shoes] } == 0)
    }

    @Test func erasedWritingStopsShowingAndUndoBringsItBack() throws {
        let page = Page(day: today)
        context.insert(page)
        let ctx = parseContext()
        let call = LineBounds(x: 100, y: 200, width: 300, height: 40)
        let shoes = LineBounds(x: 100, y: 260, width: 280, height: 40)
        let commands = PreviewWorld.commands(context)
        _ = commands.file([
            LineToFile(parsed: RuleParser.parse("call the vet friday at 10am", context: ctx), bounds: call),
            LineToFile(parsed: RuleParser.parse("idea: club zine", context: ctx), bounds: shoes),
        ], on: page)
        let q = Queries(context)
        #expect(page.shownLines.count == 2)
        #expect(q.pageLines(matching: "call the vet").contains { $0.page === page })

        // The first line's ink is erased: only the second line's strokes are left.
        commands.setDrawing(Data([1]), on: page, strokes: [shoes])
        let vet = try #require(page.lines?.first { $0.text.contains("vet") })
        #expect(vet.isErased)
        #expect(vet.shownText == nil)
        #expect(vet.marginNote == nil)
        #expect(page.shownLines.map(\.text) == ["idea: club zine"])
        #expect(!q.pageLines(matching: "call the vet").contains { $0.page === page })
        #expect(!q.pages(matching: "call the vet").contains { $0 === page })
        #expect(!q.recentFilings(since: today).contains { $0.text.contains("vet") })
        // The filed item stays.
        #expect(vet.entry?.deletedAt == nil)

        // Undo in the canvas brings the strokes back.
        commands.setDrawing(Data([2]), on: page, strokes: [call, shoes])
        #expect(!vet.isErased)
        #expect(vet.shownText == "call the vet friday at 10am")
        #expect(page.shownLines.count == 2)

        // Everything erased: a blank page to search and thumbnails.
        commands.setDrawing(Data([3]), on: page, strokes: [])
        #expect(page.shownLines.isEmpty)
        #expect(!q.pages(matching: "club zine").contains { $0 === page })
    }

    @Test func filesConfidentLinesAndSendsTheRestToInbox() {
        let inboxBefore = Queries(context).inbox().count
        let (page, summary, _) = file([
            "pick up dry cleaning!!",
            "call the vet friday at 10am",
            "wedding shoes??",
            "idea: club zine",
        ])
        #expect(summary.filed == 3)
        #expect(summary.inInbox == 1)
        #expect(summary.label == "Filed 3 · 1 in Inbox")
        #expect(Queries(context).inbox().count == inboxBefore + 1)
        #expect(page.parsedAt != nil)
        #expect((page.lines ?? []).count == 4)
        let friday = today.adding(days: 1)
        #expect(Queries(context).items(on: friday).contains { $0.title == "call the vet" && $0.startMinute == 600 })
        #expect(Queries(context).items(on: today).contains { $0.title == "pick up dry cleaning" })
    }

    @Test func oneUndoRemovesTheWholeParse() throws {
        let (page, _, undo) = file(["pick up dry cleaning!!", "feeling calm today", "wedding shoes??"])
        try undo.revert()
        #expect((page.lines ?? []).isEmpty)
        #expect(page.parsedAt == nil)
        #expect(!Queries(context).items(on: today).contains { $0.title == "pick up dry cleaning" })
    }

    @Test func parsingAgainSkipsLinesAlreadyFiled() {
        let (page, _, _) = file(["pick up dry cleaning!!"])
        let ctx = parseContext()
        let again = [LineToFile(parsed: RuleParser.parse("pick up dry cleaning!!", context: ctx)),
                     LineToFile(parsed: RuleParser.parse("buy stamps", context: ctx))]
        let (summary, _) = PreviewWorld.commands(context).file(again, on: page)
        #expect(summary.skipped == 1)
        #expect(summary.filed == 1)
    }

    @Test func illegibleLinesWaitInInbox() {
        let (_, summary, _) = file(["xqz lrmn"], legibility: 0.2)
        #expect(summary.inInbox == 1)
        #expect(Queries(context).inbox().contains { $0.suggestion == "illegible" })
    }

    @Test func habitAndMoodLinesLogThem() {
        let spanish = Queries(context).habits().first { $0.title == "spanish lesson" }!
        let (page, _, _) = file(["spanish ✓", "feeling hopeful"])
        #expect(Queries(context).stats(for: spanish, today: today).isDoneToday)
        let mood = Queries(context).trackers().first { $0.kind == .mood }!
        #expect(mood.latest(on: today)?.label == "hopeful")
        #expect((page.lines ?? []).contains { $0.mark == "habit · day 17" })
    }

    @Test func typingOutAnIllegibleLineFilesItAndUndoPutsItBack() throws {
        let (_, summary, _) = file(["~~ scrawl ~~"], legibility: 0.1)
        #expect(summary.inInbox == 1)
        let entry = try #require(Queries(context).inbox().first { $0.suggestion == "illegible" })
        let commands = PreviewWorld.commands(context)
        let undo = try commands.retype(entry, as: "call the vet friday at 10am")
        #expect(entry.state == .filed)
        #expect(entry.title.lowercased().contains("vet"))
        #expect(entry.day == today.adding(days: 1))
        #expect(entry.startMinute == 600)
        try undo.revert()
        #expect(entry.state == .inbox)
        #expect(entry.suggestion == "illegible")
        #expect(entry.day == nil)
    }

    @Test func typingNothingIsRefused() throws {
        _ = file(["~~ scrawl ~~"], legibility: 0.1)
        let entry = try #require(Queries(context).inbox().first { $0.suggestion == "illegible" })
        #expect(throws: DomainError.emptyTitle) {
            try PreviewWorld.commands(context).retype(entry, as: "   ")
        }
    }

    @Test func searchCardsReadPagesAndLatest() {
        let q = Queries(context)
        let hits = q.pageLines(matching: "venue")
        #expect(!hits.isEmpty)
        #expect(hits.allSatisfy { $0.text.lowercased().contains("venue") })
        #expect(q.pageLines(matching: "  ").isEmpty)
        let latest = q.latest(3)
        #expect(latest.count == 3)
        #expect(latest.allSatisfy { $0.state == .filed && $0.deletedAt == nil })
        #expect(zip(latest, latest.dropFirst()).allSatisfy { $0.createdAt >= $1.createdAt })
    }

    @Test func recentFilingsListWhatParseFiled() {
        let (page, _, _) = file(["call the vet friday at 10am"])
        page.parsedAt = Date()
        let filed = Queries(context).recentFilings(since: today)
        // The clean filed title, not the whole line with its date words (final recheck F5).
        #expect(filed.contains { $0.text == "call the vet" && !$0.filedTo.isEmpty })
        #expect(!filed.contains { $0.text == "call the vet friday at 10am" })
    }

    @Test func spokenLinesFileOrWaitInInbox() throws {
        let q = Queries(context)
        let inboxBefore = q.inbox().count
        let todayBefore = q.items(on: today).count
        let ctx = parseContext()
        let commands = PreviewWorld.commands(context)
        let said = VoiceSplitter.lines("pick up cat food on the walk, and call mom friday at 6pm")
        #expect(said == ["pick up cat food on the walk", "call mom friday at 6pm"])
        let (summary, undo) = commands.fileCaptured(said.map { RuleParser.parse($0, context: ctx) })
        #expect(summary.filed + summary.inInbox == 2)
        #expect(q.inbox().count - inboxBefore == summary.inInbox)
        #expect(summary.filed >= 1)
        try undo.revert()
        #expect(q.inbox().count == inboxBefore)
        #expect(q.items(on: today).count == todayBefore)
    }

}
#endif
