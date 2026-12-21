import Foundation

/// How a habit is going in a week or a month, in words that read as its goal (UI review 2, 14):
/// a daily habit on Monday is "1 of 7 days", not "1 of 1", and a weekly one counts weeks.
public enum HabitPeriod {
    /// "Every day", "Once a week": the rhythm once, in sentence case (UI review 3).
    public static func rhythm(_ r: HabitRhythm, unit: String?) -> String {
        let l = r.label(unit: unit)
        return l.prefix(1).uppercased() + l.dropFirst()
    }

    /// The week so far against the whole week's goal.
    /// - Parameters: `metDays` days met so far; `dueDays` days due in the whole week;
    ///   `times` times logged this week (for "N times a week").
    public static func week(_ r: HabitRhythm, metDays: Int, dueDays: Int, times: Int) -> String {
        switch r {
        case .timesPerWeek(let n): return times == 0 ? "none yet this week" : "\(times) of \(n) this week"
        case .amountPerDay: return "\(metDays) of \(dueDays) days met"
        default: return metDays == 0 ? "none yet this week" : "\(metDays) of \(dueDays) days"
        }
    }

    /// The weeks of a month a weekly habit is counted in: each week that starts in the month,
    /// up to today's.
    public static func weeks(in month: LocalDay, today: LocalDay, weekStart: Weekday) -> [LocalDay] {
        let n = LocalDay.daysIn(month: month.month, year: month.year)
        let last = min(month.adding(days: n - 1), today)
        var out: [LocalDay] = []
        var d = month.startOfWeek(weekStart)
        if d < month { d = d.adding(days: 7) }
        while d <= last { out.append(d); d = d.adding(days: 7) }
        if out.isEmpty, month <= today { out.append(month.startOfWeek(weekStart)) }
        return out
    }

    /// "2 of 3 weeks".
    public static func monthOfWeeks(met: Int, weeks: Int) -> String { "\(met) of \(weeks) week\(weeks == 1 ? "" : "s")" }
}
