#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Tasks keep Nebula's order inside a milestone (build 8: write 1–5, edit 1–5, publish 1–5
/// came in jumbled), and importing the same backup again puts an older import back in order.
@MainActor
@Suite("Nebula task order")
struct NebulaTaskOrderTests {
    static let today = LocalDay(iso: "2026-12-17")!

    /// Tasks listed out of order in the file; their `order` says write, edit, publish. One has
    /// no `order` and falls back to its place in the file.
    static let fixture = """
    {"version":1,"areas":1,"nebulaBackup":{"version":1,
     "areas":[{"id":"A1","name":"Work","northStar":"","colorHex":"","order":0,"visitCount":0,"createdAt":0}],
     "goals":[{"id":"G1","title":"Book","status":"active","notes":"","order":0,"pinned":false,"createdAt":0,"area":"A1"}],
     "milestones":[{"id":"M1","title":"Draft","notes":"","isDone":false,"durationMinutes":0,"priority":"","recurrenceRule":"","notes":"","excludedDates":[],"completedDates":[],"order":0,"createdAt":0,"goal":"G1"}],
     "tasks":[
      {"id":"T3","title":"publish","isDone":false,"durationMinutes":0,"priority":"","recurrenceRule":"","notes":"","excludedDates":[],"completedDates":[],"order":2,"createdAt":0,"goal":"G1","milestone":"M1"},
      {"id":"T1","title":"write","isDone":false,"durationMinutes":0,"priority":"","recurrenceRule":"","notes":"","excludedDates":[],"completedDates":[],"order":0,"createdAt":0,"goal":"G1","milestone":"M1"},
      {"id":"T2","title":"edit","isDone":false,"durationMinutes":0,"priority":"","recurrenceRule":"","notes":"","excludedDates":[],"completedDates":[],"order":1,"createdAt":0,"goal":"G1","milestone":"M1"},
      {"id":"T4","title":"celebrate","isDone":false,"durationMinutes":0,"priority":"","recurrenceRule":"","notes":"","excludedDates":[],"completedDates":[],"createdAt":0,"goal":"G1","milestone":"M1"}]
    }}
    """

    func backup() throws -> NebulaBackup { try NebulaBackup.read(Data(Self.fixture.utf8)) }
    let groups: Set<NebulaGroup> = [.areas, .projects, .openTasks]

    func titlesInOrder(_ ctx: ModelContext) throws -> [String] {
        try ctx.fetch(FetchDescriptor<Entry>()).filter { $0.milestone?.title == "Draft" && $0.deletedAt == nil }
            .sorted { $0.sortOrder < $1.sortOrder }.map(\.title)
    }

    @Test func tasksComeInInNebulasOrder() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)   // kept: a context doesn't hold it
        let ctx = container.mainContext
        _ = try NebulaImporter(backup: try backup(), commands: PreviewWorld.commands(ctx), today: Self.today).run(groups)
        #expect(try titlesInOrder(ctx) == ["write", "edit", "publish", "celebrate"])
    }

    @Test func importingAgainPutsAnOlderImportBackInOrder() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)   // kept: a context doesn't hold it
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        _ = try NebulaImporter(backup: try backup(), commands: c, today: Self.today).run(groups)
        // As an older build left it: each task stamped with the time it came in, file order.
        let all = try ctx.fetch(FetchDescriptor<Entry>()).filter { $0.milestone?.title == "Draft" }
        let jumbled = ["publish": 5.0, "write": 6, "edit": 7, "celebrate": 8]
        for e in all { e.sortOrder = 800_000_000 + jumbled[e.title]! }
        try ctx.save()
        let count = try ctx.fetchCount(FetchDescriptor<Entry>())

        let again = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
        #expect(again.tasksOutOfOrder == 4)
        #expect(again.everythingAlreadyIn)
        let undo = try again.run(groups)
        #expect(again.summary.reordered == 4)
        #expect(again.summary.total == 0)
        #expect(undo.message == "Put 4 tasks back in Nebula’s order")
        #expect(try titlesInOrder(ctx) == ["write", "edit", "publish", "celebrate"])
        #expect(try ctx.fetchCount(FetchDescriptor<Entry>()) == count, "no doubles")

        try undo.revert()
        #expect(try titlesInOrder(ctx) == ["publish", "write", "edit", "celebrate"])
        #expect(try ctx.fetchCount(FetchDescriptor<Entry>()) == count)

        // In order already: a third import has nothing to put right.
        _ = try NebulaImporter(backup: try backup(), commands: c, today: Self.today).run(groups)
        #expect(NebulaImporter(backup: try backup(), commands: c, today: Self.today).tasksOutOfOrder == 0)
    }
}
#endif
