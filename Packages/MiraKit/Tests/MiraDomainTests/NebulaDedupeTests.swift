#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain

/// Build 9: two devices that each imported from Nebula make two records with one Nebula id.
/// After sync, the older stays, the other's children move onto it, and the copy goes to Trash.
@MainActor
struct NebulaDedupeTests {
    static let early = Date(timeIntervalSince1970: 1_700_000_000)
    static let late = Date(timeIntervalSince1970: 1_700_100_000)
    static let day = LocalDay(iso: "2026-12-20")!

    func store() throws -> (ModelContainer, ModelContext) {
        let container = try MiraStoreFactory.makeContainer(.preview)
        return (container, container.mainContext)
    }

    func all<T: PersistentModel>(_ t: T.Type, _ ctx: ModelContext) -> [T] {
        (try? ctx.fetch(FetchDescriptor<T>())) ?? []
    }

    /// One device's import: a project with a milestone, a task under the milestone, a loose task,
    /// and a task of her own she added there afterwards.
    @discardableResult
    func importProject(_ ctx: ModelContext, created: Date, ownTask: String) -> Project {
        let area = Area(name: "Home"); area.nebulaID = "area-1"; ctx.insert(area)
        let p = Project(title: "Paint the hall"); p.nebulaID = "goal-1"; p.createdAt = created; p.area = area
        ctx.insert(p)
        let m = Milestone(title: "Buy paint", order: 0); m.nebulaID = "ms-1"; m.project = p; ctx.insert(m)
        let t1 = Entry(kind: .task, title: "pick colours"); t1.nebulaID = "task-1"; t1.project = p; t1.milestone = m
        t1.createdAt = Self.early
        let t2 = Entry(kind: .task, title: "tape edges"); t2.nebulaID = "task-2"; t2.project = p; t2.createdAt = Self.early
        let mine = Entry(kind: .task, title: ownTask); mine.project = p; mine.milestone = m
        for e in [t1, t2, mine] { ctx.insert(e) }
        return p
    }

    @Test func doubledProjectMergesOntoTheOlderWithEveryChild() throws {
        let (container, ctx) = try store()
        _ = container
        let older = importProject(ctx, created: Self.early, ownTask: "phone side")
        let newer = importProject(ctx, created: Self.late, ownTask: "pad side")
        try ctx.save()

        let merged = NebulaDedupe.run(in: ctx)
        // area, project, milestone, two tasks: one copy each
        #expect(merged == 5)

        let liveProjects = all(Project.self, ctx).filter { $0.deletedAt == nil }
        #expect(liveProjects.count == 1)
        #expect(liveProjects.first?.persistentModelID == older.persistentModelID)
        #expect(newer.deletedAt != nil, "the copy is soft-deleted, not removed")
        #expect(all(Project.self, ctx).count == 2)

        let liveMilestones = all(Milestone.self, ctx).filter { $0.deletedAt == nil }
        #expect(liveMilestones.count == 1)
        #expect(liveMilestones.allSatisfy { $0.project?.persistentModelID == older.persistentModelID })

        let liveTasks = all(Entry.self, ctx).filter { $0.deletedAt == nil }
        #expect(Set(liveTasks.map(\.title)) == ["pick colours", "tape edges", "phone side", "pad side"])
        #expect(liveTasks.count == 4, "no double and nothing lost")
        #expect(liveTasks.allSatisfy { $0.project?.persistentModelID == older.persistentModelID })
        let ms = try #require(liveMilestones.first)
        #expect(Set(liveTasks.filter { $0.milestone != nil }.map(\.title)) == ["pick colours", "phone side", "pad side"])
        #expect(liveTasks.filter { $0.milestone != nil }.allSatisfy { $0.milestone?.persistentModelID == ms.persistentModelID })
        #expect(all(Area.self, ctx).filter { $0.deletedAt == nil }.count == 1)
        #expect(older.area?.deletedAt == nil)
    }

    @Test func doubledTaskKeepsTheOlderAndItsDays() throws {
        let (container, ctx) = try store()
        _ = container
        let a = Entry(kind: .task, title: "water plants"); a.nebulaID = "task-9"; a.createdAt = Self.early
        let b = Entry(kind: .task, title: "water plants"); b.nebulaID = "task-9"; b.createdAt = Self.late
        let friend = Person(name: "Ana"); ctx.insert(friend)
        b.people = [friend]
        ctx.insert(a); ctx.insert(b)
        let done = Occurrence(day: Self.day, entry: b); done.status = .done; ctx.insert(done)
        try ctx.save()

        #expect(NebulaDedupe.run(in: ctx) == 1)
        let live = all(Entry.self, ctx).filter { $0.deletedAt == nil }
        #expect(live.count == 1)
        #expect(live.first?.persistentModelID == a.persistentModelID)
        #expect(b.deletedAt != nil)
        #expect(a.occurrence(on: Self.day)?.status == .done, "the day she ticked on the copy moves over")
        #expect((a.people ?? []).map(\.name) == ["Ana"])
    }

