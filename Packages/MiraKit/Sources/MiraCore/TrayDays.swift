import Foundation

/// The days Move to offers as one tap from the week's tray: the week on screen from today on,
/// or the next seven days when that week is over (UX review W9).
public enum TrayDays {
    public static func quick(week: [LocalDay], today: LocalDay) -> [LocalDay] {
        let ahead = week.filter { $0 >= today }
        return ahead.isEmpty ? (0..<7).map { today.adding(days: $0) } : ahead
    }

    /// What the one-tap days are called: "This week", "Next week", or "Week of Jan 4" — never
    /// "This week" over next week's days (UX recheck N13).
    public static func title(_ days: [LocalDay], today: LocalDay, weekStart: Weekday = .monday) -> String {
        guard let first = days.first else { return "This week" }
        let gap = today.startOfWeek(weekStart).days(until: first.startOfWeek(weekStart)) / 7
        switch gap {
        case ...0: return "This week"
        case 1: return "Next week"
        default: return "Week of \(Labels.monthDay(first.startOfWeek(weekStart)))"
        }
    }

    /// A chip's words: "Today", "Tomorrow", else "Mon 28"; the week is in the title, so no month or year.
    public static func chip(_ d: LocalDay, today: LocalDay) -> String {
        if d == today { return "Today" }
        if d == today.adding(days: 1) { return "Tomorrow" }
        return "\(d.weekday.short) \(d.day)"
    }
}
