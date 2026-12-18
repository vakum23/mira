import Foundation

/// One thing Mira noticed, for the line on Today (and, if she wants, a notification).
public struct Noticing: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Codable, Sendable {
        /// A habit reached a round number of days in a row.
        case streak
        /// More things finished this week than by the same day last week.
        case finished
        /// How she slept on days she felt low, against the rest.
        case sleepMood
        /// A tracker's goal met on most of the last seven days.
        case goal

        /// The words in Settings.
        public var label: String {
            switch self {
            case .streak: "Habit streaks"
            case .finished: "What you finished this week"
            case .sleepMood: "Sleep and mood"
            case .goal: "Tracker goals"
            }
        }
    }

    public var kind: Kind
    public var text: String
}

/// Finds patterns in her own data. Rules pick the pattern and every number in the sentence
/// comes from the data; nothing is guessed. At most one line a day, and the same one all day.
public enum Noticer {
    public struct HabitRun: Sendable {
        public var title: String
        public var streak: Int
        public var unit: HabitStats.StreakUnit
        public init(title: String, streak: Int, unit: HabitStats.StreakUnit = .day) {
            self.title = title; self.streak = streak; self.unit = unit
        }
    }

    public struct GoalTracker: Sendable {
        public var name: String
        public var goal: Double
        /// The value for each of the last days, today last.
        public var lastDays: [Double]
        public init(name: String, goal: Double, lastDays: [Double]) {
            self.name = name; self.goal = goal; self.lastDays = lastDays
        }
    }

    public struct Input: Sendable {
        public var today: LocalDay
        public var weekStart: Weekday
        public var habits: [HabitRun]
        /// How many things she finished each day.
        public var finished: [LocalDay: Int]
        /// Hours slept, by the day she woke.
        public var sleep: [LocalDay: Double]
        /// Mood from 1 (low) to 5 (great), by day.
        public var mood: [LocalDay: Double]
        public var goals: [GoalTracker]

        public init(today: LocalDay, weekStart: Weekday = .monday, habits: [HabitRun] = [], finished: [LocalDay: Int] = [:],
                    sleep: [LocalDay: Double] = [:], mood: [LocalDay: Double] = [:], goals: [GoalTracker] = []) {
            self.today = today; self.weekStart = weekStart; self.habits = habits; self.finished = finished
            self.sleep = sleep; self.mood = mood; self.goals = goals
        }
    }

    /// Round numbers worth a line.
    static let milestones: Set<Int> = [7, 14, 21, 30, 50, 75, 100, 150, 200, 365]

    /// Today's line, or nil when nothing stands out (most days, on purpose).
    public static func pick(_ input: Input, off: Set<Noticing.Kind> = []) -> Noticing? {
        let found = Noticing.Kind.allCases.filter { !off.contains($0) }.compactMap { candidate($0, input) }
        guard !found.isEmpty else { return nil }
        // Turn through what she has on different days, but keep one all day.
        return found[abs(input.today.dayNumber) % found.count]
    }

    /// Every line that stands out today, for tests and Settings previews.
    public static func all(_ input: Input) -> [Noticing] {
        Noticing.Kind.allCases.compactMap { candidate($0, input) }
    }

    static func candidate(_ kind: Noticing.Kind, _ i: Input) -> Noticing? {
        switch kind {
        case .streak:
            guard let h = i.habits.filter({ milestones.contains($0.streak) }).max(by: { $0.streak < $1.streak }) else { return nil }
            let unit = h.unit == .week ? "weeks" : "days"
            return Noticing(kind: .streak, text: "\(h.title.capitalizedFirst): \(h.streak) \(unit) in a row.")

        case .finished:
            // This week so far against last week up to the same weekday.
            let start = i.today.startOfWeek(i.weekStart)
            let span = start.days(until: i.today)
            guard span >= 1 else { return nil }   // too early in the week to say
            let now = (0...span).reduce(0) { $0 + (i.finished[start.adding(days: $1)] ?? 0) }
            let lastStart = start.adding(days: -7)
            let then = (0...span).reduce(0) { $0 + (i.finished[lastStart.adding(days: $1)] ?? 0) }
            guard now >= 5, now - then >= 3 else { return nil }
            let day = i.today.weekday.fullName
            return Noticing(kind: .finished,
                            text: "You've finished \(now) things this week, \(now - then) more than by \(day) last week.")

        case .sleepMood:
            // The last 30 days with both a night's sleep and a mood.
            let days = (0..<30).map { i.today.adding(days: -$0) }.filter { i.sleep[$0] != nil && i.mood[$0] != nil }
            let low = days.filter { i.mood[$0]! <= 2 }
            let rest = days.filter { i.mood[$0]! > 2 }
            guard low.count >= 3, rest.count >= 5 else { return nil }
            let lowSleep = low.map { i.sleep[$0]! }.reduce(0, +) / Double(low.count)
            let restSleep = rest.map { i.sleep[$0]! }.reduce(0, +) / Double(rest.count)
            guard restSleep - lowSleep >= 0.75 else { return nil }
            return Noticing(kind: .sleepMood,
                            text: "On the \(low.count) days you felt low, you'd slept \(hours(lowSleep)) hours. On the others, \(hours(restSleep)).")

        case .goal:
            let met = i.goals.compactMap { t -> (String, Int, Int)? in
                let week = Array(t.lastDays.suffix(7))
                guard week.count == 7, t.goal > 0 else { return nil }
                let n = week.filter { $0 >= t.goal }.count
                return n >= 5 ? (t.name, n, week.count) : nil
            }
            guard let best = met.max(by: { $0.1 < $1.1 }) else { return nil }
            return Noticing(kind: .goal, text: "\(best.0.capitalizedFirst): goal met \(best.1) of the last \(best.2) days.")
        }
    }

    /// "6.5", "7", never "6.4999".
    static func hours(_ h: Double) -> String {
        let r = (h * 10).rounded() / 10
        return r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r)
    }
}

extension String {
    /// "spanish" → "Spanish"; the rest stays as she wrote it.
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
