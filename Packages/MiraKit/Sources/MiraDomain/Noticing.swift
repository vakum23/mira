import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Queries {
    /// What Mira's rules see in her own data today: habit runs, what she finished, sleep and
    /// mood, tracker goals. Every number comes from here.
    public func noticingInput(today: LocalDay, weekStart: Weekday = .monday) -> Noticer.Input {
        let habits = habits().filter { !$0.isPaused }.map { h -> Noticer.HabitRun in
            let s = stats(for: h, today: today, weekStart: weekStart)
            return Noticer.HabitRun(title: h.title, streak: s.streak, unit: s.streakUnit)
        }
        let since = today.adding(days: -14).date()
        let done = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate {
            $0.deletedAt == nil && $0.doneAt != nil
        }))) ?? []
        var finished: [LocalDay: Int] = [:]
        for e in done { if let at = e.doneAt, at >= since { finished[LocalDay(at), default: 0] += 1 } }

        let trackers = trackers()
        let month = (0..<30).map { today.adding(days: -$0) }
        var sleep: [LocalDay: Double] = [:]
        var mood: [LocalDay: Double] = [:]
        if let t = trackers.first(where: { $0.kind == .sleep }) {
            for d in month { let v = t.total(on: d); if v > 0 { sleep[d] = v } }
        }
        if let t = trackers.first(where: { $0.kind == .mood }) {
            for d in month { if let log = t.latest(on: d) { mood[d] = log.value } }
        }
        // The seven days before today: today isn't over, so it can't miss a goal yet.
        let week = (1...7).reversed().map { today.adding(days: -$0) }
        // Only daily goals: a reading or watching goal is a whole book or season, not a day's.
        let goals = trackers.filter { ($0.goal ?? 0) > 0 && ![.mood, .reading, .watching, .countdown].contains($0.kind) }.map {
            Noticer.GoalTracker(name: $0.name, goal: $0.goal!, lastDays: week.map($0.total(on:)))
        }
        return Noticer.Input(today: today, weekStart: weekStart, habits: habits, finished: finished,
                             sleep: sleep, mood: mood, goals: goals)
    }

    /// Today's "Mira noticed" line, if anything stands out and she hasn't turned that kind off.
    public func noticed(today: LocalDay, weekStart: Weekday = .monday, off: Set<Noticing.Kind> = []) -> Noticing? {
        Noticer.pick(noticingInput(today: today, weekStart: weekStart), off: off)
    }
}
