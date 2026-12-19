#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraParse
import MiraPreviewData

/// The notebook feature review (Design/feature-review/03-notebook.md), domain side.
@MainActor
@Suite("Notebook review")
struct NotebookReviewTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today
    var commands: Commands { PreviewWorld.commands(context) }

    func parseContext() -> ParseContext { PageReader.parseContext(day: today, queries: Queries(context)) }

    /// A page that exists for no other day, so the world's own pages don't get in the way.
    func freshDay() -> LocalDay { today.adding(days: 40) }

    // MARK: Paper (UI 5, architect 5 and 6)

    @Test func todaysPageIsMadeOnHerPaper() {
        let day = freshDay()
        let page = commands.page(for: day, paper: "lined")
        #expect(page.paper == "lined")
        // Asked again, the same page, paper unchanged.
        #expect(commands.page(for: day, paper: "grid") === page)
        #expect(page.paper == "lined")
        let dotted = commands.page(for: day.adding(days: 1), paper: "dot")
        #expect(dotted.paper == "dotted")
    }

    @Test func paperHasOneSpelling() {
        let p = Page(day: freshDay())
        #expect(p.paperID == "dotted")   // the model's default "dot"
        p.paper = "plain"
        #expect(p.paperID == "blank")
        p.paper = "lined"
        #expect(p.paperID == "lined")
    }

    @Test func settingPaperIsACommandWithUndo() throws {
        let page = commands.page(for: freshDay(), paper: "lined")
        let undo = commands.setPaper("dot", on: page)
        #expect(page.paper == "dotted")
        try undo.revert()
        #expect(page.paper == "lined")
    }

    // MARK: Typed lines (UI 2 and 11, architect 7 and 14)

    @Test func theFirstLineTypedOnAnEmptyPageIsItsHeading() throws {
        let page = commands.page(for: freshDay())
        _ = commands.appendLine("club + odds and ends", to: page, headingIfFirst: true)
        #expect(page.heading == "club + odds and ends")
        #expect(page.textLines.isEmpty)
        _ = commands.appendLine("call mom", to: page, headingIfFirst: true)
        #expect(page.textLines.map(\.text) == ["call mom"])
        // Without asking for it (voice, the welcome), a line is a line.
        let other = commands.page(for: freshDay().adding(days: 1))
        _ = commands.appendLine("water the plants", to: other)
        #expect(other.heading == nil)
        #expect(other.textLines.map(\.text) == ["water the plants"])
    }

    @Test func undoingATypedLineTakesOnlyThatLine() throws {
        let page = commands.page(for: freshDay())
        let a = commands.appendLine("buy stamps", to: page)
        _ = commands.appendLine("call mom", to: page)
        try a.revert()
        #expect(page.textLines.map(\.text) == ["call mom"])
        let b = commands.appendLine("call mom", to: page)
        try b.revert()
        #expect(page.textLines.map(\.text) == ["call mom"])
    }

    @Test func undoingTheOnlyLineLeavesThePageAsItWas() throws {
        let page = commands.page(for: freshDay())
        let before = page.updatedAt
        let u = commands.appendLine("buy stamps", to: page)
        #expect(page.hasUnparsedChanges)
        try u.revert()
        #expect(page.textLines.isEmpty)
        #expect(page.updatedAt == before)
        #expect(!page.hasUnparsedChanges)
    }

    @Test func twoTypedLinesWithTheSameWordsAreFiledOnceEach() async {
        let page = commands.page(for: freshDay())
        _ = commands.appendLine("call mom", to: page)
        _ = commands.appendLine("call mom", to: page)
        let ctx = parseContext()
        let lines = PageReader.unread(PageReader.typedLines(page), on: page)
        #expect(lines.count == 2)
        let (summary, _) = commands.file(lines.map { LineToFile(parsed: RuleParser.parse($0.text, context: ctx), typedIndex: $0.typedIndex) }, on: page)
        #expect(summary.filed + summary.inInbox == 2)
        #expect(summary.skipped == 0)
        // Each line has its own capture.
        let first = page.capture(forTextLine: 0), second = page.capture(forTextLine: 1)
        #expect(first != nil && second != nil)
        #expect(first?.id != second?.id)
        // Nothing left to read; a third "call mom" is new.
        #expect(PageReader.unread(PageReader.typedLines(page), on: page).isEmpty)
        _ = commands.appendLine("call mom", to: page)
        #expect(PageReader.unread(PageReader.typedLines(page), on: page).map(\.typedIndex) == [2])
    }

    @Test func aTypedLineIsNotSkippedForMatchingAHandwrittenOne() {
        let page = commands.page(for: freshDay())
        let ctx = parseContext()
        _ = commands.file([LineToFile(parsed: RuleParser.parse("buy milk", context: ctx),
                                      bounds: LineBounds(x: 80, y: 100, width: 200, height: 40))], on: page)
        _ = commands.appendLine("buy milk", to: page)
        #expect(PageReader.unread(PageReader.typedLines(page), on: page).count == 1)
    }

    // MARK: Erasing (architect 1 and 12)

    @Test func newWritingOverAnErasedLineDoesNotBringItBack() {
        let page = commands.page(for: freshDay())
        let ctx = parseContext()
        let spot = LineBounds(x: 100, y: 200, width: 300, height: 40)
        let callMom = [LineBounds(x: 100, y: 204, width: 140, height: 34), LineBounds(x: 250, y: 200, width: 150, height: 38)]
        _ = commands.file([LineToFile(parsed: RuleParser.parse("call mom", context: ctx), bounds: spot)], on: page)
        commands.setDrawing(Data([1]), on: page, strokes: callMom, previous: [])
        let line = page.lines?.first
        #expect(line?.isErased == false)

        // Erased.
        commands.setDrawing(Data([2]), on: page, strokes: [], previous: callMom)
        #expect(line?.isErased == true)

        // "buy milk" written in the same place: the old words stay gone.
        let buyMilk = [LineBounds(x: 102, y: 202, width: 290, height: 36)]
        commands.setDrawing(Data([3]), on: page, strokes: buyMilk, previous: [])
        #expect(line?.isErased == true)
        #expect(page.shownLines.isEmpty)
        // And Parse reads the new writing.
        let read = PageReader.unread([ReadLine(text: "buy milk", bounds: LineBounds(x: 102, y: 202, width: 290, height: 36))], on: page)
        #expect(read.count == 1)
        let (summary, _) = commands.file([LineToFile(parsed: RuleParser.parse("buy milk", context: ctx), bounds: read[0].bounds)], on: page)
        #expect(summary.skipped == 0)

        // Undo in the canvas: the new writing goes and the old strokes come back, and the line with them.
        commands.setDrawing(Data([4]), on: page, strokes: callMom, previous: buyMilk)
        #expect(line?.isErased == false)
    }

    // MARK: Unfiling (architect 11)

    @Test func unfilingDeletesTheLineAndUndoBringsItBack() throws {
        let page = commands.page(for: freshDay())
        page.drawing = Data([1])
        let ctx = parseContext()
        _ = commands.file([LineToFile(parsed: RuleParser.parse("pick up dry cleaning!!", context: ctx),
                                      bounds: LineBounds(x: 80, y: 100, width: 200, height: 40))], on: page)
        let line = try #require(page.lines?.first)
        let entry = try #require(line.entry)
        let id = line.id
        let undo = commands.unfile(line)
        try context.save()
        let all = try context.fetch(FetchDescriptor<CaptureLine>())
        #expect(!all.contains { $0.id == id })
        #expect(!all.contains { $0.page == nil && $0.text == "pick up dry cleaning!!" })
        #expect(entry.deletedAt != nil)
        #expect(page.hasUnparsedChanges)

        try undo.revert()
        let back = try #require(page.lines?.first)
        #expect(back.text == "pick up dry cleaning!!")
        #expect(back.bounds?.x == 80)
        #expect(entry.deletedAt == nil)
        #expect(entry.sourceLine === back)
        #expect(!back.mark.isEmpty)
        #expect(!page.hasUnparsedChanges)
    }

    // MARK: The line's pop-over (UI 8)

    @Test func aFiledLineCanGoBackToTheInboxAndBeFiledAgain() throws {
        let page = commands.page(for: freshDay())
        let ctx = parseContext()
        _ = commands.file([LineToFile(parsed: RuleParser.parse("pick up dry cleaning!!", context: ctx))], on: page)
        let line = try #require(page.lines?.first)
        let entry = try #require(line.entry)
        let inbox = try commands.sendToInbox(line)
        #expect(entry.state == .inbox)
        #expect(line.isInInbox)
        #expect(Queries(context).inbox().contains { $0 === entry })
        // Picking Task from the Inbox mark files it again.
        _ = try commands.refile(line, as: .task)
        #expect(entry.state == .filed)
        #expect(line.filedTo.hasPrefix("task"))
        _ = inbox
    }

    @Test func sendingToTheInboxUndoes() throws {
        let page = commands.page(for: freshDay())
        let ctx = parseContext()
        _ = commands.file([LineToFile(parsed: RuleParser.parse("pick up dry cleaning!!", context: ctx))], on: page)
        let line = try #require(page.lines?.first)
        let mark = line.mark
        let undo = try commands.sendToInbox(line)
        try undo.revert()
        #expect(line.entry?.state == .filed)
        #expect(line.mark == mark)
    }

    // MARK: People (architect 8)

    @Test func peopleComeFromOneQuery() {
        let names = Queries(context).people().map(\.name)
        let fetched = ((try? context.fetch(FetchDescriptor<Person>()))?.filter { $0.deletedAt == nil }.map(\.name) ?? []).sorted()
        #expect(names.sorted() == fetched)
        #expect(PageReader.parseContext(day: today, queries: Queries(context)).people.sorted() == fetched)
    }

    /// The reading pipeline without ink: typed lines only, each with its place, minus filed ones.
    @Test func readingAPageOffersOnlyWhatIsNew() async {
        let page = commands.page(for: freshDay())
        _ = commands.appendLine("buy stamps", to: page)
        _ = commands.appendLine("call the vet friday at 10am", to: page)
        let pipeline = ParsePipeline(refiner: RulesOnlyRefiner())
        let first = await PageReader.read(page, day: today, queries: Queries(context), ink: nil, lineHeight: 54, pipeline: pipeline)
        #expect(first.map(\.typedIndex) == [0, 1])
        _ = commands.file(Array(first.prefix(1)), on: page)
        let again = await PageReader.read(page, day: today, queries: Queries(context), ink: nil, lineHeight: 54, pipeline: pipeline)
        #expect(again.map(\.parsed.source) == ["call the vet friday at 10am"])
    }
}
#endif
