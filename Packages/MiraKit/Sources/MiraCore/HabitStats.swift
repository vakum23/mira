import Foundation

/// How often a habit is meant to happen.
public enum HabitRhythm: Hashable, Codable, Sendable {
    /// The rhythm a typed repeat means for a habit: "every monday" is Mondays, "weekdays" is
    /// Monday to Friday, and anything else (or nothing said) is every day.
    public init(repeat rule: RepeatRule?, start: LocalDay) {
        guard let rule else { self = .daily; return }
        switch rule.freq {
        case .weekdays: self = .onDays([.monday, .tuesday, .wednesday, .thursday, .friday])
        case .weekly: self = .onDays(rule.days.isEmpty ? [start.weekday] : rule.days)
        case .custom where rule.unit == .week && rule.every == 1:
            self = .onDays(rule.days.isEmpty ? [start.weekday] : rule.days)
        default: self = .daily
        }
    }

    /// What one quick tap logs for an amount habit, the same on Today, Vision and the Watch:
    /// half the day's goal, at least 1 ("8 glasses" logs 4). Nil for other rhythms.
    public var quickStep: Double? {
        if case .amountPerDay(let goal) = self { return max(1, (goal / 2).rounded()) }
        return nil
    }

    /// Once every day.
    case daily
    /// On chosen days of the week.
    case onDays([Weekday])
    /// A number of times in each week, on any days.
    case timesPerWeek(Int)
    /// An amount each day, such as 15,000 steps or 20 pages.
    case amountPerDay(Double)

    /// The words shown under the habit: "every day", "3 times a week", "15,000 a day".
    public func label(unit: String?) -> String {
        switch self {
        case .daily: return "every day"
        case .onDays(let days):
            if days.count == 7 { return "every day" }
            if Set(days) == Set(Weekday.allCases.filter(\.isWeekday)) { return "weekdays" }
            return days.sorted().map(\.short).joined(separator: " · ")
        case .timesPerWeek(let n): return n == 1 ? "once a week" : "\(n) times a week"
        case .amountPerDay(let a):
            let f = NumberFormatter()
            f.numberStyle = .decimal
            f.maximumFractionDigits = 1
            let amount = f.string(from: NSNumber(value: a)) ?? "\(a)"
            if let unit, !unit.isEmpty { return "\(amount) \(unit) a day" }
            return "\(amount) a day"
        }
    }
}

/// Everything shown about a habit (rings, streaks, week dots) is computed here from its logs.
/// Nothing in this struct is ever stored.
public struct HabitStats: Equatable, Sendable {
    /// Today's value: 1 for a done check, or the amount so far.
    public var todayValue: Double
    /// Fraction of today's goal, 0 to 1. For weekly habits, the fraction of this week's goal.
    public var progress: Double
    public var isDoneToday: Bool
    /// Days in a row (or weeks in a row for weekly habits) the goal was met.
    public var streak: Int
    public var streakUnit: StreakUnit
    /// Times done this week, for weekly habits.
    public var countThisWeek: Int
    /// One value per day of this week, from its first day. nil = not scheduled that day.
    public var week: [Double?]

    public enum StreakUnit: String, Sendable { case day, week }

    /// This week's goal: N for "N times a week", or the days it's due this week.
    public var weekTarget: Int = 0
    /// Days this week the goal was met (for "N times a week", days with any log).
    public var weekMet: Int = 0
    /// What's left this week: of the N for "N times a week" (QA, Dec 19), otherwise the due
    /// days still to come, counting today when it's due and not yet met.
    public var weekLeft: Int = 0

    /// - Parameters:
    ///   - logs: value per day. A missing day counts as 0.
    ///   - weekStart: the first day of the week from Settings.
    public static func compute(rhythm: HabitRhythm, logs: [LocalDay: Double], today: LocalDay,
                               weekStart: Weekday = .monday, startedOn: LocalDay? = nil) -> HabitStats {
        let value: (LocalDay) -> Double = { logs[$0] ?? 0 }
        let thisWeekStart = today.startOfWeek(weekStart)
        let weekDays = (0..<7).map { thisWeekStart.adding(days: $0) }
        let earliest = startedOn ?? logs.keys.min() ?? today

        switch rhythm {
        case .timesPerWeek(let target):
            let count = weekDays.filter { $0 <= today && value($0) > 0 }.count
            var streak = count >= target ? 1 : 0
            var ws = thisWeekStart.adding(days: -7)
            while ws.adding(days: 6) >= earliest {
                let done = (0..<7).filter { value(ws.adding(days: $0)) > 0 }.count
                guard done >= target else { break }
                streak += 1
                ws = ws.adding(days: -7)
            }
            return HabitStats(
                todayValue: value(today),
                progress: min(1, Double(count) / Double(max(1, target))),
                isDoneToday: value(today) > 0,
                streak: streak, streakUnit: .week, countThisWeek: count,
                week: weekDays.map { $0 <= today ? value($0) : 0 },
                weekTarget: target, weekMet: count, weekLeft: max(0, target - count))
        default:
            let goal = rhythm.dailyGoal
            let scheduled: (LocalDay) -> Bool = { rhythm.isScheduled(on: $0) }
            let met: (LocalDay) -> Bool = { value($0) >= goal }

            // Today counts toward the streak once met, but an open today never breaks it.
            var streak = scheduled(today) && met(today) ? 1 : 0
            var d = today.adding(days: -1)
            while d >= earliest {
                if scheduled(d) {
                    guard met(d) else { break }
                    streak += 1
                }
                d = d.adding(days: -1)
            }
            let due = weekDays.filter(scheduled)
            let metCount = due.filter { $0 <= today && met($0) }.count
            let left = due.filter { $0 > today }.count + (scheduled(today) && !met(today) ? 1 : 0)
            return HabitStats(
                todayValue: value(today),
                progress: min(1, value(today) / max(goal, 0.0001)),
                isDoneToday: met(today),
                streak: streak, streakUnit: .day,
                countThisWeek: weekDays.filter { $0 <= today && met($0) }.count,
                week: weekDays.map { scheduled($0) ? ($0 <= today ? value($0) : 0) : nil },
                weekTarget: due.count, weekMet: metCount, weekLeft: left)
        }
    }
}

extension HabitRhythm {
    /// The amount that counts as done for one day.
    public var dailyGoal: Double {
        if case .amountPerDay(let a) = self { return a }
        return 1
    }

    public var isAmount: Bool {
        if case .amountPerDay = self { return true }
        return false
    }

    public func isScheduled(on day: LocalDay) -> Bool {
        switch self {
        case .onDays(let days): return days.contains(day.weekday)
        default: return true
        }
    }
}
