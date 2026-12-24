#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraParse
import MiraPreviewData

/// Feature review 04 (Inbox and Parse), Dec 19: one "waiting", one duplicate test, captured
/// lines filed the way the notebook files them, and the drawer, editor and fold commands.
@MainActor
@Suite("Inbox review")
struct InboxReviewTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func parse(_ s: String) -> ParsedLine { RuleParser.parse(s, context: queries.parseContext(day: today)) }

    func inboxLine(_ title: String, guess: String? = "task · Today", daysOld: Int = 0) throws -> Entry {
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: title, state: .inbox))
        e.suggestion = guess
        e.createdAt = today.adding(days: -daysOld).date(minute: 9 * 60)
        return e
    }

    /// Build 13, 3.1 (was UI 5): one list, newest first, everything waiting counted; lines older
    /// than two weeks sit under their heading, not in a second tab.
    @Test func everythingWaitsInOneList() throws {
        let before = queries.waitingCount(today: today)
        let fresh = try inboxLine("fresh line", daysOld: 10)
        let old = try inboxLine("old line", daysOld: 20)
        let all = queries.waitingInbox(today: today)
        #expect(all.contains { $0 === fresh } && all.contains { $0 === old })
        let fi = try #require(all.firstIndex { $0 === fresh }), oi = try #require(all.firstIndex { $0 === old })
        #expect(fi < oi, "newest first")
        #expect(zip(all, all.dropFirst()).allSatisfy { $0.createdAt >= $1.createdAt })
        let parts = queries.inboxByAge(today: today)
        #expect(parts.older.contains { $0 === old } && !parts.older.contains { $0 === fresh })
        #expect(parts.recent.contains { $0 === fresh })
        #expect(parts.recent.count + parts.older.count == all.count)
        #expect(queries.waitingCount(today: today) == before + 2, "the badge counts everything waiting")
        #expect(Queries.olderHeading == "Older than two weeks")
    }

    /// UI 6: Accept every guess leaves possible duplicates (and unreadable lines) alone.
    @Test func acceptEveryGuessSkipsDuplicates() throws {
        _ = try commands.add(EntryDraft(kind: .task, title: "venue shortlist", isAnytime: true))
        let twin = try inboxLine("venue shortlist, 3 max")
        let plain = try inboxLine("buy stamps")
        let ink = try inboxLine("scribble", guess: "illegible")
        #expect(queries.duplicate(of: twin, today: today)?.title == "venue shortlist")
        let accepted = queries.acceptableGuesses(today: today)
        #expect(accepted.contains { $0 === plain })
        #expect(!accepted.contains { $0 === twin })
        #expect(!accepted.contains { $0 === ink })
    }

    /// UI 2 and architect 3: an unsure spoken line keeps what Mira read, so Accept files the guess.
    @Test func acceptOnASpokenLineFilesWhatTheGuessSays() throws {
        var p = parse("call mom friday at 6pm")
        p.confidence = 0.3
        let (summary, _) = commands.fileCaptured([p])
        #expect(summary.inInbox == 1)
        let e = try #require(queries.inbox().first { $0.title.lowercased().contains("call mom") })
        #expect(e.day?.weekday == .friday)
        #expect(e.startMinute == 18 * 60)
        #expect(e.suggestion?.contains("6") == true)
        _ = commands.file(e)
        #expect(e.state == .filed && e.day?.weekday == .friday && e.startMinute == 18 * 60)
    }

    /// Architect 9: voice honours "someday"; with no day it lands on the day it was captured for.
    @Test func voiceHonoursSomedayAndTheDayAddWasOpenedOn() throws {
        let tuesday = today.adding(days: 5)
        let (_, _) = commands.fileCaptured([parse("buy seeds someday"), parse("call the vet")], capturedOn: tuesday)
        let seeds = try #require(queries.anytime().first { $0.title.contains("seeds") })
        #expect(seeds.day == nil && seeds.isAnytime)
        #expect(queries.items(on: tuesday).contains { $0.entry.title.contains("vet") })
    }

    /// Architect 3: a habit named aloud is checked off, once, not filed as a task.
    @Test func aSpokenHabitIsLoggedOnce() throws {
        let c = commands
        let (h, _) = try c.addHabit(title: "stretch", rhythm: .daily)
        let line = ParsedLine(source: "stretch ✓", kind: .habit, title: "stretch", habit: "stretch")
        _ = c.fileCaptured([line])
        _ = c.fileCaptured([line])
        #expect(h.valuesByDay[today] == 1)
        #expect(!queries.inbox().contains { $0.title.contains("stretch") })
    }

    /// Architect 2: "every sunday" with no time makes a Sunday habit, through addHabit, from voice and the page.
    @Test func everySundayMakesASundayHabitEverywhere() throws {
        let c = commands
        _ = c.fileCaptured([parse("call grandma every sunday")])
        let spoken = try #require(queries.habits().first { $0.title.lowercased().contains("grandma") })
        #expect(spoken.rhythm == .onDays([.sunday]))
        #expect(spoken.startedOn != nil)
        let page = Page(day: today)
        context.insert(page)
        let (summary, undo) = c.file([LineToFile(parsed: parse("water ferns every monday"))], on: page)
        #expect(summary.filed == 1)
        let written = try #require(queries.habits().first { $0.title.lowercased().contains("ferns") })
        #expect(written.rhythm == .onDays([.monday]))
        #expect(page.shownLines.first?.mark.hasPrefix("habit · Mon") == true)
        try undo.revert()
        #expect(!queries.habits().contains { $0.title.lowercased().contains("ferns") })
    }

    /// Architect 6: a habit line that matches no habit goes to Inbox instead of counting as filed.
    @Test func aHabitLineWithNoHabitWaitsInInbox() throws {
        let page = Page(day: today)
        context.insert(page)
        let line = ParsedLine(source: "juggling ✓", kind: .habit, title: "juggling", habit: "juggling")
        let (summary, _) = commands.file([LineToFile(parsed: line)], on: page)
        #expect(summary.filed == 0 && summary.inInbox == 1)
        #expect(queries.inbox().contains { $0.title == "juggling" })
    }

    /// Architect 10 and UI 4: an event from the drawer gets a day; it can't be Anytime. With no
    /// time said it's all day (build 14, 5.34: it was given noon).
    @Test func anEventFromTheDrawerIsAllDayOnADay() throws {
        let e = try inboxLine("pottery class")
        _ = try commands.fileAs(e, kind: .event, day: nil, project: nil)
        #expect(e.day == today)
        #expect(e.startMinute == nil && e.durationMinutes == nil)
        #expect(e.isAnytime == false)
        let t = try inboxLine("buy glue")
        let undo = try commands.fileAs(t, kind: .task, day: nil, project: nil)
        #expect(t.isAnytime && t.day == nil && t.state == .filed)
        try undo.revert()
        #expect(t.state == .inbox)
    }

    /// UI 7: the drawer can make a habit too.
    @Test func theDrawerCanMakeAHabit() throws {
        let e = try inboxLine("floss")
        let undo = try commands.fileAsHabit(e)
        #expect(queries.habits().contains { $0.title == "floss" })
        #expect(e.deletedAt != nil)
        try undo.revert()
        #expect(e.deletedAt == nil && e.state == .inbox)
        #expect(!queries.habits().contains { $0.title == "floss" })
    }

    /// UI 1: saving from the Inbox editor files the line; one Undo puts it back with its guess.
    @Test func savingFromTheEditorFilesTheLine() throws {
        let e = try inboxLine("dentist", guess: "task · Fri")
        var d = EntryDraft(e)
        d.day = today.adding(days: 1)
        let undo = try commands.saveAndFile(e, draft: d)
        #expect(e.state == .filed && e.suggestion == nil)
        #expect(undo.message == "Saved · tomorrow")
        try undo.revert()
        #expect(e.state == .inbox && e.suggestion == "task · Fri" && e.day == nil)
    }

    /// Designer 13: older lines fold into the Unsorted note, and Undo puts them back.
    @Test func olderLinesFoldIntoTheUnsortedNote() throws {
        let a = try inboxLine("ask about the lease", daysOld: 20)
        let b = try inboxLine("that song from the cafe", daysOld: 25)
        let undo = commands.foldIntoUnsorted([a, b])
        #expect(undo.message == "Folded 2 into Unsorted")
        let note = try #require(queries.unsortedNote())
        #expect(note.body.hasSuffix("ask about the lease\nthat song from the cafe"))
        #expect(!queries.inbox().contains { $0 === a || $0 === b })
        try undo.revert()
        #expect(queries.inbox().contains { $0 === a } && queries.inbox().contains { $0 === b })
    }

    /// Designer 9: the Filed today ring is filed ÷ (filed + waiting).
    @Test func theFiledRingIsARealFraction() throws {
        let page = Page(day: today)
        context.insert(page)
        _ = commands.file([LineToFile(parsed: parse("call the vet friday at 10am"))], on: page)
        page.parsedAt = Date()
        let filed = queries.recentFilings(since: today).count
        let waiting = queries.waitingCount(today: today)
        #expect(filed > 0)
        #expect(abs(queries.filedTodayFraction(today: today) - Double(filed) / Double(filed + waiting)) < 0.0001)
    }

    /// UI 13: the ✕ says "Deleted from Inbox".
    @Test func deletingFromInboxReadsTheSame() throws {
        let e = try inboxLine("scribble", guess: "illegible")
        let undo = commands.deleteFromInbox(e)
        #expect(undo.message == "Deleted from Inbox")
        try undo.revert()
        #expect(e.deletedAt == nil)
    }

    /// Architect 14: a learned rule's count goes back with the parse's Undo.
    @Test func undoingAParsePutsARulesCountBack() throws {
        let rule = FilingRule(words: LineWords.of("call the vet").sorted().joined(separator: " "), example: "call the vet")
        rule.kindRaw = EntryKind.note.rawValue
        context.insert(rule)
        let page = Page(day: today)
        context.insert(page)
        let before = rule.uses
        let (_, undo) = commands.file([LineToFile(parsed: parse("call the vet"))], on: page)
        #expect(rule.uses == before + 1)
        try undo.revert()
        #expect(rule.uses == before)
    }

    /// Architect 13: one parse context, with people in it.
    @Test func oneParseContextHasPeopleProjectsAndHabits() {
        let ctx = queries.parseContext(day: today)
        #expect(!ctx.people.isEmpty && !ctx.projects.isEmpty && !ctx.habits.isEmpty)
        #expect(ctx.pageDay == today)
    }

    /// Architect 12: "Keep in Inbox" keeps Mira's guess and what she read, with one Undo.
    @Test func keepInInboxKeepsTheGuess() throws {
        let (e, undo) = try commands.keepInInbox("dentist friday at 3pm")
        #expect(e.state == .inbox)
        #expect(e.suggestion?.hasPrefix("event") == true)
        #expect(e.startMinute == 15 * 60)
        try undo.revert()
        #expect(!queries.inbox().contains { $0.title == e.title })
        #expect(throws: DomainError.self) { try commands.keepInInbox("   ") }
    }

    /// Architect 11: a faint line on a photo waits as "couldn't read this"; the rest are filed.
    @Test func photoLinesUnderTheGateWaitToBeTypedOut() throws {
        let before = queries.inbox().count
        let lines = [LineToFile(parsed: parse("buy stamps tomorrow"), legibility: 0.9),
                     LineToFile(parsed: parse("zxq wlp"), legibility: 0.1)]
        let (summary, undo) = commands.fileCaptured(lines)
        #expect(summary.filed == 1 && summary.inInbox == 1)
        #expect(queries.inbox().contains { $0.title == "zxq wlp" && $0.suggestion == "illegible" })
        #expect(undo.message == summary.label)
        try undo.revert()
        #expect(queries.inbox().count == before)
        let left = try context.fetch(FetchDescriptor<Entry>()).filter { $0.deletedAt == nil && $0.title.lowercased().contains("stamps") }
        #expect(left.isEmpty)
    }
}
#endif
