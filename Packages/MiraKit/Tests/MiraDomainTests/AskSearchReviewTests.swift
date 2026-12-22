#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Design/feature-review/07-ask-search.md: Ask's changes on repeating items, its answers and
/// what goes into the search index.
@MainActor
@Suite("Ask and Search review")
struct AskSearchReviewTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func engine(minute: Int = 9 * 60) -> AskEngine { AskEngine(queries: queries, today: today, minute: minute) }

    func gym() throws -> Entry {
        try commands.add(EntryDraft(title: "zumba gym class", day: today.adding(days: -14), repeatRule: .daily)).0
    }

    // MARK: Ask 1: "I did gym" never un-ticks

    @Test func iDidGymMarksTodaysOccurrenceDone() throws {
        let e = try gym()
        let a = engine().answer("i did zumba gym class")
        #expect(a.action == .markDone(entryID: e.id, on: today))
        _ = try engine().apply(a.action!, with: commands)
        #expect(queries.isDone(e, on: today))
        #expect(e.status == .open)
    }

    @Test func sayingItAgainIsANoOp() throws {
        let e = try gym()
        _ = commands.toggleDone(e, on: today)
        #expect(queries.isDone(e, on: today))
        let a = engine().answer("i did zumba gym class")
        #expect(a.action == nil)
        #expect(a.alreadyDone)
        #expect(a.text.contains("already done today"))
        // And a confirm card from before it was ticked doesn't un-tick it either (Siri's path too).
        #expect(throws: DomainError.alreadyDone) { try engine().apply(.markDone(entryID: e.id, on: today), with: commands) }
        #expect(throws: DomainError.alreadyDone) { try commands.markDone(e, on: today) }
        #expect(queries.isDone(e, on: today))
    }

    @Test func markDoneOnAOneOffNeverToggles() throws {
        let (e, _) = try commands.add(EntryDraft(title: "renew passport form", day: today))
        let undo = try commands.markDone(e)
        #expect(e.status == .done)
        #expect(throws: DomainError.alreadyDone) { try commands.markDone(e) }
        #expect(e.status == .done)
        try undo.revert()
        #expect(e.status == .open)
    }

    // MARK: Ask 2: moving a repeating item asks which

    @Test func movingARepeatingItemOffersJustThisOneOrAllFuture() throws {
        let e = try gym()
        let friday = today.adding(days: 2)
        let a = engine().answer("move zumba gym class to \(friday.weekday.fullName.lowercased())")
        #expect(a.action == .move(entryID: e.id, to: friday, from: today))
        #expect(a.action?.asksScope == true)

        // Just this one: today's occurrence moves; the series stays.
        let start = e.day
        let undo = try engine().apply(a.action!, scope: .thisDayOnly, with: commands)
        #expect(e.day == start)
        #expect(e.occurrence(on: today)?.movedToDay == friday)
        #expect(queries.items(on: friday).filter { $0.entry.id == e.id }.count == 2)
        try undo.revert()
        #expect(e.occurrence(on: today)?.movedToDay == nil)

        // All future: the series moves on by the same number of days.
        _ = try engine().apply(a.action!, scope: .everyTime, with: commands)
        #expect(e.day == start?.adding(days: 2))
    }

    @Test func aOneOffMoveAsksNothing() throws {
        let (e, _) = try commands.add(EntryDraft(title: "renew passport form", day: today))
        let a = engine().answer("move renew passport form to tomorrow")
        #expect(a.action == .move(entryID: e.id, to: today.adding(days: 1)))
        #expect(a.action?.asksScope == false)
    }

    @Test func applyingToSomethingDeletedSaysNotFound() throws {
        let (e, _) = try commands.add(EntryDraft(title: "renew passport form", day: today))
        let a = engine().answer("move renew passport form to tomorrow")
        _ = commands.delete(e)
        #expect(throws: DomainError.notFound) { try engine().apply(a.action!, with: commands) }
    }

    // MARK: Ask answers

    @Test func habitsNotDueTodayAreNotCalledNotYetToday() throws {
        let other = today.adding(days: 1).weekday
        _ = try commands.addHabit(title: "pottery wheel", rhythm: .onDays([other]))
        // The list shows five, the ones due today first; asked about by name, it's always answered.
        let all = engine().answer("how are my habits going?")
        #expect(!all.facts.contains { $0.hasPrefix("pottery wheel") && $0.contains("not yet today") })
        let a = engine().answer("how is pottery wheel going?")
        let line = try #require(a.facts.first { $0.hasPrefix("pottery wheel") })
        #expect(!line.contains("not yet today"))
    }

    @Test func anEventUnderWayIsStillLeftAndCalendarEventsCount() throws {
        _ = try commands.add(EntryDraft(kind: .event, title: "pottery session", day: today, startMinute: 14 * 60, durationMinutes: 60))
        var e = engine(minute: 14 * 60 + 20)
        e.calendarEvents = { _ in [AskEvent(title: "team standup", startMinute: 16 * 60, durationMinutes: 30)] }
        let a = e.answer("what's left today?")
        #expect(a.facts.contains { $0.contains("pottery session") })
        #expect(a.facts.contains { $0.contains("team standup") })
    }

    @Test func inboxNotesStayOutWhenNotesAreOff() throws {
        let (n, _) = try commands.add(EntryDraft(kind: .note, title: "secret diary line", state: .inbox))
        var e = engine()
        e.readsNotes = false
        let a = e.answer("what's in my inbox?")
        #expect(!a.facts.contains(n.title))
        #expect(!a.citations.contains { $0.title == n.title })
    }

    // MARK: Search index

    @Test func letGoDeletedAndTrashedThingsStayOutOfSearch() throws {
        let (gone, _) = try commands.add(EntryDraft(title: "quokka letgo task", day: today))
        _ = commands.letGo(gone)
        #expect(queries.search("quokka", today: today).isEmpty)
        #expect(!queries.latest(50).contains { $0.id == gone.id })

        let (c, _) = try commands.addCollection(title: "Quokka shelf", style: .shelf)
        let (i, _) = try commands.addItem("Quokka tales", to: c)
        let doc = SearchDoc(id: "i:\(i.id.uuidString)", kind: .collection, title: i.title)
        #expect(queries.target(of: doc) != nil)
        _ = commands.delete(c)
        #expect(queries.search("quokka tales", today: today).isEmpty)
        #expect(queries.target(of: doc) == nil)

        let (e, _) = try commands.add(EntryDraft(title: "quokka deleted", day: today))
        let edoc = SearchDoc(id: "e:\(e.id.uuidString)", kind: .item, title: e.title)
        _ = commands.delete(e)
        #expect(queries.target(of: edoc) == nil)
    }

    @Test func habitsAreFoundAsItems() throws {
        let (h, _) = try commands.addHabit(title: "quokka stretches", rhythm: .daily)
        let hit = try #require(queries.search("quokka", today: today).first)
        #expect(hit.doc.kind == .habit)
        #expect(hit.doc.sub == "habit · every day")
        guard case .habit(let found)? = queries.target(of: hit.doc) else { Issue.record("not a habit"); return }
        #expect(found.id == h.id)
    }

    @Test func handwritingIsMatchedByTheSameRuleAsEverythingElse() throws {
        let (page, _) = commands.newPage(on: today)
        page.lines = [CaptureLine(text: "start the quokka book", order: 0, page: page),
                      CaptureLine(text: "art class quokka", order: 1, page: page)]
        try context.save()
        let hits = queries.search("art", kinds: [.handwriting], today: today)
        #expect(hits.map(\.doc.title) == ["art class quokka"])
        guard case .page(let p, _)? = queries.target(of: hits[0].doc) else { Issue.record("not a page"); return }
        #expect(p.id == page.id)
    }

    @Test func eventsAreMarkedAsEventsAndSubLinesAreShared() throws {
        let (e, _) = try commands.add(EntryDraft(kind: .event, title: "quokka picnic", day: today, startMinute: 600))
        let hit = try #require(queries.search("quokka picnic", today: today).first)
        #expect(hit.doc.isEvent)
        #expect(hit.doc.sub == SearchWords.sub(entry: e))
        #expect(hit.doc.sub.hasPrefix("event"))
    }
}
#endif
