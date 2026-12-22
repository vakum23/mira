#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Nebula routines (Dec 21): every Nebula routine step is a habit. Under "Steps only" each comes
/// in as a step in every routine that uses it, the routine keeps its days, the days a step was
/// checked stay checked, and importing again repairs what an older build brought in.
@MainActor
@Suite("Nebula routines")
struct NebulaRoutineTests {
    static let today = LocalDay(iso: "2026-12-17")!   // a Thursday
    static func secs(_ iso: String) -> Int {
        Int(LocalDay(iso: iso)!.date(calendar: .current).timeIntervalSince1970) + 12 * 3600
    }

    /// Made up: "glow drops" is a step in three routines, "stretch" is a habit of its own, and
    /// "Empty shelf" has no steps.
    static var fixture: String { """
    {"version":1,"nebulaBackup":{"version":1,"areas":[],
     "habits":[
      {"id":"H1","title":"glow drops","recurrenceRule":"daily","completedDates":[\(secs("2026-12-10"))],"createdAt":0},
      {"id":"H2","title":"rinse","recurrenceRule":"daily","completedDates":[],"createdAt":0},
      {"id":"H9","title":"stretch","recurrenceRule":"daily","completedDates":[\(secs("2026-12-16"))],"createdAt":0}],
     "routines":[
      {"id":"R2","title":"Night skin 🌙","recurrenceRule":"custom:1:week:127","createdAt":0},
      {"id":"R3","title":"Sunday reset","recurrenceRule":"custom:2:week:64","createdAt":\(secs("2026-12-13"))},
      {"id":"R1","title":"Morning skin","recurrenceRule":"custom:1:week:5","createdAt":0},
      {"id":"R4","title":"Empty shelf","recurrenceRule":"monthdays:1,15","createdAt":0}],
     "routineSteps":[
      {"id":"S1","order":1,"routine":"R1","habit":"H1","completedDates":[\(secs("2026-12-14"))]},
      {"id":"S0","order":0,"routine":"R1","habit":"H2","completedDates":[]},
      {"id":"S2","order":0,"routine":"R2","habit":"H1","completedDates":[\(secs("2026-12-15")),\(secs("2026-12-16"))]},
      {"id":"S3","order":0,"routine":"R3","habit":"H1","completedDates":[]}]
    }}
    """ }

    let groups: Set<NebulaGroup> = [.habits, .routines]

    func store() throws -> (ModelContainer, ModelContext, Commands) {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let ctx = container.mainContext
        for r in try ctx.fetch(FetchDescriptor<Routine>()) { ctx.delete(r) }
        for h in try ctx.fetch(FetchDescriptor<Habit>()) { ctx.delete(h) }
        for d in try ctx.fetch(FetchDescriptor<DayRecord>()) { ctx.delete(d) }
        try ctx.save()
        return (container, ctx, PreviewWorld.commands(ctx))
    }

    func importer(_ c: Commands) throws -> NebulaImporter {
        NebulaImporter(backup: try NebulaBackup.read(Data(Self.fixture.utf8)), commands: c, today: Self.today)
    }

    func routine(_ ctx: ModelContext, _ nebula: String) throws -> Routine {
        try #require(try ctx.fetch(FetchDescriptor<Routine>()).first { $0.nebulaID == nebula && $0.deletedAt == nil })
    }

    // MARK: Days

    @Test func nebulaRepeatsBecomeRoutineDays() {
        let since = LocalDay(iso: "2026-12-13")!   // a Sunday
        let monWed = RoutineDays.nebula("custom:1:week:5", since: since)
        #expect(monWed?.weekdays == [.monday, .wednesday])
        #expect(monWed?.isDue(on: LocalDay(iso: "2026-12-14")!) == true)
        #expect(monWed?.isDue(on: LocalDay(iso: "2026-12-17")!) == false)
        let otherSunday = RoutineDays.nebula("custom:2:week:64", since: since)
        #expect(otherSunday?.isDue(on: since) == true)
        #expect(otherSunday?.isDue(on: LocalDay(iso: "2026-12-20")!) == false)
        #expect(otherSunday?.isDue(on: LocalDay(iso: "2026-12-27")!) == true)
        #expect(otherSunday?.label == "Every other Sun")
        let twice = RoutineDays.nebula("monthdays:1,15", since: since)
        #expect(twice?.monthDays == [1, 15])
        #expect(twice?.isDue(on: LocalDay(iso: "2027-01-01")!) == true)
        #expect(twice?.isDue(on: LocalDay(iso: "2027-01-15")!) == true)
        #expect(twice?.isDue(on: LocalDay(iso: "2027-01-16")!) == false)
        #expect(twice?.label == "1st and 15th")
        #expect(RoutineDays.nebula("daily", since: since) == nil)
        #expect(RoutineDays.nebula("custom:1:week:127", since: since) == nil)
        #expect(RoutineDays.nebula("", since: since) == nil)
    }

