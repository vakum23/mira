#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Every command and its Undo, against the prototype's Dec 17 world in memory.
@MainActor
@Suite("Commands and Undo")
struct CommandTests {
    let container: ModelContainer
    let context: ModelContext
    let commands: Commands
    let queries: Queries
    let today = PreviewWorld.today

    init() {
        container = PreviewWorld.makeContainer()
        context = container.mainContext
        commands = PreviewWorld.commands(context)
        queries = Queries(context)
    }

    func item(_ title: String, on day: LocalDay? = nil) -> DayItem? {
        queries.items(on: day ?? today).first { $0.title == title }
    }

    func entry(_ title: String) -> Entry {
        try! context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.title == title })).first!
    }

    @Test func todayMatchesThePrototype() {
        let titles = queries.items(on: today).map(\.title)
        #expect(titles.first == "work from home")
        #expect(titles.contains("bible study"))
        #expect(titles.contains("cat food for nebula"))
        #expect(!titles.contains("mistakes log template"))
        #expect(!titles.contains { $0 == "muay thai" })
    }

    @Test func repeatsLandOnTheRightDays() {
        let monday = LocalDay(iso: "2026-12-21")!
        #expect(item("muay thai", on: monday) != nil)
        #expect(item("team standup", on: monday) != nil)
        #expect(item("team standup", on: LocalDay(iso: "2026-12-19")!) == nil)
    }

    @Test func addRefusesAnEmptyTitle() {
        #expect(throws: DomainError.emptyTitle) {
            try commands.add(EntryDraft(title: "   ", day: today))
        }
    }

    @Test func addAndUndo() throws {
        let (_, undo) = try commands.add(EntryDraft(title: "walk at 4pm", day: today, startMinute: 16 * 60))
        #expect(item("walk at 4pm")?.startMinute == 16 * 60)
        try undo.revert()
        #expect(item("walk at 4pm") == nil)
    }

    @Test func addingFromADayFilesToThatDay() throws {
        let friday = today.adding(days: 1)
        try commands.add(EntryDraft(title: "call the venue", day: friday))
        #expect(item("call the venue") == nil)
        #expect(item("call the venue", on: friday) != nil)
    }

    @Test func toggleDoneAndUndo() throws {
        let cat = entry("cat food for nebula")
        let undo = commands.toggleDone(cat)
        #expect(cat.isDone)
        #expect(cat.doneAt != nil)
        try undo.revert()
        #expect(!cat.isDone)
        #expect(cat.doneAt == nil)
    }

    @Test func togglingARepeatOnlyChangesThatDay() throws {
        let standup = entry("team standup")
        _ = commands.toggleDone(standup, on: today)
        #expect(item("team standup")?.isDone == true)
        #expect(item("team standup", on: today.adding(days: 1))?.isDone == false)
        #expect(standup.status == .open)
    }

    @Test func editingARepeatThisDayOnly() throws {
        let bible = entry("bible study")
        var draft = EntryDraft(bible)
        draft.startMinute = 19 * 60
        draft.title = "bible study at Kemi's"
        let undo = try commands.save(bible, draft: draft, scope: .thisDayOnly, day: today)

        #expect(item("bible study at Kemi's")?.startMinute == 19 * 60)
        let nextWeek = today.adding(days: 7)
        #expect(item("bible study", on: nextWeek)?.startMinute == Int(18.25 * 60))

        try undo.revert()
        #expect(item("bible study")?.startMinute == Int(18.25 * 60))
    }

    @Test func editingARepeatEveryTime() throws {
        let bible = entry("bible study")
        var draft = EntryDraft(bible)
        draft.startMinute = 19 * 60
        _ = try commands.save(bible, draft: draft, scope: .everyTime, day: today)
        #expect(item("bible study", on: today.adding(days: 7))?.startMinute == 19 * 60)
    }

    @Test func switchingKindKeepsTheItem() throws {
        let dress = entry("wedding guest dress")
        var draft = EntryDraft(dress)
        draft.kind = .event
        draft.startMinute = 11 * 60
        _ = try commands.save(dress, draft: draft)
        #expect(item("wedding guest dress")?.kind == .event)
    }

    @Test func toastsNameWhatMovedOrWasLetGo() throws {
        let dress = entry("wedding guest dress")
        #expect(commands.letGo(dress).message == "Let go of wedding guest dress")
        let later = today.adding(days: 3)
        #expect(commands.move(dress, to: .day(later)).message.hasPrefix("wedding guest dress · moved to "))
        #expect(commands.move(dress, to: .day(today)).message == "Moved to today")
        #expect(commands.move(dress, to: .anytime).message == "Moved to Anytime")
    }

    @Test func dayRitualToastsAndUndo() throws {
        let dismiss = commands.dismissStart(today)
        #expect(dismiss.message == "Start the day dismissed")
        try dismiss.revert()
        let start = commands.startDay(today, intention: "  slow morning ")
        #expect(start.message == "Day started")
        try start.revert()
    }

    @Test func moveToFridayAndUndo() throws {
        let dress = entry("wedding guest dress")
        let friday = today.adding(days: 1)
        let undo = commands.move(dress, to: .day(friday))
        #expect(undo.message == "wedding guest dress · moved to tomorrow")
        #expect(item("wedding guest dress") == nil)
        #expect(item("wedding guest dress", on: friday) != nil)
        try undo.revert()
        #expect(item("wedding guest dress") != nil)
    }

    @Test func movingOneOccurrenceLeavesTheSeries() throws {
        let church = entry("church")
        let sunday = LocalDay(iso: "2026-12-20")!
        let saturday = sunday.adding(days: -1)
        _ = commands.move(church, to: .day(saturday), scope: .thisDayOnly, from: sunday)
        #expect(item("church", on: sunday) == nil)
        #expect(item("church", on: saturday) != nil)
        #expect(item("church", on: sunday.adding(days: 7)) != nil)
    }

    @Test func deletingOneDayOfARepeatKeepsTheSeries() throws {
        let church = entry("church")
        let sunday = LocalDay(iso: "2026-12-20")!
        let undo = commands.deleteOccurrence(church, on: sunday)
        #expect(undo.message == "Removed from this day")
        #expect(item("church", on: sunday) == nil)
        #expect(item("church", on: sunday.adding(days: 7)) != nil)
        #expect(church.deletedAt == nil)
        try undo.revert()
        #expect(item("church", on: sunday) != nil)
        #expect(commands.delete(church).message == "Deleted church · in Trash")
    }

    @Test func moveToAnytime() {
        let dress = entry("wedding guest dress")
        _ = commands.move(dress, to: .anytime)
        #expect(queries.anytime().contains { $0 === dress })
        #expect(item("wedding guest dress") == nil)
    }

    @Test func letGoAndUndo() throws {
        let dress = entry("wedding guest dress")
        let undo = commands.letGo(dress)
        #expect(item("wedding guest dress") == nil)
        try undo.revert()
        #expect(item("wedding guest dress") != nil)
    }

    @Test func deleteRestoreAndTrash() throws {
        let dress = entry("wedding guest dress")
        let undo = commands.delete(dress)
        #expect(item("wedding guest dress") == nil)
        #expect(queries.trash().contains { $0 === dress })
        try undo.revert()
        #expect(item("wedding guest dress") != nil)

        _ = commands.delete(dress)
        _ = commands.restore(dress)
        #expect(item("wedding guest dress") != nil)
    }

    @Test func emptyTrashWaitsForTheToast() throws {
        let dress = entry("wedding guest dress")
        _ = commands.delete(dress)
        let undo = commands.emptyTrash()
        #expect(queries.trash().isEmpty)
        try undo.revert()
        #expect(queries.trash().count == 1)

        _ = commands.emptyTrash()
        commands.commitPendingPurge()
        let gone = try context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.title == "wedding guest dress" }))
        #expect(gone.isEmpty)
    }

    @Test func inboxFileAll() throws {
        let count = queries.inbox().count
        #expect(count == 7)
        let undo = commands.fileAll(queries.inbox())
        #expect(queries.inbox().isEmpty)
        try undo.revert()
        #expect(queries.inbox().count == count)
    }

    @Test func projectProgressIsDerived() throws {
        let stars = queries.projects().first { $0.title == "Of All the Stars" }!
        let before = queries.progress(of: stars)
        #expect(before.nextStep == "draft ch 7")

        _ = commands.toggleDone(entry("draft ch 7"))
        let after = queries.progress(of: stars)
        #expect(after.done == before.done + 1)
        #expect(after.nextStep == "draft ch 8")
    }

    @Test func focusProjectsComeFirst() {
        let list = queries.projects()
        let firstUnfocused = list.firstIndex { !$0.isFocus }!
        let leading = list[..<firstUnfocused].allSatisfy { $0.isFocus }
        #expect(leading)
    }

    @Test func habitLogTogglesAndUndoes() throws {
        let spanish = queries.habits().first { $0.title == "spanish lesson" }!
        #expect(queries.stats(for: spanish, today: today).streak == 16)
        let undo = commands.log(spanish, on: today)
        #expect(queries.stats(for: spanish, today: today).streak == 17)
        try undo.revert()
        #expect(!queries.stats(for: spanish, today: today).isDoneToday)
    }

    @Test func deadlinesAreSoonestFirst() {
        let range = today...today.adding(days: 60)
        let titles = queries.deadlines(in: range).map(\.title)
        #expect(titles.first == "stay")
        #expect(titles.contains("Puerto Rico trip"))
    }
}
#endif
