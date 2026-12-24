import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Queries {
    /// Everything still to do on `day`: its own open tasks, and on today those from earlier days
    /// too. Today's empty schedule says it ("2 things to do", build 14 5.7).
    public func openToDo(on day: LocalDay, today: LocalDay) -> Int {
        let own = taskCount(on: day)
        return own.total - own.done + (day == today ? earlierOpen(before: day).count : 0)
    }

    /// Tasks from earlier days still open (build 13, "From earlier"): before, a task left open
    /// past midnight vanished from Today unless the day was closed out. Newest day first.
    /// - A dated task: filed, open, not deleted, its project not finished or deleted.
    /// - A repeating task that comes round less than weekly: its one latest missed day, until
    ///   it's ticked, skipped, moved or the next one arrives. Daily and weekly ones don't pile up.
    /// Nothing here changes a task's day.
    public func earlierOpen(before today: LocalDay) -> [DayItem] {
        let iso = today.iso
        let filed = EntryState.filed.rawValue
        let task = EntryKind.task.rawValue
        let open = EntryStatus.open.rawValue
        let predicate = #Predicate<Entry> { e in
            e.deletedAt == nil && e.repeatData == nil && e.stateRaw == filed && e.kindRaw == task && e.statusRaw == open
        }
        let dated = ((try? context.fetch(FetchDescriptor<Entry>(predicate: predicate))) ?? [])
            .filter { ($0.dayISO ?? iso) < iso }
            .filter { e in e.project.map { $0.deletedAt == nil && $0.status != .done } ?? true }
            .compactMap { e in e.day.map { DayItem(entry: e, day: $0, occurrence: nil) } }

        var missed: [DayItem] = []
        for e in repeatingEntries() where e.kind == .task {
            guard let rule = e.repeatRule, rule.comesRoundSlowly, let start = e.day, start < today else { continue }
            if let p = e.project, p.deletedAt != nil || p.status == .done { continue }
            // The latest day it came round before today, and whether the next has come since.
            let from = Swift.max(start, today.adding(days: -400))
            guard let last = RecurrenceEngine.occurrences(rule, start: start, in: from...today.adding(days: -1), weekStart: weekStart).last
            else { continue }
            if let next = RecurrenceEngine.next(rule, start: start, after: last, weekStart: weekStart), next <= today { continue }
            let occ = e.occurrence(on: last)
            if let occ, occ.isSkipped || occ.movedToDay != nil || occ.status != .open { continue }
            missed.append(DayItem(entry: e, day: last, occurrence: occ))
        }
        return (dated + missed).sorted { a, b in
            a.day != b.day ? a.day > b.day : Queries.dayOrder(a, b)
        }
    }
}

extension Commands {
    /// "Move all" on From earlier: every one to today, or to Anytime, with one Undo that puts each
    /// back on its own day. A repeating one moves only that day (to Anytime it is skipped there).
    public func moveAll(_ items: [DayItem], to target: MoveTarget) -> Undo {
        let parts = items.map { item in
            move(item.entry, to: target, scope: item.isOccurrence ? .thisDayOnly : .everyTime, from: item.day)
        }
        let words: String
        switch target {
        case .anytime: words = "Anytime"
        case .day(let d, _, _): words = d == today() ? "today" : Labels.dayInSentence(d, today: today())
        }
        return Undo.combined("\(items.count) moved to \(words)", parts)
    }
}
