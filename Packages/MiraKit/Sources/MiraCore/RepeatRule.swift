import Foundation

/// How an item repeats. A value, not a model: it is stored inside the item it belongs to.
///
/// Mirrors the prototype's rule shape:
/// `{ freq: none | daily | weekdays | weekly | monthly | custom, every, unit: day | week | month, days, until }`.
public struct RepeatRule: Hashable, Codable, Sendable {
    public enum Frequency: String, Codable, Sendable, CaseIterable {
        case none, daily, weekdays, weekly, monthly, custom
    }

    public enum Unit: String, Codable, Sendable, CaseIterable {
        case day, week, month
    }

    public var freq: Frequency
    /// For `custom`: repeat every `every` units. Always at least 1.
    public var every: Int
    /// For `custom`.
    public var unit: Unit
    /// For `weekly` and `custom` weeks. Empty means "the start day's weekday".
    public var days: [Weekday]
    /// Last day the item may land on, inclusive.
    public var until: LocalDay?

    public init(freq: Frequency, every: Int = 1, unit: Unit = .week, days: [Weekday] = [], until: LocalDay? = nil) {
        self.freq = freq
        self.every = max(1, every)
        self.unit = unit
        self.days = days.sorted()
        self.until = until
    }

    public static let once = RepeatRule(freq: .none)
    public static let daily = RepeatRule(freq: .daily)
    public static let weekdays = RepeatRule(freq: .weekdays)
    public static let monthly = RepeatRule(freq: .monthly)
    public static func weekly(_ days: [Weekday] = []) -> RepeatRule { RepeatRule(freq: .weekly, days: days) }

    public var repeats: Bool { freq != .none }
    /// Comes round less than weekly (monthly, yearly, every 2 weeks or more): a missed one is
    /// kept in sight until it's done, skipped or the next comes (build 13). Daily and weekly ones
    /// come round again soon, so a missed one isn't carried.
    public var comesRoundSlowly: Bool {
        switch freq {
        case .none, .daily, .weekdays, .weekly: false
        case .monthly: true
        case .custom:
            switch unit {
            case .month: true
            case .week: every >= 2
            case .day: every >= 8
            }
        }
    }
}

/// Answers every "does this repeat land on this day?" question in the app.
public enum RecurrenceEngine {
    /// True when an item that starts on `start` with `rule` lands on `day`.
    /// The start day always counts, so the item shows where it was first placed.
    /// `weekStart` is the first day of her week: "every 2 weeks" counts her weeks, not Monday's
    /// (calendar review, architect 10).
    public static func occurs(_ rule: RepeatRule?, start: LocalDay, on day: LocalDay, weekStart: Weekday = .monday) -> Bool {
        if day == start { return true }
        guard let rule, rule.repeats, day > start else { return false }
        if let until = rule.until, day > until { return false }

        let n = start.days(until: day)
        let weekday = day.weekday
        let days = rule.days.isEmpty ? [start.weekday] : rule.days

        switch rule.freq {
        case .none:
            return false
        case .daily:
            return true
        case .weekdays:
            return weekday.isWeekday
        case .weekly:
            return days.contains(weekday)
        case .monthly:
            return day.day == start.day
        case .custom:
            switch rule.unit {
            case .day:
                return n % rule.every == 0
            case .month:
                let months = day.monthsSinceEpoch - start.monthsSinceEpoch
                return day.day == start.day && months % rule.every == 0
            case .week:
                // Weeks are counted in her weeks (from `weekStart`), from the week that holds the start day.
                let offset = (start.weekday.rawValue - weekStart.rawValue + 7) % 7
                let weekIndex = (n + offset) / 7
                return days.contains(weekday) && weekIndex % rule.every == 0
            }
        }
    }

    /// Every day from `range` the item lands on, in order.
    public static func occurrences(_ rule: RepeatRule?, start: LocalDay, in range: ClosedRange<LocalDay>,
                                   weekStart: Weekday = .monday) -> [LocalDay] {
        let from = max(range.lowerBound, start)
        var upper = range.upperBound
        if let until = rule?.until { upper = min(upper, max(until, start)) }
        guard from <= upper else { return [] }
        guard rule?.repeats == true else { return range.contains(start) ? [start] : [] }
        return (from.dayNumber...upper.dayNumber)
            .map(LocalDay.init(dayNumber:))
            .filter { occurs(rule, start: start, on: $0, weekStart: weekStart) }
    }

    /// The first day after `day` the item lands on, looking at most `horizon` days ahead.
    public static func next(_ rule: RepeatRule?, start: LocalDay, after day: LocalDay, horizon: Int = 800,
                            weekStart: Weekday = .monday) -> LocalDay? {
        if day < start { return start }
        guard rule?.repeats == true else { return nil }
        var d = day.adding(days: 1)
        for _ in 0..<horizon {
            if let until = rule?.until, d > until { return nil }
            if occurs(rule, start: start, on: d, weekStart: weekStart) { return d }
            d = d.adding(days: 1)
        }
        return nil
    }
}
