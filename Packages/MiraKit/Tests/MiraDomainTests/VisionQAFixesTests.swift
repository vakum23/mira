#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Three bugs QA found by reading code (Dec 21).
@MainActor
struct VisionQAFixesTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    var queries: Queries { Queries(context) }
    var commands: Commands { Commands(context: context) }

    @Test func aStepsHabitTagFollowsTheHabit() throws {
        let h = Habit(title: "vitamins", rhythm: .daily)
        context.insert(h)
        let step = RoutineStep(title: "vitamins", habitID: h.id)
        context.insert(Routine(title: "morning", steps: [step]))
        try? context.save()
        #expect(queries.habit(for: step) === h)
        let undo = commands.delete(h)
        #expect(queries.habit(for: step) == nil, "deleted to Trash: no tag")
        try undo.revert()
        #expect(queries.habit(for: step) === h, "Undo brings it back")
        _ = commands.delete(h)
        _ = commands.restore(.habit(h))
        #expect(queries.habit(for: step) === h, "restored from Trash")
        let archived = commands.archive(h)
        #expect(queries.habit(for: step) == nil, "archived: no tag")
        try archived.revert()
        #expect(queries.habit(for: step) === h)
        #expect(queries.habit(for: RoutineStep(title: "stretch")) == nil)
    }

    @Test func undoLeavesATaskMovedSinceWhereItWent() throws {
        let a = Project(title: "Wedding"), b = Project(title: "Move")
        context.insert(a); context.insert(b)
        let kept = Entry(kind: .task, title: "venues", isAnytime: true)
        let moved = Entry(kind: .task, title: "boxes", isAnytime: true)
        for e in [kept, moved] { e.project = a; context.insert(e) }
        try? context.save()
        let undo = commands.delete(a, tasks: .keep)
        #expect(kept.project == nil && moved.project == nil)
        moved.project = b
        try? context.save()
        try undo.revert()
        #expect(a.deletedAt == nil)
        #expect(kept.project === a, "a task still pointing nowhere goes back")
        #expect(moved.project === b, "the one moved before Undo stays in its new project")
    }

    /// Trash can't bring kept tasks back without a stored list, so the sheet says so.
    @Test func theDeleteSheetsSayWhatTrashBringsBack() {
        #expect(DeleteWords.project(tasks: 3).contains("comes back from Trash without them"))
        #expect(DeleteWords.project(tasks: 1).contains("without it."))
        #expect(DeleteWords.area(projects: 2).contains("comes back empty"))
        #expect(DeleteWords.area(projects: 0).contains("comes back empty"))
    }
}
#endif
