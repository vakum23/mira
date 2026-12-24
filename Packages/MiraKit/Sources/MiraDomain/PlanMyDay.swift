import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Queries {
    /// Plan my day's inputs, read fresh each time: the day's open tasks, its booked time (Mira's
    /// timed items and the `calendar` spans the screen passes in), how many tasks she finished a
    /// day over the last two weeks, and the days later this week with their load. Nil when the
    /// day fits.
    public func planMyDay(on day: LocalDay, now: Int, awake: AwakeHours, calendar: [Range<Int>] = [],
                          weekStart: Weekday) -> DayPlanner.Plan? {
        let items = items(on: day)
        let open = items.filter { $0.kind == .task && !$0.isDone }
        guard open.count > 1 else { return nil }
        var busy = calendar
        for i in items where !i.isDone {
            if let s = i.startMinute { busy.append(s..<min(1440, s + max(15, i.durationMinutes ?? 30))) }
        }
        let free = DayPlanner.freeMinutes(busy: busy, awake: awake, from: now)

        let from = day.adding(days: -14)
        // Only the last fortnight's, not every task ever ticked: this runs each time Today draws (UX review W1).
        let since = Calendar.current.date(from: DateComponents(year: from.year, month: from.month, day: from.day - 1)) ?? .distantPast
        let finished: [Entry] = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate {
            $0.deletedAt == nil && $0.doneAt != nil && ($0.doneAt ?? since) >= since
        }))) ?? []
        var doneCount = 0
        for e in finished where e.kind == .task {
            guard let at = e.doneAt else { continue }
            let d = LocalDay(at)
            if d >= from && d < day { doneCount += 1 }
        }
        let usual = Double(doneCount) / 14

        let oldestFirst = open.sorted { $0.entry.createdAt < $1.entry.createdAt }
        let carried = carriedFrom(oldestFirst.map(\.entry))
        let tasks = oldestFirst.enumerated().map { i, item -> DayPlanner.Task in
            let timed = item.startMinute != nil
            var weight = oldestFirst.count - i
            // A time still to come keeps it first; one already past goes last (build 14, 5.89:
            // lunch, whose time had passed, was second in "Do these first").
            if let s = item.startMinute {
                weight += s + max(15, item.durationMinutes ?? 30) <= now ? -1000 : 100
            }
            if carried[item.entry.id] != nil { weight += 20 }
            if item.entry.project != nil { weight += 10 }
            return DayPlanner.Task(id: item.entry.id, title: item.entry.title, weight: weight,
                                   movable: !timed && !item.entry.isRepeating)
        }

        let weekEnd = day.startOfWeek(weekStart).adding(days: 6)
        var laterDays = day < weekEnd ? (1...day.days(until: weekEnd)).map { day.adding(days: $0) } : []
        if laterDays.count < 2 { laterDays = (1...3).map { day.adding(days: $0) } }
        let laterItems = laterDays.isEmpty ? [:] : self.items(in: laterDays[0]...laterDays[laterDays.count - 1])
        let later = laterDays.map { d in (day: d, load: (laterItems[d] ?? []).filter { $0.kind == .task && !$0.isDone }.count) }
        return DayPlanner.plan(tasks: tasks, freeMinutes: free, usualPerDay: usual, later: later)
    }
}

extension Commands {
    /// Moves what she agreed to, each to its day, as one change with one Undo.
    public func apply(_ moves: [DayPlanner.Move]) -> Undo {
        let ids = moves.map(\.id)
        let entries = ((try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { ids.contains($0.id) }))) ?? [])
        var undos: [Undo] = []
        for m in moves {
            guard let e = entries.first(where: { $0.id == m.id }) else { continue }
            undos.append(move(e, to: .day(m.to)))
        }
        let n = undos.count
        return Undo.combined(n == 1 ? "Moved 1 thing to later this week" : "Moved \(n) things to later this week", undos)
    }
}
