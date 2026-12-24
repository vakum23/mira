#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
@testable import MiraFeatures
import MiraPreviewData
import MiraDesign

/// Build 14, 5.19: done tasks come in by default, so a project shows what's finished, and a
/// second import of the same file adds what's missing without doubles (matched by Nebula id).
/// Made-up data only.
@MainActor
struct NebulaDoneTasksTests {
    static let today = NebulaImportTests.today

    /// The shared fixture plus done tasks under the project and its milestone.
    static let fixture: String = NebulaImportTests.fixture.replacingOccurrences(of: "\"tasks\":[", with: """
    "tasks":[
      {"id":"D1","title":"choose the brushes","isDone":true,"completedAt":\(NebulaImportTests.t("2026-12-01")),"durationMinutes":0,"priority":"","recurrenceRule":"","notes":"","order":5,"createdAt":0,"excludedDates":[],"completedDates":[],"goal":"G1","milestone":"M1"},
      {"id":"D2","title":"measure the walls","isDone":true,"completedAt":\(NebulaImportTests.t("2026-12-02")),"durationMinutes":0,"priority":"","recurrenceRule":"","notes":"","order":6,"createdAt":0,"excludedDates":[],"completedDates":[],"goal":"G1"},
    """)
    func backup() throws -> NebulaBackup { try NebulaBackup.read(Data(Self.fixture.utf8)) }
    var defaults: Set<NebulaGroup> { Set(NebulaGroup.allCases.filter(\.onByDefault)) }

    func tasks(_ ctx: ModelContext) -> [Entry] {
        ((try? ctx.fetch(FetchDescriptor<Entry>())) ?? []).filter { $0.nebulaID != nil && $0.kind == .task && $0.deletedAt == nil }
    }

    @Test func doneTasksAreOnByDefaultAndPastEventsAndChatsStayOff() {
        #expect(NebulaGroup.doneTasks.onByDefault)
        #expect(!NebulaGroup.chats.onByDefault)
        #expect(!NebulaGroup.pastEvents.onByDefault)
    }

