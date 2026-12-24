#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Phase 4: notes, people, collections, search, Ask Mira and import, on the Dec 17 world.
@MainActor
@Suite("Library and Ask")
struct LibraryAndAskTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    @Test func pinnedNotesComeFirst() throws {
        let (n, _) = try commands.addNote(title: "Packing list", body: "socks")
        _ = commands.setPinned(n, true)
        #expect(queries.notes().first?.id == n.id)
    }

    @Test func movingANoteToATopicSaysWhereAndUndoes() throws {
        let (n, _) = try commands.addNote(title: "trip", topic: "Ideas")
        let undo = commands.setTopic(n, "  Travel ")
        #expect(n.topic == "Travel")
        #expect(undo.message == "Moved to Travel")
        try undo.revert()
        #expect(n.topic == "Ideas")
        #expect(commands.setTopic(n, "").message == "No topic")
        #expect(n.topic == nil)
    }

    @Test func deletingATopicKeepsItsNotes() throws {
        let (a, _) = try commands.addNote(title: "a", topic: "Zzz scraps")
        let (b, _) = try commands.addNote(title: "b", topic: "Zzz scraps")
        let to = commands.topicAfterDeleting("Zzz scraps")
        #expect(to != nil && to != "Zzz scraps")
        let undo = try commands.deleteTopic("Zzz scraps")
        #expect(undo.message == "Deleted Zzz scraps")
        #expect(a.deletedAt == nil && b.deletedAt == nil)
        #expect(a.topic == to && b.topic == to)
        try undo.revert()
        #expect(a.topic == "Zzz scraps" && b.topic == "Zzz scraps")
        #expect(throws: DomainError.self) { try commands.deleteTopic("nobody has this") }
    }

    @Test func renamingATopicMovesEveryNote() throws {
        _ = try commands.addNote(title: "a", topic: "Ideas")
        _ = try commands.addNote(title: "b", topic: "Ideas")
        let undo = try commands.renameTopic("Ideas", to: "Sparks")
        #expect(queries.notes().filter { $0.topic == "Sparks" }.count >= 2)
        #expect(!queries.notes().contains { $0.topic == "Ideas" })
        try undo.revert()
        #expect(queries.notes().contains { $0.topic == "Ideas" })
    }

    @Test func peopleSortByNextBirthday() throws {
        _ = try commands.addPerson(name: "Later", birthday: MonthDay(month: 6, day: 1))
        _ = try commands.addPerson(name: "Soon", birthday: MonthDay(month: 12, day: 20))
        let names = queries.people(today: today).map(\.name)
        #expect(names.firstIndex(of: "Soon")! < names.firstIndex(of: "Later")!)
        #expect(throws: DomainError.emptyTitle) { try commands.addPerson(name: " ") }
    }

    @Test func finishingAnItemRecordsTheDateAndUndoClearsIt() throws {
        let (c, _) = try commands.addCollection(title: "Books", style: .shelf)
        let (item, _) = try commands.addItem("Beloved", creator: "Toni Morrison", to: c, tags: ["To be read"])
        // As the item sheet's tag chips do.
        let undo = commands.setTags(item, item.tags + ["Completed"])
        #expect(item.isDone)
        #expect(item.finishedAt != nil)
        try undo.revert()
        #expect(item.finishedAt == nil)
        #expect(item.tags == ["To be read"])
    }

    @Test func movingAnItemTakesItsTagsToTheNewCollection() throws {
        let (books, _) = try commands.addCollection(title: "Books", style: .shelf)
        let (films, _) = try commands.addCollection(title: "Films", style: .poster, tags: ["to watch", "watched"])
        let (item, _) = try commands.addItem("Paris, Texas", to: books, tags: ["Favourite"])
        var change = Commands.ItemChange(item)
        change.collection = films
        let undo = try commands.update(item, change)
        #expect(item.collection?.id == films.id)
        #expect(item.tags == ["Favourite"])
        #expect(films.tags == ["to watch", "watched", "Favourite"])
        try undo.revert()
        #expect(item.collection?.id == books.id)
        #expect(films.tags == ["to watch", "watched"])
    }

    @Test func searchFindsEntriesPeopleAndItems() throws {
        let (c, _) = try commands.addCollection(title: "Books", style: .shelf)
        _ = try commands.addItem("The Overstory", to: c)
        #expect(queries.search("overstory", today: today).first?.doc.kind == .collection)
        #expect(!queries.search("design review", today: today).isEmpty)
    }

    @Test func askListsWhatIsLeftToday() {
        let engine = AskEngine(queries: queries, today: today, minute: 14 * 60 + 20)
        let a = engine.answer("What's left today?")
        #expect(a.action == nil)
        #expect(!a.citations.isEmpty)
        #expect(a.text.contains("today"))
    }

    @Test func askAboutAProjectSaysProgressDeadlineAndNextStep() throws {
        let engine = AskEngine(queries: queries, today: today, minute: 14 * 60 + 20)
        let a = engine.answer("what's left for the social club?")
        let club = try #require(queries.projects().first { $0.title == "social club" })
        let p = queries.progress(of: club)
        // The one measure, named (build 14, 5.18), and the year when it isn't this one (5.20).
        let words = try #require(p.words)
        let due = try #require(club.deadline)
        let date = due.year == today.year ? "March 31" : "March 31, \(due.year)"
        #expect(a.text.hasPrefix("Social club is at \(words), and must be done by \(date)."), "build 13, 3.7")
        let next = try #require(queries.nextTask(of: club))
        #expect(a.text.contains("Next up: \(next.title)."))
        #expect(a.citations.map(\.title) == ["social club", next.title])
    }

    @Test func askOffersAMoveAndApplyingItUsesTheCommands() throws {
        let (e, _) = try commands.add(EntryDraft(title: "renew passport", day: today))
        let engine = AskEngine(queries: queries, today: today, minute: 9 * 60)
        let a = engine.answer("move renew passport to tomorrow")
        #expect(a.action == .move(entryID: e.id, to: today.adding(days: 1)))
        let undo = try engine.apply(a.action!, with: commands)
        #expect(e.day == today.adding(days: 1))
        try undo.revert()
        #expect(e.day == today)
    }

    @Test func askAddReadsTheWords() throws {
        let engine = AskEngine(queries: queries, today: today, minute: 9 * 60)
        let a = engine.answer("remind me to call mum tomorrow at 6pm")
        #expect(a.action == .add(text: "call mum tomorrow at 6pm"))
        _ = try engine.apply(a.action!, with: commands)
        #expect(queries.items(on: today.adding(days: 1)).contains { $0.startMinute == 18 * 60 && $0.title.contains("mum") })
    }

    @Test func importPutsEachLineInInbox() throws {
        let before = queries.inbox().count
        let (n, undo) = commands.importLines("- buy stamps\n\n* dentist friday 3pm\n\"quoted, line\"\n")
        #expect(n == 3)
        #expect(queries.inbox().count == before + 3)
        try undo.revert()
        #expect(queries.inbox().count == before)
    }

    @Test func exportHasEverything() throws {
        let export = try MiraFile(everythingIn: context)
        #expect(!(export.tasks + export.events + export.notes).isEmpty)
        #expect(!export.projects.isEmpty)
        #expect(!export.habits.isEmpty)
        // Audit, Dec 18: an export is a backup, so trackers, pages and what she wrote on items are in it.
        #expect(!export.trackers.isEmpty)
        #expect(export.trackers.contains { !$0.log.isEmpty })
        #expect(!export.pages.isEmpty)
        let things = export.collections.flatMap(\.items).compactMap { if case .full(let t) = $0 { t } else { nil } }
        #expect(things.contains { $0.rating != nil || $0.note != nil || !($0.tags ?? []).isEmpty })
        // And Mira reads it back, whole.
        let back = try MiraFile.read(export.data())
        #expect(back.file == export && back.unreadable.isEmpty && back.unknown.isEmpty)
    }
}
#endif

