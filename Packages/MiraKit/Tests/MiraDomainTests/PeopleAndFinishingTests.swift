#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// UX review, Dec 21: B3 (a person's tasks), P16 (checking in), W10 and W11 (finishing a project,
/// progress with milestones), P20 (logging a routine at once).
@MainActor
@Suite("People's check-ins and finishing projects")
struct PeopleAndFinishingTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func person(_ name: String, about: String = "") -> Person {
        let p = Person(name: name, about: about)
        context.insert(p)
        try? context.save()
        return p
    }

    @Test func aPersonsPageHasTheTasksThatNameThem() throws {
        let zoya = person("🌿 zoya")
        let e = Entry(kind: .task, title: "Check in with zoya", day: today)
        context.insert(e)
        try context.save()
        #expect(queries.tasks(about: zoya).map(\.id).contains(e.id))
        #expect(!queries.tasks(about: zoya).contains { $0.title.contains("zoyander") })
    }

    @Test func aNewCheckInIsLinkedToItsPerson() throws {
        let kofi = person("kofi")
        let (e, _) = try commands.add(EntryDraft(kind: .task, title: "🤝 Check in with Kofi", day: today))
        #expect(e.livePeople.map(\.id) == [kofi.id])
        let (other, _) = try commands.add(EntryDraft(kind: .task, title: "buy a lamp", day: today))
        #expect(other.livePeople.isEmpty)
    }

    @Test func checkingInIsRecordedAndUndone() throws {
        let ama = person("ama", about: "friend\nCheck in every 3 days.")
        #expect(queries.checkInPace(with: ama, today: today) == CheckInPace(last: nil, next: today))
        let undo = try commands.checkedIn(with: ama, on: today)
        #expect(undo.message == "Checked in with ama")
        #expect(queries.checkInPace(with: ama, today: today) == CheckInPace(last: today, next: today.adding(days: 3)))
        try undo.revert()
        #expect(queries.checkInPace(with: ama, today: today).last == nil)
    }

    @Test func checkingInTicksTheOneDueToday() throws {
        let nia = person("nia")
        let (due, _) = try commands.add(EntryDraft(kind: .task, title: "Check in with nia", day: today))
        let before = queries.tasks(about: nia).count
        let undo = try commands.checkedIn(with: nia, on: today)
        #expect(due.isDone)
        #expect(queries.tasks(about: nia).count == before)
        try undo.revert()
        #expect(!due.isDone)
    }

    /// Build 13, 1.5: "Delete them too" sends the open tasks to Trash; "Keep them" leaves them.
    @Test func finishingAProjectCanDeleteItsOpenTasks() throws {
        let p = try #require(queries.projects().first { queries.stillOpen(in: $0).tasks > 0 })
        let open = queries.tasks(of: p).filter { $0.status == .open }
        let undo = commands.finish(p, deleteOpen: true)
        #expect(p.status == .done && p.finishedAt != nil)
        #expect(undo.message == "Finished \(p.title.withoutDoneMark) · \(open.count) \(open.count == 1 ? "task" : "tasks") in Trash")
        #expect(open.allSatisfy { $0.deletedAt != nil && $0.status == .open }, "to Trash, never the old let-go state")
        #expect(open.allSatisfy { e in queries.trash().contains { $0 === e } })
        try undo.revert()
        #expect(p.status != .done && p.finishedAt == nil)
        #expect(open.allSatisfy { $0.status == .open && $0.deletedAt == nil })
        _ = commands.finish(p, deleteOpen: false)
        #expect(open.allSatisfy { $0.status == .open && $0.deletedAt == nil })
    }

    /// A task let go before build 13 can still be put back.
    @Test func aTaskLetGoEarlierCanBePutBack() throws {
        let p = try #require(queries.projects().first { queries.stillOpen(in: $0).tasks > 0 })
        let e = try #require(queries.tasks(of: p).first { $0.status == .open })
        _ = commands.letGo(e)
        let back = commands.bringBack(e)
        #expect(back.message == "Put back \(e.title.withoutDoneMark)")
        #expect(e.status == .open)
        try back.revert()
        #expect(e.status == .letGo)
    }

    @Test func whatIsStillOpenReadsPlainly() {
        #expect(FinishWordsProject.stillOpen(milestones: 2, tasks: 5) == "2 milestones and 5 tasks are still open.")
        #expect(FinishWordsProject.stillOpen(milestones: 1, tasks: 0) == "1 milestone is still open.")
        #expect(FinishWordsProject.stillOpen(milestones: 0, tasks: 0) == nil)
        let sheet = FinishWordsProject.sheet(milestones: 1, tasks: 3)
        #expect(sheet?.contains("Delete them too and they go to Trash.") == true && sheet?.contains("in Anytime") == true)
        #expect(sheet?.contains("Let") == false, "no \"let go\" left (build 13, 1.5)")
        #expect(FinishWordsProject.sheet(milestones: 1, tasks: 0) == "1 milestone is still open.")
        #expect(FinishWordsProject.toast("garden", deleted: 0) == "Finished garden")
        #expect(FinishWordsProject.toast("garden", deleted: 1) == "Finished garden · 1 task in Trash")
    }

    @Test func aReachedMilestoneMovesProgress() throws {
        let p = try #require(queries.projects().first { !$0.orderedMilestones.isEmpty && queries.milestoneProgress(of: $0).reached < $0.orderedMilestones.count })
        let before = queries.progress(of: p)
        let m = try #require(p.orderedMilestones.first { !queries.isReached($0) })
        _ = commands.toggleDone(m)
        let after = queries.progress(of: p)
        #expect(after.reached == before.reached + 1)
        #expect(after.fraction > before.fraction)
    }

    @Test func aRoutineIsLoggedAtOnce() throws {
        let r = Routine(title: "night", timeMinute: 1320, steps: [RoutineStep(title: "a"), RoutineStep(title: "b")])
        context.insert(r)
        try context.save()
        _ = commands.toggleStep(r.steps[0], on: today)
        let undo = commands.logRoutine(r, on: today)
        #expect(Set(queries.dayRecord(on: today)?.doneStepIDs ?? []) == Set(r.steps.map(\.id.uuidString)))
        try undo.revert()
        #expect(queries.dayRecord(on: today)?.doneStepIDs == [r.steps[0].id.uuidString])
    }
}
#endif
