import Foundation

/// The words Mira shows for days, times and repeats. Sentence case, plain words.
public enum Labels {
    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    private static let longMonths = ["January", "February", "March", "April", "May", "June", "July",
                                     "August", "September", "October", "November", "December"]

    /// "Today", "Tomorrow", or "Fri, Dec 18" (with the year when it isn't `today`'s year).
    /// A number as she'd write it: 8, 2.5, 10000 (no trailing .0).
    public static func number(_ v: Double) -> String {
        v.rounded() == v ? String(Int(v)) : String(format: "%.1f", v)
    }

    public static func day(_ day: LocalDay, today: LocalDay) -> String {
        if day == today { return "Today" }
        if day == today.adding(days: 1) { return "Tomorrow" }
        if day == today.adding(days: -1) { return "Yesterday" }
        let base = "\(day.weekday.short), \(months[day.month - 1]) \(day.day)"
        return day.year == today.year ? base : "\(base), \(day.year)"
    }

    /// `day(_:today:)` for the middle of a sentence: "today", "tomorrow", "yesterday", else "Fri, Dec 18".
    public static func dayInSentence(_ day: LocalDay, today: LocalDay) -> String {
        abs(today.days(until: day)) <= 1 ? self.day(day, today: today).lowercased() : self.day(day, today: today)
    }

    /// "Dec 18", for birthdays and compact rows.
    public static func monthDay(_ day: LocalDay) -> String {
        "\(months[day.month - 1]) \(day.day)"
    }

    public static func monthName(_ month: Int) -> String { longMonths[month - 1] }
    public static func shortMonthName(_ month: Int) -> String { months[month - 1] }

    /// "4:45 PM" for minute 1005. `withPeriod: false` gives "4:45".
    public static func time(minute: Int, withPeriod: Bool = true) -> String {
        let m = ((minute % 1440) + 1440) % 1440
        let h = m / 60, mm = m % 60
        let h12 = (h + 11) % 12 + 1
        let base = mm == 0 && withPeriod ? "\(h12)" : String(format: "%d:%02d", h12, mm)
        return withPeriod ? "\(base) \(h < 12 ? "AM" : "PM")" : base
    }

    /// "30m", "1h", "1h 15m".
    public static func duration(minutes: Int) -> String {
        if minutes < 60 { return "\(minutes)m" }
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "\(h)h" : "\(h)h \(m)m"
    }

    /// "Once", "Every day", "Weekdays", "Every Mon, Thu", "Every 2 weeks on Tue until Fri, Jan 9".
    public static func repeatRule(_ rule: RepeatRule?, today: LocalDay) -> String {
        guard let rule, rule.repeats else { return "Once" }
        let until = rule.until.map { " until " + day($0, today: today) } ?? ""
        let days = rule.days.sorted().map(\.short).joined(separator: ", ")
        switch rule.freq {
        case .none: return "Once"
        case .daily: return "Every day" + until
        case .weekdays: return "Weekdays" + until
        case .monthly: return "Every month" + until
        case .weekly: return "Every " + (days.isEmpty ? "week" : days) + until
        case .custom:
            let n = rule.every, unit = rule.unit.rawValue
            if n == 1 && rule.unit == .week && !days.isEmpty { return "Every " + days + until }
            let every = n > 1 ? "\(n) \(unit)s" : unit
            let on = rule.unit == .week && !days.isEmpty ? " on " + days : ""
            return "Every \(every)\(on)\(until)"
        }
    }
}
