import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Queries {
    /// What one tap on a number tile adds: the amount she logged last, or 1.
    public func quickStep(for tracker: Tracker) -> Double {
        let last = (tracker.logs ?? []).filter { $0.deletedAt == nil && $0.value > 0 }.max { $0.createdAt < $1.createdAt }
        return last?.value ?? 1
    }

    /// Whether a tracker's number runs on from day to day (a total, a goal) rather than starting
    /// again each day (a count).
    public func runsOn(_ tracker: Tracker) -> Bool {
        let c = tracker.config
        return c.resolvedMode == .number && c.resolvedFrom == .typed && [.goal, .total].contains(c.number ?? .total)
    }
}

extension Commands {
    /// Adds an amount to a number tracker, with a toast that says what was added and where it
    /// now stands, and Undo.
    public func add(_ amount: Double, to tracker: Tracker, on day: LocalDay) -> Undo {
        let logged = log(tracker, on: day, value: amount)
        let q = Queries(context)
        let words = TrackerWords.added(amount, unit: tracker.unit, total: q.shownValue(of: tracker, on: day),
                                       goal: tracker.goal, daily: !q.runsOn(tracker))
        return Undo(words, revert: logged.revert)
    }

    /// A new day for a countdown or a days-since tracker, with Undo.
    public func setDay(_ tracker: Tracker, to day: LocalDay) -> Undo {
        let before = (tracker.configData, tracker.targetDayISO)
        var c = tracker.config
        c.day = day
        tracker.config = c
        if c.number == .until || tracker.kind == .countdown { tracker.targetDay = day }
        try? context.save()
        return Undo("New date · \(Labels.monthDay(day))") { [self] in
            (tracker.configData, tracker.targetDayISO) = before
            try self.context.save()
        }
    }

    /// The length of the book or show a tracker follows, when it wasn't known.
    public func setLength(of item: CollectionItem, to total: Double) -> Undo {
        let before = item.total
        item.total = total
        try? context.save()
        return Undo("Length · \(Labels.number(total))") { [self] in
            item.total = before
            try self.context.save()
        }
    }
}
