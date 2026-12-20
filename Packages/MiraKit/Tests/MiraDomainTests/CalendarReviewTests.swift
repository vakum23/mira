#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraServices
import MiraDesign
import MiraPreviewData

/// Calendar review (Design/feature-review/02-calendar.md), the second pass: habits met by goal,
/// the view the Calendar remembers, weeks that start on Sunday, and the shared range readers.
@MainActor
struct CalendarReviewTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    var commands: Commands { Commands(context: context, today: { Self.day }) }
    static let day = LocalDay(iso: "2026-12-17")!

    /// Architect 5: "8 glasses" with 3 logged is not met, and a habit due elsewhere isn't counted.
    @Test func habitsMetByGoal() throws {
        let (water, _) = try commands.addHabit(title: "water", rhythm: .amountPerDay(8), unit: "glasses")
        let (walk, _) = try commands.addHabit(title: "walk", rhythm: .daily)
        let (swim, _) = try commands.addHabit(title: "swim", rhythm: .onDays([.monday]))
        let yesterday = Self.day.adding(days: -1)
        water.startedOn = yesterday.adding(days: -10)
        walk.startedOn = yesterday.adding(days: -10)
        swim.startedOn = yesterday.adding(days: -10)
        _ = commands.log(water, on: yesterday, value: 3)
        _ = commands.log(walk, on: yesterday)
        let q = Queries(context)
        let r = q.habitsMet(on: yesterday)
        #expect(Set(r.due.map(\.title)) == ["water", "walk"], "swim is due on Mondays only; yesterday was a Wednesday")
        #expect(r.met.map(\.title) == ["walk"], "3 of 8 glasses is not met")
        _ = commands.log(water, on: yesterday, value: 5)
        #expect(Set(Queries(context).habitsMet(on: yesterday).met.map(\.title)) == ["water", "walk"])
    }

    /// A habit begun after a day wasn't due on it.
    @Test func habitsStartedLaterWereNotDue() throws {
        let (h, _) = try commands.addHabit(title: "stretch", rhythm: .daily)
        h.startedOn = Self.day
        #expect(Queries(context).habitsMet(on: Self.day.adding(days: -3)).due.isEmpty)
    }

    /// Architect 10, through Queries: a Sunday-start week keeps Sunday and Monday together.
    @Test func queriesUseHerWeekStart() throws {
        let sunday = LocalDay(iso: "2026-12-13")!
        var d = EntryDraft(kind: .task, title: "plants", day: sunday)
        d.repeatRule = RepeatRule(freq: .custom, every: 2, unit: .week, days: [.sunday, .monday])
        _ = try commands.add(d)
        let monday = sunday.adding(days: 1)
        #expect(Queries(context, weekStart: .sunday).items(on: monday).map(\.title) == ["plants"])
        #expect(Queries(context, weekStart: .monday).items(on: monday).isEmpty)
    }

    /// Architect 4: the range reader gives each day what `items(on:)` gives it.
    @Test func rangeItemsMatchDayItems() throws {
        _ = try commands.add(EntryDraft(kind: .task, title: "buy stamps", day: Self.day))
        _ = try commands.add(EntryDraft(kind: .event, title: "dinner", day: Self.day.adding(days: 2), startMinute: 19 * 60))
        var r = EntryDraft(kind: .task, title: "water plants", day: Self.day)
        r.repeatRule = .daily
        _ = try commands.add(r)
        _ = try commands.add(EntryDraft(kind: .task, title: "too late", day: Self.day.adding(days: 9)))
        let q = Queries(context)
        let range = Self.day...Self.day.adding(days: 6)
        let all = q.items(in: range)
        #expect(all.count == 7)
        for d in range.lowerBound.dayNumber...range.upperBound.dayNumber {
            let day = LocalDay(dayNumber: d)
            #expect(all[day]?.map(\.id) == q.items(on: day).map(\.id))
        }
        let lines = q.timelines(in: range, events: []).mapValues { $0.lines.map(\.title) }
        #expect(lines[Self.day.adding(days: 2)] == ["water plants", "dinner"])
    }

    /// UI 4 and designer 4: Calendar keeps the scale, the date and each scale's view, and
    /// opens Week in List on iPhone and Blocks elsewhere.
    @Test func calendarRemembersWhereSheWas() {
        var m = CalendarMemory()
        #expect(m.view("week", phone: true) == "List")
        #expect(m.view("week", phone: false) == "Blocks")
        #expect(m.view("day", phone: true) == "Agenda")
        m.setView("Spread", for: "week", phone: false)
        m.scale = "week"
        m.setAnchor(Self.day.adding(days: 7), today: Self.day)
        let back = CalendarMemory(raw: m.raw)
        #expect(back == m)
        #expect(back.view("week", phone: false) == "Spread")
        #expect(back.view("week", phone: true) == "List", "the phone keeps its own choice")
        #expect(back.anchor(today: Self.day) == Self.day.adding(days: 7))
        #expect(back.anchor(today: Self.day.adding(days: 1)) == nil, "the next day Calendar opens on today")
        #expect(back.view("week", phone: false, offered: ["Blocks", "List"]) == "Blocks", "a view no longer offered falls back")
        #expect(CalendarMemory(raw: "not json") == CalendarMemory())
    }
}
#endif