#if canImport(SwiftData)
@MainActor
@Suite("Inbox wording and erased lines")
struct InboxWordingTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }

    @Test func filingSaysWhereItWent() throws {
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: "buy stamps", isAnytime: true))
        e.state = .inbox
        #expect(commands.file(e).message == "Filed to Anytime")
        let (f, _) = try commands.add(EntryDraft(kind: .task, title: "call nan", day: PreviewWorld.today.adding(days: 1)))
        f.state = .inbox
        #expect(commands.file(f).message == "Filed for tomorrow")
    }

    @Test func theChangeDrawerFilesAsSetAndUndoesInOne() throws {
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: "book swap flyer", isAnytime: true))
        e.state = .inbox
        let project = queries.projects().first!
        let undo = try commands.fileAs(e, kind: .event, when: .weekend, project: project, weekStart: .monday)
        #expect(e.kind == .event)
        #expect(e.day?.weekday == .saturday)
        #expect(e.isAnytime == false)
        #expect(e.project?.id == project.id)
        #expect(e.state == .filed)
        #expect(undo.message == "Filed to \(project.title)")
        try undo.revert()
        #expect(e.state == .inbox && e.kind == .task && e.isAnytime && e.project == nil)
        #expect(InboxWhen.nextWeek.day(today: PreviewWorld.today, weekStart: .monday)?.iso == "2026-12-21")
    }

    @Test func duplicateMakesAnOpenCopyAndUndoTakesItAway() throws {
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: "water plants", day: PreviewWorld.today, status: .done, doneAt: Date()))
        let (copy, undo) = try commands.duplicate(e)
        #expect(copy.title == "water plants (copy)")
        #expect(copy.status == .open && copy.day == e.day)
        #expect(undo.message == "Duplicated")
        try undo.revert()
        #expect(copy.deletedAt != nil || copy.modelContext == nil)
    }

    @Test func aLeadingHashIsNotPartOfATag() {
        #expect(Commands.cleanTags(["#horror", " ##cozy ", "Horror", "#"]) == ["horror", "cozy"])
    }

    @Test func anErasedLineAsksAboutItsTask() throws {
        let page = Page(day: PreviewWorld.today)
        context.insert(page)
        let line = CaptureLine(text: "post the parcel", order: 99, page: page)
        var b = LineBounds(x: 0, y: 0, width: 100, height: 20)
        b.erasedAt = Date()
        line.bounds = b
        context.insert(line)
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: "post the parcel", isAnytime: true))
        line.entry = e
        try context.save()
        #expect(queries.erasedButOpen().contains { $0.entry.id == e.id })

        let keep = commands.resolveErased(line, keep: true)
        #expect(keep.message == "Kept the task")
        #expect(e.deletedAt == nil)
        #expect(!queries.erasedButOpen().contains { $0.entry.id == e.id })
        try keep.revert()
        #expect(queries.erasedButOpen().contains { $0.entry.id == e.id })

        let gone = commands.resolveErased(line, keep: false)
        #expect(gone.message == "Deleted the line’s task too")
        #expect(e.deletedAt != nil)
        try gone.revert()
        #expect(e.deletedAt == nil)
    }
}
#endif