    @Test func titlesSayWhereInTheDay() {
        #expect(RoutineDays.part(of: "Morning skin") == .morning)
        #expect(RoutineDays.part(of: "AM routine") == .morning)
        #expect(RoutineDays.part(of: "☀️ start") == .morning)
        #expect(RoutineDays.part(of: "Night skin 🌙") == .evening)
        #expect(RoutineDays.part(of: "PM wind down") == .evening)
        #expect(RoutineDays.part(of: "Sunday reset") == .midday)
        #expect(RoutineDays.part(of: "Amber lamp") == .midday)   // "am" only as a word
    }

    // MARK: Import

    @Test func aSharedStepIsInEveryRoutineAndOnlyRealHabitsAreHabits() throws {
        let (container, ctx, c) = try store()
        _ = container
        let imp = try importer(c)
        #expect(imp.counts()[.habits] == 1)
        _ = try imp.run(groups)
        for id in ["R1", "R2", "R3"] {
            #expect(try routine(ctx, id).steps.contains { $0.title == "glow drops" && $0.habitID == nil }, "\(id)")
        }
        #expect(try routine(ctx, "R1").steps.map(\.title) == ["rinse", "glow drops"])
        #expect(Queries(ctx).habits().map(\.title) == ["stretch"])
        #expect(Queries(ctx).routines().count == 4)
    }

    @Test func routinesKeepTheirDaysAndMorningComesBeforeNight() throws {
        let (container, ctx, c) = try store()
        _ = container
        _ = try importer(c).run(groups)
        #expect(try routine(ctx, "R2").days == nil)
        #expect(try routine(ctx, "R1").days?.weekdays == [.monday, .wednesday])
        let order = Queries(ctx).routines().map(\.title)
        #expect(order.firstIndex(of: "Morning skin")! < order.firstIndex(of: "Night skin 🌙")!)
        #expect(order.last == "Night skin 🌙")
        // Thursday: Morning skin (Mon, Wed) isn't for today; Night skin is every day.
        let due = Queries(ctx).routineProgress(on: Self.today).map(\.routine.title)
        #expect(due.contains("Night skin 🌙") && !due.contains("Morning skin"))
    }

    @Test func anEmptyRoutineStillShows() throws {
        let (container, ctx, c) = try store()
        _ = container
        _ = try importer(c).run(groups)
        let all = Queries(ctx).routineProgress(on: Self.today, everyDay: true)
        let empty = try #require(all.first { $0.routine.title == "Empty shelf" })
        #expect(empty.total == 0)
        #expect(all.count == 4)
    }

    @Test func daysAStepWasCheckedStayChecked() throws {
        let (container, ctx, c) = try store()
        _ = container
        _ = try importer(c).run(groups)
        let night = try routine(ctx, "R2").steps[0].id.uuidString
        let morning = try routine(ctx, "R1").steps[1].id.uuidString
        let q = Queries(ctx)
        #expect(q.dayRecord(on: LocalDay(iso: "2026-12-15")!)?.doneStepIDs.contains(night) == true)
        #expect(q.dayRecord(on: LocalDay(iso: "2026-12-16")!)?.doneStepIDs.contains(night) == true)
        #expect(q.dayRecord(on: LocalDay(iso: "2026-12-14")!)?.doneStepIDs.contains(morning) == true)
        #expect(q.dayRecord(on: LocalDay(iso: "2026-12-14")!)?.doneStepIDs.contains(night) != true)
    }

    // MARK: Repair

    /// As build 9 left it: every step a habit, steps with their own ids, every routine every day.
    func olderImport(_ ctx: ModelContext, _ c: Commands) throws -> (habit: Habit, oldStep: RoutineStep) {
        _ = try importer(c).run(groups)
        let drops = try c.makeHabit(title: "glow drops", rhythm: .daily)
        drops.nebulaID = "H1"
        ctx.insert(HabitLog(day: LocalDay(iso: "2026-12-12")!, habit: drops))
        var oldStep = RoutineStep(title: "glow drops", habitID: drops.id)
        for r in try ctx.fetch(FetchDescriptor<Routine>()) {
            r.days = nil
            r.sortOrder = 50
            r.steps = r.nebulaID == "R2" ? [oldStep] : []
            drops.routine = r
        }
        oldStep = try routine(ctx, "R2").steps[0]
        // Checked in Mira, on build 9, after that import.
        let record = DayRecord(day: Self.today)
        record.doneStepIDs = [oldStep.id.uuidString]
        ctx.insert(record)
        try ctx.save()
        return (drops, oldStep)
    }

