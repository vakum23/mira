#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// UX review N1 and N3.
@MainActor
@Suite("Notebook typing")
struct NotebookTypingTests {
    let container = PreviewWorld.makeContainer()
    var commands: Commands { PreviewWorld.commands(container.mainContext) }
    let today = PreviewWorld.today

    @Test func oneReturnAddsOneLine() {
        let t0 = Date()
        let last = TypedReturn.Last(text: "buy milk", at: t0)
        #expect(!TypedReturn.isNew("buy milk", after: last, now: t0.addingTimeInterval(0.2)))
        #expect(TypedReturn.isNew("buy milk", after: last, now: t0.addingTimeInterval(3)))
        #expect(TypedReturn.isNew("buy eggs", after: last, now: t0.addingTimeInterval(0.2)))
        #expect(!TypedReturn.isNew("", after: nil, now: t0))
    }

    @Test func theFirstTypedLineIsALineAndGetsRead() {
        let (page, _) = commands.newPage(on: today.adding(days: 40))
        _ = commands.typeLine("call the vet", on: page)
        #expect(page.heading == nil)
        #expect(page.textLines.map(\.text) == ["call the vet"])
        #expect(page.parseState == .new)
    }

    @Test func aHeadingIsAddedOnlyWhenAskedAndUndoTakesItOff() throws {
        let (page, _) = commands.newPage(on: today.adding(days: 41))
        _ = commands.typeLine("call the vet", on: page)
        let u = commands.setHeading("errands", on: page)
        #expect(page.heading == "errands")
        #expect(page.textLines.map(\.text) == ["call the vet"])
        try u.revert()
        #expect(page.heading == nil && page.textLines.count == 1)
    }
}
#endif
