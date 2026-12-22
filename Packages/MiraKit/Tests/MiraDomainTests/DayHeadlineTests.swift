#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraServices
@testable import MiraPreviewData

/// Today's Schedule and Calendar's Agenda say the same count for a day (astrid's planner, Dec 21:
/// "37 tasks" on one, "34 tasks" on the other). Both read `daySummary`.
@MainActor
struct DayHeadlineTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    static let day = LocalDay(iso: "2026-12-17")!

    @Test func repeatingTasksCountAndTickedOnesDoNot() throws {
        for i in 0..<4 { context.insert(Entry(kind: .task, title: "task \(i)", day: Self.day)) }
        let ticked = Entry(kind: .task, title: "ticked", day: Self.day)
        ticked.status = .done
        context.insert(ticked)
        let vitamins = Entry(kind: .task, title: "vitamins", day: Self.day)
        vitamins.repeatRule = .daily
        context.insert(vitamins)
        context.insert(Entry(kind: .event, title: "dentist", day: Self.day, startMinute: 600, durationMinutes: 30))
        try context.save()
        let s = Queries(context).daySummary(on: Self.day, calendar: [])
        #expect(s.headline == "1 event · 5 to do")
        #expect(s.anyTime.contains { $0.rowKind == .loop }, "a repeating task is a task to tick, with the others")
        #expect(s.toDo + s.done == Queries(context).taskCount(on: Self.day).total, "the same tasks Today's list counts")
    }

    /// A full real day: Agenda's "Any time" count is the open half of Today's To do list
    /// ("21 of 32 done" leaves 11), and the headline adds the timed ones (coordinator, Dec 21).
    @Test func aFullDayAgreesWithTodaysList() {
        let world = PreviewWorld.makeContainer()
        PreviewWorld.fillTheDay(world.mainContext)
        PreviewWorld.fillTheWorld(world.mainContext)
        try? world.mainContext.save()
        let q = Queries(world.mainContext)
        let s = q.daySummary(on: PreviewWorld.today, calendar: [])
        let list = q.taskCount(on: PreviewWorld.today, scope: .untimed)
        let all = q.taskCount(on: PreviewWorld.today, scope: .all)
        #expect(list.total > 20, "the full day is filled")
        #expect(s.anyTime.count == list.total - list.done)
        #expect(s.toDo == all.total - all.done)
        #expect(s.done == all.done)
    }

    /// The sample day, as the UI tests read it on Today.
    @Test func theSampleDay() {
        let world = PreviewWorld.makeContainer()
        let s = Queries(world.mainContext).daySummary(on: PreviewWorld.today, calendar: [])
        // Three with a time (lunch, walk, draft ch 7) and three without.
        #expect(s.timed.filter { $0.rowKind != .event && $0.rowKind != .routine && !$0.done }.map(\.title) == ["lunch", "walk", "draft ch 7"])
        #expect(s.anyTime.count == 3)
        #expect(s.headline == "4 events · 6 to do")
    }
}
#endif
