#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraParse
import MiraPreviewData
import MiraServices
import MiraDesign

/// Design/feature-review/questions-decided.md, the capture, Inbox, Ask and Search questions.
@MainActor
@Suite("Build 8: capture, Inbox, Ask and Search")
struct CaptureBuild8Tests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func engine(minute: Int = 9 * 60) -> AskEngine { AskEngine(queries: queries, today: today, minute: minute) }

    // MARK: Q6, where Siri puts something with no day

    /// Build 14, 5.65 replaced Q6: one rule for things said to Mira, Siri included, as Parse
    /// files a line. No day said, Anytime; a time said still needs a day, so it's today.
    /// Question 6 stands (5.65 withdrawn): Siri puts a line with no day on today.
    @Test func siriPutsALineWithNoDayOnToday() throws {
        let (e, _) = try engine().add("buy seeds", with: commands)
        #expect(e.day == today)
        #expect(!e.isAnytime)
        let (timed, _) = try engine().add("call the vet at 3pm", with: commands)
        #expect(timed.day == today && timed.startMinute == 15 * 60)
    }

    @Test(arguments: ["buy seeds someday", "buy seeds anytime"])
    func siriKeepsSomedayInAnytime(_ words: String) throws {
        let (e, _) = try engine().add(words, with: commands)
        #expect(e.day == nil)
        #expect(e.isAnytime)
    }

    @Test func siriKeepsADayThatWasSaid() throws {
        let (e, _) = try engine().add("buy seeds tomorrow", with: commands)
        #expect(e.day == today.adding(days: 1))
    }

    /// The notebook is unchanged: a line with no day still goes to Anytime.
    @Test func theNotebookStillFilesALineWithNoDayInAnytime() throws {
        let page = commands.page(for: today)
        let line = LineToFile(parsed: RuleParser.parse("buy seeds", context: queries.parseContext(day: today)))
        _ = commands.file([line], on: page)
        #expect(queries.anytime().contains { $0.title == "buy seeds" })
    }

    // MARK: Q7, "Couldn't read this"

    func unread(_ words: String) throws -> Entry {
        let line = LineToFile(parsed: RuleParser.parse(words, context: queries.parseContext(day: today)), legibility: 0.1)
        _ = commands.fileCaptured([line])
        return try #require(queries.inbox().first { $0.title == words && $0.suggestion == "illegible" })
    }

    @Test func yesThatFilesTheGuessAndUndoPutsTheCardBack() throws {
        let e = try unread("spanish cards")
        #expect(queries.unreadGuess(for: e) == UnreadGuess(words: "spanish cards", label: "task · spanish cards?"))
        let undo = try commands.acceptUnread(e)
        #expect(e.state == .filed)
        #expect(e.title == "spanish cards")
        try undo.revert()
        #expect(e.state == .inbox)
        #expect(e.suggestion == "illegible")
    }

    @Test func noWordsMeansNoGuess() throws {
        let e = try unread("~ 7/ x")
        #expect(queries.unreadGuess(for: e) == nil)
        #expect(throws: DomainError.notFound) { try commands.acceptUnread(e) }
        #expect(e.state == .inbox)
    }

    @Test func aLineMiraCouldReadHasNoUnreadGuess() throws {
        let (e, _) = try commands.keepInInbox("buy stamps")
        #expect(queries.unreadGuess(for: e) == nil)
    }

    // MARK: Q15, Dates in Search

    func dates(_ q: String) -> [SearchDoc] {
        let docs = [queries.dayDoc(for: q, today: today)].compactMap { $0 } + queries.dateDocs(today: today)
        return Search.run(q, in: docs, kinds: [.date], today: today).map(\.doc)
    }

    @Test func birthdaysAreFoundByNameMonthAndDayAndOpenThePerson() throws {
        let (p, _) = try commands.addPerson(name: "Zuri", birthday: MonthDay(month: 2, day: 9))
        let id = "b:\(p.id.uuidString)"
        for q in ["zuri", "birthday", "feb", "february", "feb 9"] {
            #expect(dates(q).contains { $0.id == id }, "\(q) didn't find the birthday")
        }
        let doc = try #require(dates("zuri").first)
        #expect(doc.title == "Zuri’s birthday")
        #expect(doc.day == LocalDay(year: 2027, month: 2, day: 9))
        guard case .person(let found)? = queries.target(of: doc) else { Issue.record("didn't open the person"); return }
        #expect(found.id == p.id)
    }

    @Test func deadlinesAreFoundAndOpenTheProject() throws {
        let club = try #require(queries.projects().first { $0.title == "social club" })
        let doc = try #require(dates("mar 31").first { $0.id == "x:\(club.id.uuidString)#" })
        #expect(doc.sub == "deadline")
        guard case .project(let found)? = queries.target(of: doc) else { Issue.record("didn't open the project"); return }
        #expect(found.id == club.id)
    }

    @Test func aDateOnItsOwnOffersThatDay() throws {
        let doc = try #require(dates("dec 24").first { $0.id == "d:2026-12-24" })
        #expect(doc.title == "Thursday, December 24")
        guard case .day(let d)? = queries.target(of: doc) else { Issue.record("didn't open the day"); return }
        #expect(d == LocalDay(iso: "2026-12-24"))
        #expect(queries.dayDoc(for: "vet dec 24", today: today) == nil)
        #expect(queries.dayDoc(for: "this week", today: today) == nil)
        #expect(queries.dayDoc(for: "social", today: today) == nil)
    }

    /// Dates are Search's own group: Ask and the other lists don't get them twice.
    @Test func datesStayOutOfTheSharedIndex() {
        #expect(!queries.searchDocs().contains { $0.kind == .date })
    }

    // MARK: Q13, "plan my day" in Ask

    func planningEngine(minute: Int) -> AskEngine {
        var e = engine(minute: minute)
        e.planToday = { [queries, today] in
            queries.planMyDay(on: today, now: minute, awake: .standard, events: [], weekStart: .monday)
        }
        return e
    }

    @Test func planMyDayShowsTheCardWhenTodayIsTooFull() throws {
        for i in 0..<10 { _ = try commands.add(EntryDraft(kind: .task, title: "chore \(i)", day: today)) }
        for q in ["plan my day", "Plan my day.", "can you plan today?"] {
            let a = planningEngine(minute: 21 * 60).answer(q)
            #expect(a.plansDay, "\(q)")
            #expect(a.action == nil)
        }
        #expect(!planningEngine(minute: 21 * 60).answer("what's left today?").plansDay)
    }

    @Test func planMyDaySaysSoWhenNothingNeedsToMove() throws {
        _ = try commands.add(EntryDraft(kind: .task, title: "water the ferns", day: today))
        let a = engine().answer("plan my day")
        #expect(!a.plansDay)
        #expect(a.text.hasPrefix("Nothing needs to move today."))
        #expect(a.text.contains("water the ferns"))
    }

    @Test func calendarEventsCountAsBookedInThePlan() throws {
        for i in 0..<6 { _ = try commands.add(EntryDraft(kind: .task, title: "chore \(i)", day: today)) }
        func room(_ events: [CalendarEvent]) -> Int? {
            queries.planMyDay(on: today, now: 20 * 60, awake: .standard, events: events, weekStart: .monday)?.room
        }
        let party = CalendarEvent(id: "p", title: "party", day: today, startMinute: 20 * 60, durationMinutes: 240,
                                  calendarID: "c", calendarTitle: "Home", colorHex: "#888888")
        let free = try #require(room([]))
        let booked = try #require(room([party]))
        #expect(booked < free)
    }

    /// Accepted moves show in What Mira did, and its Undo puts every one back.
    @Test func acceptedMovesShowInWhatMiraDid() throws {
        let suite = "mira.tests.plan.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = MiraSession(context: context, today: { PreviewWorld.today }, defaults: defaults)
        for i in 0..<10 { _ = try commands.add(EntryDraft(kind: .task, title: "chore \(i)", day: today)) }
        let plan = try #require(queries.planMyDay(on: today, now: 21 * 60, awake: .standard, events: [], weekStart: .monday))
        let id = session.performFromAsk(why: "You said yes to Plan my day") { $0.apply(plan.moves) }
        let row = try #require(session.actionLog.first { $0.id == id })
        #expect(row.message.hasPrefix("Moved"))
        #expect(row.why == "You said yes to Plan my day")
        let moved = Set(plan.moves.map(\.id))
        #expect(!queries.items(on: today).contains { moved.contains($0.entry.id) })
        session.undoLogged(id)
        #expect(session.isUndone(id))
        #expect(Set(queries.items(on: today).map(\.entry.id)).isSuperset(of: moved))
    }

    // MARK: Q5, voice and photo rows she can change

    func row(_ words: String, legibility: Double = 1, on day: LocalDay? = nil) -> ReviewLine {
        let d = day ?? today
        return ReviewLine(LineToFile(parsed: queries.readCaptured(words, on: d), legibility: legibility), capturedOn: d)
    }

    func file(_ rows: [ReviewLine]) -> (FileSummary, Undo) {
        commands.fileCaptured(rows.compactMap { $0.resolved() }, checked: true)
    }

    func entry(_ title: String) throws -> Entry {
        try #require(try context.fetch(FetchDescriptor<Entry>()).first { $0.deletedAt == nil && $0.title == title })
    }

    @Test func aSpokenRowShowsTheDayItWillGoOnAndFilesThere() throws {
        let r = row("buy seeds")
        #expect(r.choice == .task)
        #expect(r.day == today)
        #expect(row("buy seeds someday").day == nil)
        let (summary, undo) = file([r])
        #expect(summary.filed == 1)
        #expect(try entry("buy seeds").day == today)
        try undo.revert()
        #expect(!(try context.fetch(FetchDescriptor<Entry>())).contains { $0.deletedAt == nil && $0.title == "buy seeds" })
    }

    /// Picking Anytime on the row wins over "no day means today".
    @Test func anytimePickedOnARowStaysAnytime() throws {
        var r = row("buy seeds")
        r.pick(day: nil)
        #expect(r.touched)
        _ = file([r])
        let e = try entry("buy seeds")
        #expect(e.day == nil)
        #expect(e.isAnytime)
    }

    @Test func untickedAndEmptyRowsAreNotFiled() {
        var a = row("buy seeds")
        a.toggle()
        var b = row("call mom")
        b.reword("  ", read: { queries.readCaptured($0, on: today) })
        #expect(!a.isGoing && !b.isGoing)
        #expect(a.resolved() == nil && b.resolved() == nil)
        #expect(file([a, b]).0.filed == 0)
    }

    @Test func newWordsAreReadAgain() throws {
        var r = row("by seeds")
        r.reword("buy seeds tomorrow", read: { queries.readCaptured($0, on: today) })
        #expect(r.day == today.adding(days: 1))
        _ = file([r])
        #expect(try entry("buy seeds").day == today.adding(days: 1))
    }

    @Test func theTypeSheSetsIsTheTypeFiled() throws {
        var note = row("the light in the hallway")
        note.choose(.note)
        var event = row("fern swap")
        event.choose(.event)
        #expect(!event.canBeAnytime)
        var later = row("sort the shed")
        later.choose(.inbox)
        let (summary, _) = file([note, event, later])
        #expect(summary.filed == 2 && summary.inInbox == 1)
        #expect(try entry("the light in the hallway").kind == .note)
        let e = try entry("fern swap")
        #expect(e.kind == .event)
        // No time said: all day, not an invented 12 PM (build 14, 5.34).
        #expect(e.day == today && e.startMinute == nil && e.durationMinutes == nil)
        #expect(try entry("sort the shed").state == .inbox)
    }

    /// A line like one she corrected before starts out her way, and her new choice still wins.
    @Test func aLearnedRuleSetsTheRowButNeverOverridesHer() throws {
        let rule = FilingRule(words: LineWords.key(LineWords.of("call the vet")), example: "call the vet")
        rule.kindRaw = EntryKind.note.rawValue
        context.insert(rule)
        var r = row("call the vet")
        #expect(r.choice == .note)
        #expect(rule.uses == 0)
        let (_, undo) = file([r])
        #expect(try entry("call the vet").kind == .note)
        #expect(rule.uses == 1)
        try undo.revert()
        #expect(rule.uses == 0)
        r.choose(.task)
        _ = file([r])
        #expect(try entry("call the vet").kind == .task)
        #expect(rule.uses == 0)
    }

    /// A faint photo line waits to be typed out, unless she types it here.
    @Test func aFaintPhotoLineWaitsUnlessSheRewordsIt() throws {
        let faint = row("zxq wlp", legibility: 0.1)
        #expect(faint.choice == .inbox)
        var typed = row("qwl zzp", legibility: 0.1)
        typed.reword("oat milk", read: { queries.readCaptured($0, on: today) })
        #expect(typed.choice == .task)
        let (summary, _) = file([faint, typed])
        #expect(summary.filed == 1 && summary.inInbox == 1)
        #expect(try entry("zxq wlp").suggestion == "illegible")
        #expect(try entry("oat milk").day == today)
    }

    /// Parse on a notebook page reads and files as before: no day is still Anytime there.
    @Test func parseRowsOnAPageKeepAnytime() {
        let r = ReviewLine(LineToFile(parsed: RuleParser.parse("buy seeds", context: queries.parseContext(day: today))))
        #expect(r.day == nil && r.canBeAnytime)
        #expect(r.resolved()?.parsed.isAnytime == true)
        var off = r
        off.toggle()
        #expect(off.resolved() == nil)
        #expect(off.resolved(allToInbox: true)?.parsed.confidence == 0)
    }

    // MARK: Q14, Ask Mira in Siri

    @Test func siriSaysTheAnswerInSentences() throws {
        let day = today.adding(days: 1)
        for i in 0..<9 { _ = try commands.add(EntryDraft(kind: .task, title: "errand \(i)", day: day)) }
        let said = engine().spoken("what's on tomorrow?")
        #expect(!said.contains("•") && !said.contains("\n"))
        // The count said is every thing on the day: six read out, the rest "in Mira".
        let total = queries.items(on: day).filter { $0.kind != .note && $0.status == .open }.count
        #expect(said.hasPrefix("\(total) things tomorrow"))
        #expect(said.hasSuffix("And \(total - 6) more in Mira."))
    }

    @Test func siriOnlyAnswersAndChangesNothing() throws {
        let (e, _) = try commands.add(EntryDraft(title: "renew passport", day: today))
        #expect(engine().spoken("move renew passport to tomorrow").contains("only answer questions"))
        #expect(e.day == today)
        #expect(engine().spoken("remind me to buy zinnias").contains("Add to Mira"))
        #expect(!(try context.fetch(FetchDescriptor<Entry>())).contains { $0.title.contains("zinnias") })
    }

    @Test func siriSaysThePlan() throws {
        for i in 0..<10 { _ = try commands.add(EntryDraft(kind: .task, title: "chore \(i)", day: today)) }
        let said = planningEngine(minute: 21 * 60).spoken("plan my day")
        #expect(said.contains("room for about"))
        #expect(said.contains("Open Mira to move the rest."))
    }

    @Test func siriKeepsToWhatAskMayRead() {
        var e = engine()
        e.readsPeople = false
        #expect(e.spoken("whose birthday is coming up?").contains("don’t read People"))
    }
}
#endif
