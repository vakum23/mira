#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
@testable import MiraServices
import MiraPreviewData

/// Every made-up test planner loads, and every derived number (counts, next step, N of M, day
/// summaries, habits) is read without crashing and agrees with itself (build 10).
@MainActor
@Suite("Test planners", .serialized)
struct TestPlannerDataTests {
    private static var kept: [ModelContainer] = []

    func queries(_ planner: TestPlanner) -> (Queries, ModelContext) {
        let container = planner.makeContainer()
        Self.kept.append(container)
        return (Queries(container.mainContext), container.mainContext)
    }

    @Test("Each planner loads with what it promises", arguments: TestPlanner.allCases)
    func loads(_ planner: TestPlanner) throws {
        let (q, context) = queries(planner)
        let entries = try context.fetch(FetchDescriptor<Entry>())
        switch planner {
        case .empty:
            #expect(entries.isEmpty)
            #expect(try context.fetchCount(FetchDescriptor<Project>()) == 0)
            #expect(try context.fetchCount(FetchDescriptor<Habit>()) == 0)
        case .light:
            #expect((3...12).contains(entries.count))
        case .veryFull:
            #expect(entries.filter { $0.kind == .task }.count >= 300)
            #expect(q.projects().count >= 30 && q.habits().count >= 50)
            #expect(q.items(on: TestPlanner.today).count >= 100)
        case .hugeCounts:
            #expect(entries.count >= 2_000)
        case .bare:
            #expect(entries.contains { $0.day == nil && $0.project == nil && $0.area == nil && $0.body.isEmpty && $0.startMinute == nil })
        case .farDates:
            #expect(entries.contains { $0.day == LocalDay(iso: "1970-01-01") })
            #expect(entries.contains { $0.day == LocalDay(iso: "2099-12-31") })
        case .rightToLeft, .cjk, .emoji, .longTitles:
            let words = Set(planner.titles)
            #expect(entries.contains { words.contains($0.title) })
        }
    }

    @Test("Counts, next steps, N of M and day summaries agree with themselves", arguments: TestPlanner.allCases)
    func derived(_ planner: TestPlanner) {
        let (q, _) = queries(planner)
        let today = TestPlanner.today
        for day in [today, today.adding(days: 1), LocalDay(iso: "1970-01-01")!, LocalDay(iso: "2099-12-31")!] {
            let items = q.items(on: day)
            let count = q.taskCount(on: day)
            #expect(count.done <= count.total)
            #expect(count.total == items.filter { $0.kind == .task }.count)
            let untimed = q.taskCount(on: day, scope: .untimed)
            #expect(untimed.total <= count.total && untimed.done <= count.done)
            // A range read gives the day what a one-day read gives it.
            #expect((q.items(in: day...day)[day] ?? []).map(\.id).sorted() == items.map(\.id).sorted())

            let summary = q.daySummary(on: day, calendar: [])
            let counts = q.dayCounts(on: day, calendar: [])
            #expect(summary.events == counts.events)
            #expect(summary.toDo + summary.done == count.total, "\(planner) \(day): \(summary.toDo) + \(summary.done) vs \(count.total)")
            #expect(summary.done == count.done, "\(planner) \(day)")
            #expect(summary.isEmpty == (summary.allDay.isEmpty && summary.timed.isEmpty && summary.anyTime.isEmpty && summary.ticked.isEmpty))
            if count.total == 0 { #expect(summary.tasksLine == nil) }
            #expect(!summary.headline.hasPrefix("0 ") && !summary.headline.contains("· 0 "), "nothing is counted as 0")

            // The day's timeline holds every item once, timed ones in time order.
            let timeline = q.timeline(on: day, events: [])
            #expect(timeline.lines.count == Set(timeline.lines.map(\.id)).count, "\(planner) \(day): a line twice")
            let starts = timeline.blocks.compactMap(\.start)
            #expect(starts == starts.sorted(), "\(planner) \(day): blocks out of time order")
            #expect(timeline.untimed.allSatisfy { $0.start == nil })

            let habits = q.habitsMet(on: day)
            #expect(habits.met.allSatisfy { m in habits.due.contains { $0 === m } })
        }
        for p in q.projects() {
            let progress = q.progress(of: p, today: today)
            #expect(progress.done <= progress.total)
            #expect(progress.reached <= progress.milestones)
            #expect((0...100).contains(progress.percent))
            #expect(progress.nextStep == q.nextTask(of: p, today: today)?.title)
            #expect(progress.total == q.tasks(of: p).filter { $0.status != .letGo }.count)
        }
        for h in q.habits() {
            let stats = q.stats(for: h, today: today)
            _ = stats
            _ = q.monthsMet(of: h, today: today)
        }
        #expect(q.inbox().allSatisfy { $0.state == .inbox })
        #expect(q.anytime().allSatisfy { $0.deletedAt == nil })
        _ = q.notes()
        _ = q.areas()
        let deadlines = q.deadlines(in: LocalDay(iso: "1960-01-01")!...LocalDay(iso: "2120-12-31")!)
        let days = deadlines.map(\.day)
        #expect(days == days.sorted(), "\(planner): deadlines out of order")
        #expect(q.trash().allSatisfy { $0.deletedAt != nil })
        _ = q.people(today: today)
        _ = q.archivedAreas()
        _ = q.archivedHabits()
        // Search finds what the planner calls things, in its own script, and an empty search finds nothing.
        #expect(q.search("", today: today).isEmpty)
        for title in planner.titles where !title.isEmpty {
            let entries = (try? q.context.fetch(FetchDescriptor<Entry>())) ?? []
            guard entries.contains(where: { $0.title == title && $0.deletedAt == nil }) else { continue }
            let word = String(title.split(separator: " ").first ?? Substring(title))
            #expect(!q.search(word, today: today).isEmpty, "\(planner): no hit for “\(word)”")
        }
    }
}
#endif
