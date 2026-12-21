#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraParse
import MiraPreviewData

/// Typed lines as boxes: where they were typed is kept in the page's words, unseen by every reader.
@MainActor
@Suite("Typed boxes on a page")
struct TextBoxPageTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today
    var commands: Commands { PreviewWorld.commands(context) }
    func freshPage() -> Page { commands.page(for: today.adding(days: 41)) }

    @Test func aPlaceIsKeptAndNobodySeesIt() {
        let page = freshPage()
        _ = commands.typeLine("call mom", on: page)
        _ = commands.typeLine("buy stamps", on: page, row: 7)
        #expect(page.textLines.map(\.text) == ["call mom", "buy stamps"])
        #expect(page.textLineRows == [0, 7])
        #expect(page.heading == nil)
        #expect(PageReader.typedLines(page).map(\.text) == ["call mom", "buy stamps"])
        #expect(Queries(context).pages(matching: "buy stamps").contains { $0 === page })
        // What the widget's and Today's readers do with typed words.
        let seen = (page.typedText ?? "").components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        #expect(seen == ["call mom", "buy stamps"])
    }

    @Test func wordsAlreadyOnAPageKeepTheirPlaces() {
        let page = freshPage()
        page.typedText = "# plan\ncall mom\n\n   \nbuy stamps\n✎ water the plants"
        #expect(page.textLineRows == [0, 0, 0])
        #expect(page.textLines.count == page.textLineRows.count)
        _ = commands.typeLine("last", on: page)
        #expect(page.typedText == "# plan\ncall mom\n\n   \nbuy stamps\n✎ water the plants\nlast")
    }

    @Test func typingBetweenLinesGoesBetweenThem() {
        let page = freshPage()
        _ = commands.typeLine("first", on: page)
        _ = commands.typeLine("last", on: page, row: 9)
        _ = commands.typeLine("middle", on: page, before: 1, row: 4)
        #expect(page.textLines.map(\.text) == ["first", "middle", "last"])
        #expect(page.textLineRows == [0, 4, 9])
    }

    @Test func undoTakesTheLineAndItsPlaceOnly() throws {
        let page = freshPage()
        let first = commands.typeLine("call mom", on: page, row: 3)
        let before = page.typedText
        let second = commands.typeLine("call mom", on: page, row: 6)
        _ = commands.typeLine("buy milk", on: page)
        try second.revert()
        #expect(page.textLines.map(\.text) == ["call mom", "buy milk"])
        #expect(page.textLineRows == [3, 0])
        #expect(page.typedText == (before ?? "") + "\nbuy milk")
        try first.revert()
        #expect(page.textLineRows == [0])
    }

    @Test func undoOnAnEmptyPageLeavesItEmpty() throws {
        let page = freshPage()
        let undo = commands.typeLine("call mom", on: page, row: 3)
        try undo.revert()
        #expect(page.typedText == nil)
        #expect(!page.hasUnparsedChanges)
    }

    @Test func theFirstLineIsTheHeadingWithNoPlace() {
        let page = freshPage()
        #expect(page.isUntouched)
        _ = commands.typeLine("club", on: page, row: 5, headingIfFirst: true)
        #expect(page.typedText == "# club")
        #expect(!page.isUntouched)
    }

    @Test func parseReadsTypedLinesAndInkDownThePage() {
        let ink = [ReadLine(text: "call the vet", bounds: LineBounds(x: 90, y: 104, width: 200, height: 34)),
                   ReadLine(text: "water the plants", bounds: LineBounds(x: 90, y: 320, width: 200, height: 34))]
        let page = freshPage()
        _ = commands.typeLine("buy stamps", on: page)
        _ = commands.typeLine("buy milk", on: page, row: 6)
        // Typed on lines 2 and 6; ink on lines 1 and 5.
        let lines = PageReader.inPageOrder(PageReader.typedLines(page) + ink, typedTops: [138, 354])
        #expect(lines.map(\.text) == ["call the vet", "buy stamps", "water the plants", "buy milk"])
        #expect(lines.map(\.typedIndex) == [nil, 0, nil, 1])
        // Each still files as its own line.
        #expect(PageReader.unread(lines, on: page).count == 4)
        // With no places known, typed lines come first, as before.
        #expect(PageReader.inPageOrder(PageReader.typedLines(page) + ink, typedTops: []).map(\.typedIndex) == [0, 1, nil, nil])
    }
}
#endif
