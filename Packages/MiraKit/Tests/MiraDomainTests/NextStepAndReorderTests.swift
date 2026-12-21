#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// astrid, Dec 21: "December should be up next. I can't reorder milestones."
@MainActor
@Suite("Next step by date, and reordering a project")
struct NextStepAndReorderTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = LocalDay(year: 2026, month: 12, day: 21)!

    func project(_ title: String = "walling") throws -> (Project, Milestone) {
        let p = Project(title: title)
        context.insert(p)
        try context.save()
        let (m, _) = try commands.addMilestone("finish walling the land", to: p)
        return (p, m)
    }

    @discardableResult
    func task(_ title: String, _ p: Project, _ m: Milestone?, day: LocalDay? = nil, repeats: RepeatRule? = nil) throws -> Entry {
        var d = EntryDraft(title: title, day: day, project: p, milestone: m)
        d.repeatRule = repeats
        return try commands.add(d).0
    }

    // MARK: Next step

    @Test func theSoonestDateLeadsNotTheFirstMade() throws {
        let (p, m) = try project()
        try task("send money (june)", p, m, day: LocalDay(year: 2027, month: 6, day: 30))
        try task("send money (march)", p, m, day: LocalDay(year: 2027, month: 3, day: 31))
        try task("send money (december)", p, m, day: LocalDay(year: 2026, month: 12, day: 31))
        #expect(queries.nextTask(of: p, today: today)?.title == "send money (december)")
        #expect(queries.progress(of: p, today: today).nextStep == "send money (december)")
    }

    @Test func anOverdueTaskBeatsAFutureOne() throws {
        let (p, m) = try project()
        try task("later", p, m, day: today.adding(days: 3))
        try task("overdue", p, m, day: today.adding(days: -5))
        #expect(queries.nextTask(of: p, today: today)?.title == "overdue")
    }

    @Test func undatedTasksComeAfterDatedOnes() throws {
        let (p, m) = try project()
        try task("undated first", p, m)
        try task("dated", p, m, day: today.adding(days: 40))
        #expect(queries.nextTask(of: p, today: today)?.title == "dated")
        let (q, n) = try project("only undated")
        try task("one", q, n)
        try task("two", q, n)
        #expect(queries.nextTask(of: q, today: today)?.title == "one")
    }

    @Test func aRepeatingTaskUsesItsNextOpenDay() throws {
        let (p, m) = try project()
        // Started long ago, but weekly: its next open day is within the week.
        try task("weekly check", p, m, day: today.adding(days: -60), repeats: RepeatRule(freq: .weekly))
        try task("in two weeks", p, m, day: today.adding(days: 14))
        let weekly = try #require(queries.nextTask(of: p, today: today))
        #expect(weekly.title == "weekly check")
        let next = try #require(queries.nextOpenDay(of: weekly, from: today))
        #expect(next >= today && next < today.adding(days: 7))
    }

    @Test func theFirstOpenMilestoneComesFirst() throws {
        let (p, m) = try project()
        let (later, _) = try commands.addMilestone("later stage", to: p)
        try task("in the later stage, soon", p, later, day: today)
        try task("in the first stage, far", p, m, day: today.adding(days: 90))
        #expect(queries.nextTask(of: p, today: today)?.title == "in the first stage, far")
    }

    // MARK: Reordering

    @Test func milestonesMoveAndUndo() throws {
        let (p, a) = try project()
        let (b, _) = try commands.addMilestone("b", to: p)
        let (c, _) = try commands.addMilestone("c", to: p)
        let undo = commands.moveMilestone(c, before: a)
        #expect(p.orderedMilestones.map(\.title) == ["c", "finish walling the land", "b"])
        try context.save()
        // It persists: read again from a fresh fetch.
        let again = try #require(Queries(context).projects().first { $0.id == p.id })
        #expect(again.orderedMilestones.map(\.title) == ["c", "finish walling the land", "b"])
        try undo.revert()
        #expect(p.orderedMilestones.map(\.title) == ["finish walling the land", "b", "c"])
        _ = commands.moveMilestone(a, by: 1)
        #expect(p.orderedMilestones.map(\.title) == ["b", "finish walling the land", "c"])
        _ = commands.moveMilestone(c, by: -1)
        #expect(p.orderedMilestones.map(\.title) == ["b", "c", "finish walling the land"])
        _ = commands.moveMilestone(b, by: -1)
        #expect(p.orderedMilestones.first?.id == b.id)
    }

    @Test func tasksMoveWithinAndBetweenMilestonesAndUndo() throws {
        let (p, m) = try project()
        let (other, _) = try commands.addMilestone("other", to: p)
        let one = try task("one", p, m), two = try task("two", p, m), three = try task("three", p, m)
        func titles(_ ms: Milestone?) -> [String] {
            queries.orderedTasks(of: p).filter { $0.liveMilestone?.id == ms?.id }.map(\.title)
        }
        let up = commands.moveTask(three, by: -1)
        #expect(titles(m) == ["one", "three", "two"])
        try up.revert()
        #expect(titles(m) == ["one", "two", "three"])
        let across = commands.moveTask(two, to: other, before: nil)
        #expect(across.message == "two · moved to other")
        #expect(titles(m) == ["one", "three"])
        #expect(titles(other) == ["two"])
        try across.revert()
        #expect(titles(m) == ["one", "two", "three"])
        #expect(titles(other).isEmpty)
        _ = commands.moveTask(one, to: m, before: nil)
        #expect(titles(m) == ["two", "three", "one"])
        _ = commands.moveTask(three, to: nil, before: nil)
        #expect(titles(nil) == ["three"])
    }

    @Test func aMonthInAnUndatedTitleIsOfferedNotSet() throws {
        let (p, m) = try project()
        let e = try task("send money (march)", p, m)
        #expect(e.day == nil)
        let undo = try #require(commands.dateFromTitle(e, today: today))
        #expect(e.day == LocalDay(year: 2027, month: 3, day: 31))
        try undo.revert()
        #expect(e.day == nil)
        let dated = try task("pay (june)", p, m, day: today)
        #expect(commands.dateFromTitle(dated, today: today) == nil)
    }
}
#endif
