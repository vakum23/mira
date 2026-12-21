import Foundation

/// When a ticked repeating task comes round again, said the way a person would: "back tomorrow",
/// "back Fri", "back Jan 3" (UX review P3: a ticked repeat said nothing about coming back).
public enum ComesBack {
    public static func label(_ next: LocalDay?, after day: LocalDay) -> String? {
        guard let next, next > day else { return nil }
        let gap = day.days(until: next)
        if gap == 1 { return "back tomorrow" }
        if gap < 7 { return "back \(next.weekday.short)" }
        return "back \(Labels.shortMonthName(next.month)) \(next.day)"
    }
}
