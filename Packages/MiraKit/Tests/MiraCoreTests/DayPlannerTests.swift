import Foundation
import Testing
@testable import MiraCore

@Suite("Plan my day")
struct DayPlannerTests {
    let thu = LocalDay(iso: "2026-12-17")!
    func task(_ t: String, _ w: Int, movable: Bool = true) -> DayPlanner.Task {
        DayPlanner.Task(id: UUID(), title: t, weight: w, movable: movable)
    }

    @Test func freeTimeLeavesOutBookedAndPast() {
        let awake = AwakeHours(start: 7 * 60, end: 23 * 60)
        // From 2 PM: 9 hours awake, less a 1-hour event and a 30-minute one.
        let free = DayPlanner.freeMinutes(busy: [16 * 60..<17 * 60, 19 * 60..<19 * 60 + 30], awake: awake, from: 14 * 60)
        #expect(free == 9 * 60 - 90)
        // Overlapping events count once.
        #expect(DayPlanner.freeMinutes(busy: [600..<700, 650..<720], awake: awake, from: 0) == 16 * 60 - 120)
    }

    @Test func aDayThatFitsGetsNoPlan() {
        let tasks = (0..<4).map { task("t\($0)", $0) }
        #expect(DayPlanner.plan(tasks: tasks, freeMinutes: 300, usualPerDay: 4, later: [(thu.adding(days: 1), 0)]) == nil)
    }

    @Test func aFullDayKeepsTheTopThreeAndMovesTheRestToLightDays() throws {
        let tasks = [task("venue shortlist", 50), task("cat food", 40), task("call mom", 30),
                     task("tidy desk", 5), task("sort photos", 4), task("dentist at 3", 100, movable: false)]
        let plan = try #require(DayPlanner.plan(tasks: tasks, freeMinutes: 90, usualPerDay: 2,
                                                later: [(thu.adding(days: 1), 3), (thu.adding(days: 2), 0), (thu.adding(days: 3), 1)]))
        #expect(plan.room == 3)
        #expect(plan.keep.map(\.title) == ["dentist at 3", "venue shortlist", "cat food"])
        #expect(plan.moves.map(\.title) == ["call mom", "tidy desk", "sort photos"])
        // Lightest day first, spread as it fills.
        #expect(plan.moves.map(\.to) == [thu.adding(days: 2), thu.adding(days: 2), thu.adding(days: 3)])
    }

    /// Only timed tasks: nothing can move, so no plan.
    @Test func timedTasksNeverMove() throws {
        let tasks = (0..<6).map { task("timed \($0)", $0, movable: false) }
        #expect(DayPlanner.plan(tasks: tasks, freeMinutes: 30, usualPerDay: 0, later: [(thu.adding(days: 1), 0)]) == nil)
    }
}
