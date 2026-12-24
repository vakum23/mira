import Foundation
import SwiftData
import MiraCore
import MiraModel

/// Morning, afternoon or evening. Today changes its cards with the phase.
public enum DayPhase: String, Sendable, CaseIterable {
    case morning, midday, evening

    public init(minute: Int) {
        switch minute {
        case ..<(12 * 60): self = .morning
        case ..<(17 * 60): self = .midday
        default: self = .evening
        }
    }
}

extension Commands {
    /// The day's record, made on first use.
    func record(for day: LocalDay) -> DayRecord {
        if let r = Queries(context).dayRecord(on: day) { return r }
        let r = DayRecord(day: day)
        context.insert(r)
        return r
    }

    /// Start the day: saves the intention.
    public func startDay(_ day: LocalDay, intention: String) -> Undo {
        let r = record(for: day)
        let before = (r.intention, r.startedAt)
        r.intention = intention.trimmingCharacters(in: .whitespacesAndNewlines)
        r.startedAt = Date()
        try? context.save()
        return Undo("Day started") { [self] in
            r.intention = before.0
            r.startedAt = before.1
            try? self.context.save()
        }
    }

    public func dismissStart(_ day: LocalDay) -> Undo {
        let r = record(for: day)
        r.dismissedStart = true
        try? context.save()
        return Undo("Start the day dismissed") { [self] in
            r.dismissedStart = false
            try? self.context.save()
        }
    }

    /// Open tasks on `day` move to the next day; the day stays open (the Close out nudge's button).
    public func moveOpen(from day: LocalDay) -> Undo {
        let tomorrow = day.adding(days: 1)
        let open = Queries(context).items(on: day).filter { $0.kind == .task && $0.status == .open }
        let moves = open.map { item in
            move(item.entry, to: .day(tomorrow), scope: item.isOccurrence ? .thisDayOnly : .everyTime, from: item.day)
        }
        let n = open.count
        return Undo(n == 1 ? "1 moved to tomorrow" : "\(n) moved to tomorrow") {
            for m in moves.reversed() { try m.revert() }
        }
    }

    /// Close out the night: open tasks move to tomorrow, and the note is saved. One Undo.
    public func closeDay(_ day: LocalDay, note: String) -> Undo {
        let r = record(for: day)
        let before = (r.closedAt, r.closeNote)
        let tomorrow = day.adding(days: 1)
        let open = Queries(context).items(on: day).filter { $0.kind == .task && $0.status == .open }
        let moves = open.map { item in
            move(item.entry, to: .day(tomorrow), scope: item.isOccurrence ? .thisDayOnly : .everyTime, from: item.day)
        }
        r.closedAt = Date()
        r.closeNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        try? context.save()
        let n = open.count
        return Undo(n == 0 ? "Day closed" : "Day closed · \(n) moved to tomorrow") { [self] in
            for m in moves.reversed() { try m.revert() }
            r.closedAt = before.0
            r.closeNote = before.1
            try? self.context.save()
        }
    }

    public func reopenDay(_ day: LocalDay) -> Undo {
        let r = record(for: day)
        let before = r.closedAt
        r.closedAt = nil
        try? context.save()
        return Undo("Day reopened") { [self] in
            r.closedAt = before
            try? self.context.save()
        }
    }

    /// Checks a routine step for `day`. A step tied to a habit logs the habit too.
    public func toggleStep(_ step: RoutineStep, on day: LocalDay) -> Undo {
        let r = record(for: day)
        let id = step.id.uuidString
        let wasDone = r.doneStepIDs.contains(id)
        if wasDone { r.doneStepIDs.removeAll { $0 == id } } else { r.doneStepIDs.append(id) }
        var habitUndo: Undo?
        if let hid = step.habitID, let habit = Queries(context).habits().first(where: { $0.id == hid }) {
            let doneToday = Queries(context).stats(for: habit, today: day).isDoneToday
            if doneToday == wasDone { habitUndo = log(habit, on: day) }
        }
        try? context.save()
        return Undo(wasDone ? "Not done" : "Done") { [self] in
            if wasDone { r.doneStepIDs.append(id) } else { r.doneStepIDs.removeAll { $0 == id } }
            try habitUndo?.revert()
            try? self.context.save()
        }
    }
}

extension Queries {
    /// Mira's one line under the date. Short and useful; she never narrates.
    public func miraLine(on day: LocalDay, minute: Int) -> String {
        let items = items(on: day)
        // Long events count too (build 13: a 4-hour event was skipped as if the day were empty).
        let upcoming = items.filter { ($0.startMinute ?? -1) > minute && !$0.isDone }
        let openTasks = items.filter { $0.kind == .task && !$0.isDone }
        // Open tasks from earlier days are said apart: "4 to do · 3 from earlier."
        let earlier = day <= LocalDay.today() ? earlierOpen(before: day).count : 0
        let more = earlier > 0 ? " · \(earlier) from earlier" : ""
        // A day with nothing on it isn't told it's done (build 14, 5.58): no tasks, no habits
        // due and nothing from earlier.
        let nothing = earlier == 0 && !items.contains { $0.kind == .task } && habitsDue(on: day).isEmpty
        let empty = "Nothing on your list today."
        switch DayPhase(minute: minute) {
        case .morning:
            if let next = upcoming.first(where: { $0.kind == .event }), let m = next.startMinute {
                let busy = items.filter { $0.kind == .event && $0.startMinute != nil }.count
                return busy <= 3 ? "Easy morning. \(next.title.capitalizedFirst) at \(Labels.time(minute: m))."
                                 : "\(next.title.capitalizedFirst) at \(Labels.time(minute: m))."
            }
            if openTasks.isEmpty { return earlier > 0 ? "\(earlier) open from earlier." : nothing ? empty : "A clear day." }
            return "\(openTasks.count) to do\(more.isEmpty ? " today" : more)."
        case .midday:
            if let next = upcoming.first, let m = next.startMinute {
                return "Next: \(next.title) at \(Labels.time(minute: m))."
            }
            if openTasks.isEmpty { return earlier > 0 ? "\(earlier) open from earlier." : nothing ? empty : "Everything's done." }
            return "\(openTasks.count) left\(more.isEmpty ? " for today" : more)."
        case .evening:
            if let last = openTasks.last {
                return openTasks.count == 1 ? "\(last.title.capitalizedFirst) is the last thing open." : "\(openTasks.count) still open."
            }
            return nothing ? empty : "Everything's done. Rest well."
        }
    }

    /// Routines for `day` (a routine for some days only shows on those), with how many steps are
    /// done; `everyDay` adds the ones that aren't for `day`, for the Habits page.
    public func routineProgress(on day: LocalDay, everyDay: Bool = false) -> [(routine: Routine, done: Int, total: Int)] {
        let record = dayRecord(on: day)
        return routines().filter { everyDay || $0.isDue(on: day) }.map { r in
            let ids = Set(record?.doneStepIDs ?? [])
            return (r, r.steps.filter { ids.contains($0.id.uuidString) }.count, r.steps.count)
        }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
