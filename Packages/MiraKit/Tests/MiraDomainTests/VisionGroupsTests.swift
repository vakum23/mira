#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// How Vision's long lists fold (Dec 21): Anytime by project, habits by routine, areas' counts.
@MainActor
@Suite("Vision's groups and counts")
struct VisionGroupsTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    func task(_ title: String, _ project: Project? = nil, area: Area? = nil) -> Entry {
        let e = Entry(kind: .task, title: title, isAnytime: true)
        e.project = project
        e.area = area
        context.insert(e)
        return e
    }

    func project(_ title: String, area: Area? = nil, status: ProjectStatus = .active) -> Project {
        let p = Project(title: title, status: status)
        p.area = area
        context.insert(p)
        return p
    }

    // MARK: Anytime

    @Test func anytimeFoldsByProjectWithNoProjectLast() {
        let b = project("🌿 bees"), a = project("apples")
        let things = [task("loose"), task("b1", b), task("a1", a), task("b2", b)]
        let mira = queries.anytimeGroups(things, byName: false)
        #expect(mira.map(\.title) == ["🌿 bees", "apples", "No project"])
        #expect(mira[0].entries.map(\.title) == ["b1", "b2"])
        #expect(queries.anytimeGroups(things, byName: true).map(\.title) == ["apples", "🌿 bees", "No project"])
        #expect(mira.reduce(0) { $0 + $1.entries.count } == things.count)
        // A project in Trash doesn't head a group.
        a.deletedAt = Date()
        #expect(queries.anytimeGroups(things, byName: false).last?.entries.map(\.title) == ["loose", "a1"])
    }

    @Test func findingLooksInTitlesAndProjects() {
        let p = project("garden beds")
        let things = [task("buy soil", p), task("Café reservation"), task("call mom")]
        #expect(queries.matching(things, " cafe ").map(\.title) == ["Café reservation"])
        #expect(queries.matching(things, "garden").map(\.title) == ["buy soil"])
        #expect(queries.matching(things, "  ").count == 3)
        #expect(queries.matching(things, "zebra").isEmpty)
    }

    // MARK: Areas

    @Test func anAreaCountsItsOpenTasksOnce() throws {
        let area = Area(name: "🌿 garden", sortOrder: 90)
        context.insert(area)
        let p = project("beds", area: area), finished = project("shed", area: area, status: .done)
        _ = task("one", p, area: area)
        _ = task("two", p)
        _ = task("straight under the area", area: area)
        _ = task("left over", finished)
        let done = task("done", p); done.status = .done
        let gone = task("gone", p); gone.deletedAt = Date()
        try context.save()
        let groups = queries.areaGroups(queries.projects(), includeEmpty: true)
        let g = try #require(groups.first { $0.name == "🌿 garden" })
        #expect(queries.openTasks(in: groups)[g.id] == 3)
    }

    @Test func anAreasCardReadsPlainly() {
        #expect(AreaCount.line(projects: 3, open: 12) == "3 projects · 12 open tasks")
        #expect(AreaCount.line(projects: 1, open: 0) == "1 project")
        #expect(AreaCount.line(projects: 0, open: 1) == "1 open task")
        #expect(AreaCount.line(projects: 0, open: 0) == "No projects yet")
    }

    @Test func anAreaKeepsItsColourWhenReordered() throws {
        let before = queries.areaTones()
        #expect(Set(before.values).count == queries.areas().count)
        for (i, a) in queries.areas().reversed().enumerated() { a.sortOrder = Double(i) }
        #expect(queries.areaTones() == before)
    }

    // MARK: Habits

    @Test func aFewHabitsStayOneList() {
        let few = Array(queries.habits().prefix(3))
        #expect(queries.habitGroups(few, on: today) == nil)
    }

    @Test func manyHabitsFoldByRoutineThenByDay() throws {
        let other = today.adding(days: 1).weekday
        var habits: [Habit] = []
        for i in 0..<14 {
            let h = Habit(title: "h\(i)", rhythm: i < 5 ? .onDays([other]) : .daily)
            context.insert(h)
            habits.append(h)
        }
        let linked = Routine(title: "evening", timeMinute: 1200)
        let steps = Routine(title: "gym", timeMinute: 1300, steps: [RoutineStep(title: "h6", habitID: habits[6].id)])
        context.insert(linked); context.insert(steps)
        habits[0].routine = linked
        try context.save()
        let groups = try #require(queries.habitGroups(habits, on: today))
        #expect(groups.map(\.title) == ["evening", "gym", "Due today", "Other days"])
        #expect(groups[0].habits.map(\.title) == ["h0"])
        #expect(groups[1].habits.map(\.title) == ["h6"])
        #expect(groups[3].habits.map(\.title) == ["h1", "h2", "h3", "h4"])
        // Every habit is somewhere, once.
        #expect(groups.flatMap(\.habits).count == 14 && Set(groups.flatMap(\.habits).map(\.id)).count == 14)
    }

    // MARK: Collections

    @Test func theTagMostOfACollectionHasIsTheUsualOne() throws {
        let c = LibraryCollection(title: "Shelf", style: .shelf)
        context.insert(c)
        for i in 0..<5 {
            let item = CollectionItem(title: "b\(i)", status: "x", collection: c)
            context.insert(item)
            item.tags = i < 3 ? ["finished"] : ["reading"]
        }
        try context.save()
        #expect(queries.usualTag(in: c) == "finished")
        c.items?.first { $0.tags == ["finished"] }?.tags = ["reading"]
        #expect(queries.usualTag(in: c) == "reading")
        c.items?.prefix(2).forEach { $0.deletedAt = Date() }
        #expect(queries.usualTag(in: c) == nil)
    }
}
#endif