#if canImport(SwiftData)
@MainActor
@Suite("Call-outs of Dec 18")
struct CalloutTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }

    @Test func aTaskCanBecomeAHabitOrAProjectAndComeBack() throws {
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: "stretch", isAnytime: true))
        let undo = try commands.turnIntoHabit(e, title: "stretch")
        #expect(undo.message == "Now a habit: stretch")
        #expect(queries.habits().contains { $0.title == "stretch" })
        #expect(e.deletedAt != nil)
        try undo.revert()
        #expect(!queries.habits().contains { $0.title == "stretch" })
        #expect(e.deletedAt == nil)

        let (f, _) = try commands.add(EntryDraft(kind: .note, title: "garden plan", body: "more light"))
        let p = try commands.turnIntoProject(f, title: "garden plan")
        #expect(queries.projects().first { $0.title == "garden plan" }?.why == "more light")
        try p.revert()
        #expect(!queries.projects().contains { $0.title == "garden plan" })
    }

    @Test func askKeepsOutNotesAndPeopleWhenTurnedOff() {
        var engine = AskEngine(queries: queries, today: PreviewWorld.today, minute: 600, readsNotes: false, readsPeople: false)
        #expect(engine.answer("whose birthday is coming up").facts.isEmpty)
        #expect(!engine.answer("book swap").citations.contains { $0.kind == .note })
        engine.readsNotes = true
        #expect(engine.answer("book swap").citations.contains { $0.kind == .note })
    }
}
#endif