    @Test func importingOffThenOnBringsTheMissingDoneTasksOnceInTheirProjectAndMilestone() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)

        // First import with done tasks off: none of them come in.
        let first = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
        #expect(first.counts()[.doneTasks] == 3)
        _ = try first.run(defaults.subtracting([.doneTasks]))
        let afterFirst = tasks(ctx)
        #expect(!afterFirst.contains { ["D1", "D2", "T4"].contains($0.nebulaID ?? "") })
        let openBefore = afterFirst.count

        // Second import of the same file, defaults (done tasks on): only the missing ones are offered.
        let second = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
        let offered = second.counts()
        #expect(offered[.doneTasks] == 3)
        #expect(offered[.openTasks] == 0 && offered[.projects] == 0)
        #expect(second.alreadyInCount > 0)
        _ = try second.run(defaults)
        #expect(second.summary.filed[.doneTasks] == 3)

        let all = tasks(ctx)
        let ids = all.compactMap(\.nebulaID)
        #expect(ids.count == Set(ids).count, "no doubles by Nebula id")
        #expect(all.count == openBefore + 3)

        let project = try #require(Queries(ctx).projects().first { $0.nebulaID == "G1" })
        let milestone = try #require(((try? ctx.fetch(FetchDescriptor<Milestone>())) ?? []).first { $0.nebulaID == "M1" })
        let d1 = try #require(all.first { $0.nebulaID == "D1" })
        let d2 = try #require(all.first { $0.nebulaID == "D2" })
        let t4 = try #require(all.first { $0.nebulaID == "T4" })
        #expect(d1.status == .done && d1.project === project && d1.milestone === milestone)
        #expect(d2.status == .done && d2.project === project && d2.milestone == nil)
        // A done task with no project comes in too: the whole group is on.
        #expect(t4.status == .done && t4.project == nil)

        // A third import finds nothing left to bring.
        let third = NebulaImporter(backup: try backup(), commands: c, today: Self.today)
        #expect(third.counts()[.doneTasks] == 0 && third.counts()[.openTasks] == 0)
    }

    @Test func withProjectsOffTheSecondImportStillFilesDoneTasksUnderTheirMilestone() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let ctx = container.mainContext
        let c = PreviewWorld.commands(ctx)
        _ = try NebulaImporter(backup: try backup(), commands: c, today: Self.today).run(defaults.subtracting([.doneTasks]))
        _ = try NebulaImporter(backup: try backup(), commands: c, today: Self.today).run([.doneTasks])
        let d1 = try #require(tasks(ctx).first { $0.nebulaID == "D1" })
        #expect(d1.project?.nebulaID == "G1" && d1.milestone?.nebulaID == "M1")
    }

    @Test func theReviewSaysWhyDoneTasksComeIn() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let session = MiraSession(context: container.mainContext, today: { Self.today },
                                  defaults: UserDefaults(suiteName: "nebula-done-\(UUID())")!)
        let job = ImportJob.nebula(try backup(), madeAt: nil, session: session)
        let row = try #require(job.rows.first { $0.id == NebulaGroup.doneTasks.rawValue })
        #expect(row.onByDefault && row.count == 3)
        #expect(row.detail == "So your projects show what you’ve finished")
        #expect(job.allOn.contains(NebulaGroup.doneTasks.rawValue))
    }

    /// "All in." after a second import: rows say "new", and one line says what was already there.
    @Test func aSecondImportsSummaryWordsWhatCameInAsNew() throws {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let session = MiraSession(context: container.mainContext, today: { Self.today },
                                  defaults: UserDefaults(suiteName: "nebula-done-\(UUID())")!)
        // First import: plain words, no "already" line.
        let first = ImportJob.nebula(try backup(), madeAt: nil, session: session)
        for s in first.steps(first.allOn.subtracting([NebulaGroup.doneTasks.rawValue])) { s.run() }
        _ = try first.finish()
        let firstLanded = first.landed()
        #expect(!firstLanded.contains { $0.what.contains("new ") })
        #expect(!firstLanded.contains { $0.place == "Already in Mira" })

        let second = ImportJob.nebula(try backup(), madeAt: nil, session: session)
        for s in second.steps(second.allOn) { s.run() }
        _ = try second.finish()
        let landed = second.landed()
        let tasks = try #require(landed.first { $0.place == "Tasks" })
        #expect(tasks.what.hasPrefix("3 new tasks"))
        let already = try #require(landed.first { $0.place == "Already in Mira" })
        #expect(already.what.hasSuffix("things from your last import, left as they were"))
        #expect(ImportJob.alreadyThereWords(1) == "1 thing from your last import, left as they were")
    }

    /// 5.13: the review and its button name routines as routines, with or without new things.
    func repairJob(tasks: Int, routines: Int) -> ImportJob {
        let job = ImportJob(.nebula)
        job.repairs = tasks + routines
        let fixRoutines = routines == 1 ? "1 routine" : "\(routines) routines"
        job.repairWords = routines == 0 ? NebulaImporter.reorderedWords(tasks)
            : tasks == 0 ? "Fix \(fixRoutines)" : "Fix \(fixRoutines) and put \(ImportJob.plural(tasks, "task", "tasks")) back in order"
        job.fixWords = NebulaImporter.repairWords(tasks: tasks, routines: routines)
        job.repairTail = routines == 0 ? "put \(ImportJob.plural(tasks, "task", "tasks")) back in order"
            : tasks == 0 ? "fix \(fixRoutines)" : "fix \(fixRoutines) and put \(ImportJob.plural(tasks, "task", "tasks")) back in order"
        return job
    }

    @Test func routinesOnlyNameRoutines() {
        let job = repairJob(tasks: 0, routines: 15)
        #expect(job.buttonWords(chosen: 15) == "Fix 15 routines")
        #expect(job.fixWords == "gives 15 routines their steps and days back")
        #expect(!job.fixWords.contains("task") && !job.buttonWords(chosen: 15).contains("task"))
    }

    @Test func tasksOnlyNameTasks() {
        let job = repairJob(tasks: 18, routines: 0)
        #expect(job.buttonWords(chosen: 18) == "Put 18 tasks back in Nebula’s order")
        #expect(job.fixWords == "puts 18 tasks back in Nebula’s order")
        #expect(job.buttonWords(chosen: 21) == "Import 3 and put 18 tasks back in order")
    }

    @Test func routinesPlusNewThingsSayBoth() {
        let job = repairJob(tasks: 0, routines: 15)
        #expect(job.buttonWords(chosen: 20) == "Import 5 and fix 15 routines")
        #expect(!job.buttonWords(chosen: 20).contains("task"))
        #expect(repairJob(tasks: 0, routines: 0).buttonWords(chosen: 1) == "Import 1 thing")
        #expect(repairJob(tasks: 0, routines: 0).buttonWords(chosen: 0) == "Turn something on to import")
    }

    /// 5.13: the Data page says where the repair is, before any file is chosen.
    @Test func theDataPageSaysHowToFixRoutines() {
        #expect(DataSettings.nebulaAgainWords.contains("fix routines"))
        #expect(DataSettings.removeNebulaTitle == "Remove Nebula’s things")
    }
}
#endif
