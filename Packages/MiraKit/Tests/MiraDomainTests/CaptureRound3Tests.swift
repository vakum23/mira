import Testing
import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse
@testable import MiraDomain
import MiraPreviewData

/// The final recheck (F2, F5): a weekday guess is the next one with its time kept, Filed today
/// says what each line became, and a notebook line shows its clean title.
@MainActor
@Suite("Capture round 3")
struct CaptureRound3Tests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var queries: Queries { Queries(context) }

    private func commands(today: LocalDay, now: Int) -> Commands {
        let c = Commands(context: context, today: { today })
        c.minuteNow = { now }
        return c
    }

    private func dj() throws -> Entry {
        try #require(queries.inbox().first { $0.title == "dj class saturday?" })   // "event · Sat 2 PM"
    }

    /// Every day of a week (Mon Dec 21 to Sun Dec 27, 2026), morning and evening.
    @Test(arguments: 0..<7, [9 * 60, 20 * 60])
    func aWeekdayGuessIsTheNextOneWithItsTime(offset: Int, now: Int) throws {
        let today = LocalDay(iso: "2026-12-21")!.adding(days: offset)
        let entry = try dj()
        _ = commands(today: today, now: now).accept(entry)
        let day = try #require(entry.day)
        #expect(day.weekday == .saturday)
        #expect(day >= today && today.days(until: day) <= 7)
        #expect(entry.startMinute == 14 * 60)
        #expect(!entry.isAnytime)
        if today.weekday == .saturday {
            // Today only while 2 PM is still ahead.
            #expect(day == (now < 14 * 60 ? today : today.adding(days: 7)))
        }
    }

    @Test func theRealDayOfTheReviewFilesToTheComingSaturday() throws {
        let entry = try dj()
        _ = commands(today: LocalDay(iso: "2026-12-21")!, now: 15 * 60 + 13).accept(entry)
        #expect(entry.day == LocalDay(iso: "2026-12-26"))
        #expect(entry.startMinute == 14 * 60)
    }

    @Test func filedTodaySaysWhatTheLineBecame() throws {
        let today = PreviewWorld.today   // Thu Dec 17
        let c = commands(today: today, now: 14 * 60 + 20)
        let entry = try dj()
        _ = c.accept(entry)
        let row = try #require(queries.filedToday(today: today).first { $0.text == "dj class saturday?" })
        #expect(row.filedTo == "event · Sat 2 PM")
    }

    @Test func filedTodayShowsANotebookLinesCleanTitle() throws {
        let today = PreviewWorld.today
        let c = commands(today: today, now: 14 * 60 + 20)
        let page = Page(day: today)
        context.insert(page)
        let ctx = queries.parseContext(day: today)
        let rows = ["dentist friday at 3pm"].map {
            ReviewLine(LineToFile(parsed: queries.asLearned(RuleParser.parse($0, context: ctx))))
        }
        // Filed as sure (gate 0): a line left waiting in Inbox isn't in Filed today (5.37).
        _ = c.file(rows.compactMap { $0.resolved() }, on: page, gate: 0)
        let texts = queries.filedToday(today: today).map(\.text)
        #expect(texts.contains("dentist"))
        #expect(!texts.contains("dentist friday at 3pm"))
    }

    @Test func miraDidCallsAnEventAnEvent() throws {
        let today = PreviewWorld.today
        let c = commands(today: today, now: 14 * 60 + 20)
        var parsed = RuleParser.parse("dentist friday at 3pm", context: queries.parseContext(day: today))
        parsed.kind = .event
        parsed.confidence = 1       // sure enough that Mira files it herself
        let (summary, _) = c.fileCaptured([parsed])
        #expect(summary.filed == 1)
        let did = queries.miraDid().map(\.what)
        #expect(did.contains("Filed “dentist” as an event"))
        #expect(did.contains("Filed “dentist” as an event"))
        #expect(!did.contains { $0.contains("as a plan") })
    }
}
