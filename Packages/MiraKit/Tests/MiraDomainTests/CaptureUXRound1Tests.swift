import Testing
import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse
@testable import MiraDomain
import MiraPreviewData

/// UX review round 1 for capture and the Inbox (Dec 21).
@MainActor
@Suite("Capture and Inbox, UX round 1")
struct CaptureUXRound1Tests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    var today: LocalDay { PreviewWorld.today }

    private func inboxLine(_ title: String) throws -> Entry {
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: title, isAnytime: true))
        e.state = .inbox
        return e
    }

    @Test func filingFromTheInboxCountsInFiledToday() throws {
        let before = queries.filedToday(today: today).count
        let e = try inboxLine("buy stamps")
        let undo = commands.file(e)
        let filed = queries.filedToday(today: today)
        #expect(filed.count == before + 1)
        #expect(filed.first?.text == "buy stamps")
        #expect(filed.first?.filedTo == "task · anytime")   // what it became (final recheck F2)
        #expect(queries.filedTodayFraction(today: today) > 0)
        // Her own filing isn't something Mira did.
        #expect(!queries.miraDid().contains { $0.what == "buy stamps" })
        try undo.revert()
        #expect(queries.filedToday(today: today).count == before)
    }

    @Test func theDrawerAndHabitsCountToo() throws {
        let before = queries.filedToday(today: today).count
        _ = try commands.fileAs(try inboxLine("call the vet"), kind: .task, day: today, project: nil)
        _ = try commands.fileAsHabit(try inboxLine("stretch every morning"))
        #expect(queries.filedToday(today: today).count == before + 2)
    }

    @Test func filedToastsArePlainWords() throws {
        let note = try inboxLine("a thought about light")
        #expect(try commands.fileAs(note, kind: .note, day: nil, project: nil).message == "Filed as a note")
        let event = try inboxLine("dinner")
        let msg = try commands.fileAs(event, kind: .event, day: today.adding(days: 1), project: nil).message
        // No time said: all day, so no invented 12 PM in the words (build 14, 5.34).
        #expect(msg == "Filed for tomorrow")
        #expect(!msg.contains("·"))
    }

    // MARK: One date reader for every add form

    @Test(arguments: [
        ("send photos tomorrow", "send photos", "2026-12-18", nil as Int?),
        ("call the vet friday at 10am", "call the vet", "2026-12-18", 600),
        ("dentist wednesday 3pm to 4pm", "dentist", "2026-12-23", 900),
    ])
    func theEditorsAddReadsDayAndTime(_ typed: String, _ title: String, _ day: String, _ start: Int?) {
        // A person's "+ Task": no day yet, Anytime.
        let d = queries.readWhen(EntryDraft(title: typed, isAnytime: true), today: today)
        #expect(d.title == title)
        #expect(d.day == LocalDay(iso: day))
        #expect(!d.isAnytime)
        #expect(d.startMinute == start)
    }

    /// Build 14, 5.8: "this week" names no day, so a person's "+ Task" stays in Anytime with her
    /// words, where Anytime's This week group finds it.
    @Test func thisWeekStaysAnytime() {
        let d = queries.readWhen(EntryDraft(title: "book a dentist visit this week", isAnytime: true), today: today)
        #expect(d.title == "book a dentist visit this week")
        #expect(d.day == nil && d.isAnytime)
    }

    @Test func aRangeKeepsItsLength() {
        let d = queries.readWhen(EntryDraft(title: "yoga tomorrow 6:30pm - 7:45pm", isAnytime: true), today: today)
        #expect(d.title == "yoga")
        #expect(d.durationMinutes == 75)
    }

    @Test func aDayShePickedWins() {
        let picked = today.adding(days: 5)
        let d = queries.readWhen(EntryDraft(title: "call mom tomorrow at 6pm", day: picked), today: today, dayPicked: true)
        #expect(d.day == picked)
        #expect(d.startMinute == 18 * 60)
        #expect(d.title == "call mom")
    }

    @Test func titlesWithNoWhenStayAsTyped() {
        for t in ["read chapter 5", "check in with the team", "buy 2 lemons", "plan a weekend trip"] {
            let d = queries.readWhen(EntryDraft(title: t, isAnytime: true), today: today)
            #expect(d.title == t)
            #expect(d.isAnytime)
        }
    }

    @Test func notesKeepEveryWord() {
        let d = queries.readWhen(EntryDraft(kind: .note, title: "idea for friday at 6pm"), today: today)
        #expect(d.title == "idea for friday at 6pm")
    }

    @Test func aParsedLineWithASpaceAtItsEndStillLosesItsDateWords() {
        var line = LineToFile(parsed: RuleParser.parse("Call mom Friday at 6pm ", context: queries.parseContext(day: today)))
        line.parsed.source = "Call mom Friday at 6pm \n"
        let row = ReviewLine(line)
        #expect(row.resolved()?.parsed.title == "Call mom")
        #expect(row.time == "6 PM")
    }

    @Test func theReviewShowsTheWholeSpan() {
        let row = ReviewLine(LineToFile(parsed: RuleParser.parse("team sync friday 3-4pm", context: queries.parseContext(day: today))))
        #expect(row.time == "3 – 4 PM")
        var anytime = row
        anytime.pick(day: nil)
        #expect(anytime.time == nil)
    }

    // MARK: Search

    @Test func aRepeatingTaskShowsWhenItIsNextDue() throws {
        let start = today.adding(days: -44)
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: "water the ferns", day: start, repeatRule: .daily))
        let doc = queries.searchDocs(today: today).first { $0.id == "e:\(e.id.uuidString)" }
        #expect(doc?.day == today)
        #expect(doc?.sub.hasSuffix("Dec 17") == true)
        let (w, _) = try commands.add(EntryDraft(kind: .task, title: "bins out", day: start, repeatRule: .weekly([start.weekday])))
        let wdoc = queries.searchDocs(today: today).first { $0.id == "e:\(w.id.uuidString)" }
        #expect(wdoc?.day.map { $0 >= today && $0.weekday == start.weekday } == true)
    }

    @Test func aProjectResultSaysItIsAProject() {
        let doc = queries.searchDocs(today: today).first { $0.kind == .project }
        #expect(doc?.sub.hasPrefix("project · ") == true)
    }
}
