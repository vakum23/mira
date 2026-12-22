#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraServices
import MiraPreviewData

/// One pass over a whole planner: every project's Next step, "N of M" and Nebula order, and
/// the next 14 days' counts on Today, the schedule and Calendar.
///
/// Without `MIRA_REAL_BACKUP` it runs on the demo world, with the test Nebula fixture imported
/// on top. With `MIRA_REAL_BACKUP=/path/to/nebula-backup.json` it imports that backup into an
/// empty in-memory store instead. It prints counts only, never names.
@MainActor
@Suite("Data consistency")
struct DataConsistencyTests {
    struct Tally: CustomStringConvertible {
        var projects = 0, milestones = 0, tasks = 0, days = 0
        var nextStepWrong = 0, nextStepDisagrees = 0, countWrong = 0, orderWrong = 0, dayWrong = 0
        var dayOpen = 0, dayDone = 0, daySchedule = 0, dayHeadline = 0, openGap = 0, doneGap = 0, scheduleGap = 0
        var outOfOrder = 0
        var description: String {
            "projects \(projects), milestones \(milestones), tasks \(tasks), days \(days); "
                + "mismatches: next step not earliest \(nextStepWrong), next step differs from progress \(nextStepDisagrees), "
                + "N of M \(countWrong), milestones out of Nebula order \(orderWrong), day counts \(dayWrong) (open \(dayOpen) off by \(openGap), done \(dayDone) off by \(doneGap), schedule \(daySchedule) off by \(scheduleGap), headline \(dayHeadline)); "
                + "tasksOutOfOrder after a fresh import \(outOfOrder)"
        }
    }

    @Test func aWholePlannerAddsUp() throws {
        let path = ProcessInfo.processInfo.environment["MIRA_REAL_BACKUP"]
        let real = path.map { !$0.isEmpty } ?? false
        let container = real ? try MiraStoreFactory.makeContainer(.preview) : PreviewWorld.makeContainer()
        let ctx = container.mainContext
        let today = real ? LocalDay.today() : PreviewWorld.today
        let commands = Commands(context: ctx, today: { today })
        let data = real ? try Data(contentsOf: URL(fileURLWithPath: path!)) : Data(NebulaImportTests.fixture.utf8)
        let backup = try NebulaBackup.read(data)
        var groups = Set(NebulaGroup.allCases.filter(\.onByDefault))
        groups.insert(.doneTasks)
        _ = try NebulaImporter(backup: backup, commands: commands, today: today).run(groups)

        let q = Queries(ctx)
        var t = Tally()
        t.outOfOrder = NebulaImporter(backup: backup, commands: commands, today: today).tasksOutOfOrder

        // Nebula's order for each task: its `order`, else its place in the file.
        var nebulaOrder: [String: Double] = [:]
        for (i, task) in (backup.tasks ?? []).enumerated() {
            if let id = task.id, nebulaOrder[id] == nil { nebulaOrder[id] = Double(task.order ?? i) }
        }
        let allTasks = try ctx.fetch(FetchDescriptor<Entry>()).filter { $0.deletedAt == nil && $0.kind == .task }

        for project in q.projects() {
            t.projects += 1
            let mine = allTasks.filter { $0.project?.id == project.id }
            t.tasks += mine.count

            // "N of M" from the store itself, not from the project's own list.
            let counted = mine.filter { $0.status != .letGo }
            let progress = q.progress(of: project, today: today)
            if progress.done != counted.filter(\.isDone).count || progress.total != counted.count { t.countWrong += 1 }

            // Next step: an open task, and none open in its group is dated before it; an undated
            // one only when nothing in its group has a date.
            let next = q.nextTask(of: project, today: today)
            if progress.nextStep != next?.title { t.nextStepDisagrees += 1 }
            if let next {
                func when(_ e: Entry) -> LocalDay? { e.isRepeating ? q.nextOpenDay(of: e, from: today) : e.day }
                let group = mine.filter { $0.status == .open && $0.liveMilestone?.id == next.liveMilestone?.id }
                let earlier = group.contains { e in
                    guard let d = when(e) else { return false }
                    guard let n = when(next) else { return true }
                    return d < n
                }
                if next.status != .open || earlier { t.nextStepWrong += 1 }
            }

            // Inside each milestone (and the loose tasks), hand order follows Nebula's order.
            let groupsByMilestone = Dictionary(grouping: q.orderedTasks(of: project)) { $0.liveMilestone?.id }
            t.milestones += groupsByMilestone.keys.compactMap { $0 }.count
            for (_, list) in groupsByMilestone {
                let orders = list.compactMap { $0.nebulaID.flatMap { nebulaOrder[$0] } }
                if orders != orders.sorted() { t.orderWrong += 1 }
            }
        }

        // The next 14 days: Today's list, the schedule and Calendar's day read one count.
        for n in 0..<14 {
            let day = today.adding(days: n)
            t.days += 1
            let listed = q.items(on: day).filter { $0.kind == .task }
            let summary = q.daySummary(on: day, calendar: [])
            // Every line the timeline draws for a task: a repeating task is a `.loop` line, not a
            // `.task` one, and a task of 4 hours or more is a band, not a timed row. Counting only
            // `.task` rows (before Dec 21) left every repeating task out of the timeline's side, so
            // the two looked 10 apart when Today and Calendar both said the same "N to do".
            let isTask: (TimelineLine) -> Bool = { $0.rowKind == .task || $0.rowKind == .loop }
            let rows = (summary.bands + summary.timed + summary.anyTime + summary.ticked).filter(isTask)
            let openRows = rows.filter { !$0.done }.count
            let doneRows = rows.filter(\.done).count
            let timedOpen = listed.filter { !$0.isDone && $0.startMinute != nil }.count
            let scheduleOpen = (summary.bands + summary.timed).filter { isTask($0) && !$0.done }.count
            let openListed = listed.filter { !$0.isDone }.count, doneListed = listed.filter(\.isDone).count
            // Close out's and the Watch's "N of M done".
            let closeOut = q.taskCount(on: day)
            // The words both screens show come from `toDo`/`done`, so they must match the list too.
            let headlineOK = summary.toDo == openListed && summary.done == doneListed
                && closeOut.done == doneListed && closeOut.total == openListed + doneListed
                && (summary.toDo == 0 || summary.headline.contains("\(summary.toDo) to do"))
            if openRows != openListed { t.dayOpen += 1; t.openGap += abs(openRows - openListed) }
            if doneRows != doneListed { t.dayDone += 1; t.doneGap += abs(doneRows - doneListed) }
            if scheduleOpen != timedOpen { t.daySchedule += 1; t.scheduleGap += abs(scheduleOpen - timedOpen) }
            if !headlineOK { t.dayHeadline += 1 }
            if openRows != openListed || doneRows != doneListed || scheduleOpen != timedOpen || !headlineOK { t.dayWrong += 1 }
        }

        print("Data consistency (\(real ? "real backup" : "demo world")): \(t)")
        #expect(t.projects > 0)
        #expect(t.nextStepWrong == 0)
        #expect(t.nextStepDisagrees == 0)
        #expect(t.countWrong == 0)
        #expect(t.orderWrong == 0)
        #expect(t.dayWrong == 0, "\(t)")
        #expect(t.outOfOrder == 0)
    }
}
#endif