    @Test func importingAgainRepairsKeepsChecksMakesNoDoublesAndUndoes() throws {
        let (container, ctx, c) = try store()
        _ = container
        let (drops, oldStep) = try olderImport(ctx, c)
        let imp = try importer(c)
        #expect(imp.routinesOutOfStep == 4)
        let undo = try imp.run(groups)
        #expect(Queries(ctx).routines().count == 4)
        let night = try routine(ctx, "R2")
        #expect(night.steps.map(\.title) == ["glow drops"])
        #expect(night.steps[0].id != oldStep.id)
        #expect(try routine(ctx, "R1").days?.weekdays == [.monday, .wednesday])
        #expect(try routine(ctx, "R3").steps.count == 1)
        // The habit an older import made for a step is archived, never deleted, with its history.
        #expect(drops.archivedAt != nil && drops.deletedAt == nil)
        #expect((drops.logs ?? []).count == 1)
        #expect(!Queries(ctx).habits().contains { $0.id == drops.id })
        // What she checked on build 9 is still checked.
        let newID = night.steps[0].id.uuidString
        let checked = Queries(ctx).dayRecord(on: Self.today)?.doneStepIDs ?? []
        #expect(checked.contains(newID))
        // A third import has nothing left to fix and makes nothing.
        #expect(try importer(c).routinesOutOfStep == 0)

        try undo.revert()
        #expect(try routine(ctx, "R2").steps == [oldStep])
        #expect(try routine(ctx, "R2").days == nil)
        #expect(drops.archivedAt == nil)
        let afterUndo = Queries(ctx).dayRecord(on: Self.today)?.doneStepIDs ?? []
        #expect(!afterUndo.contains(newID))
        #expect(afterUndo.contains(oldStep.id.uuidString))
    }

    /// Only a habit whose Nebula id is a step in this backup is archived: habits that are no
    /// step stay, and so does one of her own that only shares a step's name.
    @Test func theRepairArchivesByNebulaIDNeverByName() throws {
        let (container, ctx, c) = try store()
        _ = container
        _ = try importer(c).run(groups)
        let stretch = try #require(Queries(ctx).habits().first { $0.nebulaID == "H9" })
        let mine = try c.makeHabit(title: "glow drops", rhythm: .daily)          // her own, same name as a step
        let other = try c.makeHabit(title: "journal", rhythm: .daily)           // her own
        let made = try c.makeHabit(title: "rinse", rhythm: .daily)               // as build 9 made it
        made.nebulaID = "H2"
        try ctx.save()
        let imp = try importer(c)
        #expect(imp.stepHabitsToArchive == 1)
        #expect(NebulaImporter.repairWords(tasks: 0, routines: 0, archives: imp.stepHabitsToArchive)
                == "archives 1 habit that is now a routine step, history kept")
        _ = try imp.run(groups)
        #expect(made.archivedAt != nil)
        for h in [stretch, mine, other] { #expect(h.archivedAt == nil && h.deletedAt == nil, "\(h.title)") }
    }

    /// With `MIRA_REAL_BACKUP` set, the owner's own backup: every routine comes in, only the
    /// habits that are no step are habits, and shared steps are in each routine. Counts only.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["MIRA_REAL_BACKUP"] != nil))
    func theRealBackupsRoutinesAllShow() throws {
        let path = ProcessInfo.processInfo.environment["MIRA_REAL_BACKUP"]!
        let backup = try NebulaBackup.read(try Data(contentsOf: URL(fileURLWithPath: path)))
        let (container, ctx, c) = try store()
        _ = container
        _ = try NebulaImporter(backup: backup, commands: c, today: Self.today).run(groups)
        let q = Queries(ctx)
        let routines = q.routines()
        let stepCounts = routines.map(\.steps.count)
        let titles = routines.flatMap { r in r.steps.map(\.title) }
        let shared = Dictionary(grouping: titles, by: { $0 }).values.filter { $0.count > 1 }.count
        print("real backup: routines \(routines.count) of \(backup.routineList.count), steps \(stepCounts.reduce(0, +)), habits \(q.habits().count), shared steps \(shared), with days \(routines.filter { $0.days != nil }.count), checked step-days \(q.routineProgress(on: Self.today, everyDay: true).count)")
        #expect(routines.count == backup.routineList.count)
        #expect(q.habits().count == backup.habitsNotSteps.count)
        #expect(stepCounts.reduce(0, +) == (backup.routineSteps ?? []).count)
    }
}
#endif
