import Testing
import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse
@testable import MiraDomain
import MiraPreviewData

/// The recheck before upload (Dec 21): Accept files the guess, Parse files clean titles,
/// repeats in a review, the review's time, and a new collection from the Inbox.
@MainActor
@Suite("Capture recheck")
struct CaptureRecheckTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    var today: LocalDay { PreviewWorld.today }

    private func waiting(_ title: String) throws -> Entry {
        try #require(queries.inbox().first { $0.title == title })
    }

    @Test func acceptEveryGuessFilesEachAsItsGuessSays() throws {
        let dj = try waiting("dj class saturday?")      // guessed "event · Sat 2 PM"
        let vet = try waiting("nebula vet in january")   // guessed "task · January"
        let undo = commands.fileAll([dj, vet])
        #expect(dj.kind == .event)
        #expect(dj.day?.weekday == .saturday && dj.day! > today)
        #expect(dj.startMinute == 14 * 60)
        #expect(!dj.isAnytime)
        #expect(vet.day == LocalDay(iso: "2027-01-01"))
        #expect(!vet.isAnytime)
        let filed = queries.filedToday(today: today)
        #expect(!filed.contains { ($0.text == dj.title || $0.text == vet.title) && $0.filedTo == "Anytime" })
        try undo.revert()
        #expect(dj.state == .inbox && dj.day == nil && dj.kind == .task)
        #expect(vet.state == .inbox && vet.day == nil)
    }

    @Test func acceptOnOneCardDoesTheSame() throws {
        let dj = try waiting("dj class saturday?")
        let msg = commands.accept(dj).message
        #expect(msg.hasPrefix("Filed for "))
        #expect(msg.hasSuffix("at 2 PM"))
    }

    @Test func parseFilesTitlesWithoutTheirDateWords() throws {
        let page = Page(day: today)
        context.insert(page)
        let ctx = queries.parseContext(day: today)
        let rows = ["Call mom friday at 6pm", "By milk tomorrow", "dentist wednesday 3pm to 4pm"].map {
            ReviewLine(LineToFile(parsed: queries.asLearned(RuleParser.parse($0, context: ctx))))
        }
        _ = commands.file(rows.compactMap { $0.resolved() }, on: page)
        let titles = (page.lines ?? []).compactMap { $0.entry?.title }
        #expect(Set(titles) == ["Call mom", "By milk", "dentist"])
    }

    @Test func aRepeatedLineStartsUntickedAndIsNotFiledTwice() throws {
        let ctx = queries.parseContext(day: today)
        let rows = ReviewLine.markingRepeats(["Call mom friday at 6pm", "Call mom friday at 6pm", "buy milk"].map {
            ReviewLine(LineToFile(parsed: RuleParser.parse($0, context: ctx)))
        })
        #expect(rows.map(\.include) == [true, false, true])
        #expect(rows[1].sameAsAbove)
        #expect(rows.compactMap { $0.resolved() }.count == 2)
        var again = rows[1]
        again.toggle()
        #expect(again.resolved() != nil)
    }

    @Test func theReviewsTimeCanBeChanged() throws {
        var row = ReviewLine(LineToFile(parsed: RuleParser.parse("Call mom friday at 6pm", context: queries.parseContext(day: today))))
        #expect(row.startMinute == 18 * 60)
        row.pick(time: 19 * 60 + 30)
        #expect(row.time == "7:30 PM")
        #expect(row.resolved()?.parsed.startMinute == 19 * 60 + 30)
        row.pick(time: nil)
        #expect(row.time == nil)
        #expect(row.resolved()?.parsed.startMinute == nil)
    }

    @Test func anInboxLineCanStartANewCollection() throws {
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: "Listening: Kind of Blue", isAnytime: true))
        e.state = .inbox
        let before = queries.collections().count
        let undo = try commands.fileIntoNewCollection(e, title: "Albums")
        let albums = try #require(queries.collections().first { $0.title == "Albums" })
        #expect(queries.items(in: albums).map(\.title) == ["Kind of Blue"])
        #expect(undo.message.hasPrefix("Added to Albums"))
        try undo.revert()
        #expect(queries.collections().count == before)
        #expect(queries.inbox().contains { $0.id == e.id })
    }
}
