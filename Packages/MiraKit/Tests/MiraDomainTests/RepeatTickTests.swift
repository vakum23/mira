#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign
import MiraPreviewData

/// astrid, build 7: "Why can't I check off repeat tasks?" A repeating task is a task everywhere:
/// ticking it from Agenda, Today or Anytime marks that day's occurrence only, Undo clears it,
/// and the next day's is untouched.
@MainActor
struct RepeatTickTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    let today = PreviewWorld.today

    func session() -> MiraSession {
        MiraSession(context: container.mainContext, today: { PreviewWorld.today },
                    defaults: UserDefaults(suiteName: "repeat-tick-\(UUID().uuidString)")!)
    }

    func daily(_ title: String, at minute: Int? = nil) -> Entry {
        let e = Entry(kind: .task, title: title, day: today.adding(days: -3))
        e.repeatRule = .daily
        e.startMinute = minute
        container.mainContext.insert(e)
        try? container.mainContext.save()
        return e
    }

    func line(_ s: MiraSession, _ e: Entry, on day: LocalDay) -> TimelineLine? {
        s.queries.timeline(on: day, events: []).lines.first { $0.item?.entry.id == e.id }
    }

    @Test func agendaTicksOnlyThatDay() throws {
        let s = session()
        let e = daily("solve a chess puzzle", at: 21 * 60 + 15)
        let l = try #require(line(s, e, on: today))
        #expect(l.kind == .loop && !l.done)
        // What Agenda's box does (CalendarPages `toggle`).
        let item = try #require(l.item)
        s.tick(item.entry, on: item.day, leaves: true)
        #expect(line(s, e, on: today)?.done == true)
        #expect(line(s, e, on: today.adding(days: 1))?.done == false, "the next one still comes")
        #expect(e.status != .done, "the series itself is never ticked")
        #expect(s.toasts.current?.undo != nil)
        s.toasts.performUndo()
        #expect(line(s, e, on: today)?.done == false)
    }

    @Test func todayTicksOnlyThatDay() throws {
        let s = session()
        let e = daily("read 10 pages")
        let item = try #require(s.queries.items(on: today).first { $0.entry.id == e.id })
        #expect(item.isOccurrence)
        s.tick(item.entry, on: item.day)
        #expect(s.queries.isDone(e, on: today))
        #expect(!s.queries.isDone(e, on: today.adding(days: 1)))
        s.toasts.performUndo()
        #expect(!s.queries.isDone(e, on: today))
    }

    @Test func anytimeAndProjectRowsTickToday() {
        let s = session()
        let e = daily("water the plants")
        // What Anytime, a project's and a person's rows do: today's occurrence, read the same way.
        s.tick(e, on: e.isRepeating ? s.today : nil, leaves: true)
        #expect(s.queries.isDone(e, on: today))
        #expect(!e.isDone, "the row reads today's occurrence, not the series")
        #expect(!s.queries.isDone(e, on: today.adding(days: 1)))
        s.toasts.performUndo()
        #expect(!s.queries.isDone(e, on: today))
    }

    @Test func theDayCountsOccurrencesAsTasks() {
        let s = session()
        let a = daily("read 10 pages")
        _ = daily("water the plants")
        s.tick(a, on: today)
        let summary = DaySummary(s.queries.timeline(on: today, events: []).lines)
        let mine = s.queries.timeline(on: today, events: []).lines.filter { $0.kind == .loop }
        #expect(mine.count >= 2)
        #expect(summary.done >= 1)
        #expect(summary.toDo >= 1)
        #expect(summary.toDo + summary.done >= mine.count)
    }
}
#endif