    @Test func sameCreatedPicksTheSameOneEveryTime() throws {
        let (container, ctx) = try store()
        _ = container
        let x = Entry(kind: .task, title: "x"); x.nebulaID = "t"; x.createdAt = Self.early
        let y = Entry(kind: .task, title: "x"); y.nebulaID = "t"; y.createdAt = Self.early
        ctx.insert(x); ctx.insert(y)
        let expected = [x, y].min { $0.id.uuidString < $1.id.uuidString }!
        #expect(NebulaDedupe.run(in: ctx) == 1)
        #expect(expected.deletedAt == nil)
    }

    @Test func recordsWithoutANebulaIDAreNeverTouched() throws {
        let (container, ctx) = try store()
        _ = container
        let p1 = Project(title: "Same name"); let p2 = Project(title: "Same name")
        let e1 = Entry(kind: .task, title: "same"); let e2 = Entry(kind: .task, title: "same")
        e2.project = p2
        let blank1 = Entry(kind: .task, title: "blank"); blank1.nebulaID = ""
        let blank2 = Entry(kind: .task, title: "blank"); blank2.nebulaID = ""
        for m in [p1, p2] { ctx.insert(m) }
        for e in [e1, e2, blank1, blank2] { ctx.insert(e) }
        try ctx.save()

        #expect(NebulaDedupe.run(in: ctx) == 0)
        #expect(all(Project.self, ctx).allSatisfy { $0.deletedAt == nil })
        #expect(all(Entry.self, ctx).allSatisfy { $0.deletedAt == nil })
        #expect(e2.project?.persistentModelID == p2.persistentModelID)
    }

    @Test func runningTwiceIsANoOp() throws {
        let (container, ctx) = try store()
        _ = container
        importProject(ctx, created: Self.early, ownTask: "a")
        importProject(ctx, created: Self.late, ownTask: "b")
        try ctx.save()
        #expect(NebulaDedupe.run(in: ctx) > 0)
        let liveBefore = all(Entry.self, ctx).filter { $0.deletedAt == nil }.count
        #expect(NebulaDedupe.run(in: ctx) == 0)
        #expect(all(Entry.self, ctx).filter { $0.deletedAt == nil }.count == liveBefore)
    }

    @Test func doubledHabitKeepsOneLogPerImportedDayAndHerOwn() throws {
        let (container, ctx) = try store()
        _ = container
        let h1 = Habit(title: "Stretch", rhythm: .daily); h1.nebulaID = "h"; h1.createdAt = Self.early
        let h2 = Habit(title: "Stretch", rhythm: .daily); h2.nebulaID = "h"; h2.createdAt = Self.late
        ctx.insert(h1); ctx.insert(h2)
        ctx.insert(HabitLog(day: Self.day, habit: h1))
        ctx.insert(HabitLog(day: Self.day, habit: h2))            // the same imported log
        let other = LocalDay(iso: "2026-12-21")!
        ctx.insert(HabitLog(day: other, habit: h2))               // she logged on the other device
        let routine = Routine(title: "Morning", steps: [RoutineStep(title: "stretch", habitID: h2.id)])
        ctx.insert(routine)
        try ctx.save()

        #expect(NebulaDedupe.run(in: ctx) == 1)
        #expect(h1.valuesByDay[Self.day] == 1)
        #expect(h1.valuesByDay[other] == 1)
        #expect(routine.steps.first?.habitID == h1.id)
        #expect(all(HabitLog.self, ctx).count == 3, "no log is deleted")
    }

    @Test func doubledCollectionMovesItsThingsAndTrackersFollow() throws {
        let (container, ctx) = try store()
        _ = container
        let c1 = LibraryCollection(title: "Books", style: .shelf); c1.nebulaID = "col"
        let c2 = LibraryCollection(title: "Books", style: .shelf); c2.nebulaID = "col"
        ctx.insert(c1); ctx.insert(c2)
        let keepFirst = c1.id.uuidString < c2.id.uuidString
        let (keepCol, copyCol) = keepFirst ? (c1, c2) : (c2, c1)
        let i1 = CollectionItem(title: "Dune", status: "", collection: keepCol); i1.nebulaID = "b"; i1.createdAt = Self.early
        let i2 = CollectionItem(title: "Dune", status: "", collection: copyCol); i2.nebulaID = "b"; i2.createdAt = Self.late
        let own = CollectionItem(title: "Mine", status: "", collection: copyCol)
        for i in [i1, i2, own] { ctx.insert(i) }
        let t = Tracker(kind: .custom, name: "Pages", style: .count); t.itemID = i2.id; ctx.insert(t)
        try ctx.save()

        #expect(NebulaDedupe.run(in: ctx) == 2)
        #expect(copyCol.deletedAt != nil)
        #expect(own.collection?.persistentModelID == keepCol.persistentModelID)
        #expect(i2.deletedAt != nil && i1.deletedAt == nil)
        #expect(t.itemID == i1.id)
    }
}
#endif
