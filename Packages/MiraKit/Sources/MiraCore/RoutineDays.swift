import Foundation

/// The days a routine is for: some weekdays (every week, or every few weeks counted from
/// `since`), some days of the month, or both. A routine with none is for every day.
public struct RoutineDays: Codable, Hashable, Sendable {
    public var weekdays: [Weekday]
    public var everyWeeks: Int
    public var monthDays: [Int]
    /// The week "every 2 weeks" counts from.
    public var since: LocalDay

    public init(weekdays: [Weekday] = [], everyWeeks: Int = 1, monthDays: [Int] = [], since: LocalDay) {
        self.weekdays = weekdays.sorted()
        self.everyWeeks = max(1, everyWeeks)
        self.monthDays = monthDays.sorted()
        self.since = since
    }

    /// True when the routine is for `day`.
    public func isDue(on day: LocalDay) -> Bool {
        if monthDays.contains(day.day) { return true }
        guard weekdays.contains(day.weekday) else { return false }
        if everyWeeks == 1 { return true }
        let weeks = Self.monday(of: since).days(until: Self.monday(of: day)) / 7
        return weeks >= 0 && weeks % everyWeeks == 0
    }

    /// "Mon, Wed", "Every other Sun", "1st and 15th".
    public var label: String {
        var parts: [String] = []
        if !weekdays.isEmpty {
            let names = weekdays.count == 5 && weekdays.allSatisfy(\.isWeekday) ? "Weekdays" : weekdays.map(\.short).joined(separator: ", ")
            switch everyWeeks {
            case 1: parts.append(names)
            case 2: parts.append("Every other \(names)")
            default: parts.append("Every \(everyWeeks) weeks, \(names)")
            }
        }
        if !monthDays.isEmpty {
            let days = monthDays.map(Self.ordinal)
            parts.append(days.count == 1 ? days[0] : days.dropLast().joined(separator: ", ") + " and " + days.last!)
        }
        return parts.joined(separator: " · ")
    }

    static func monday(of day: LocalDay) -> LocalDay { day.adding(days: -day.weekday.rawValue) }

    static func ordinal(_ n: Int) -> String {
        let s = (11...13).contains(n % 100) ? "th" : [1: "st", 2: "nd", 3: "rd"][n % 10] ?? "th"
        return "\(n)\(s)"
    }

    /// A Nebula routine's repeat; nil for every day (and for what names every day of the week).
    /// `custom:<every>:week:<mask>` (Mon=1 … Sun=64), `monthdays:1,15`, `daily`, `weekly`.
    public static func nebula(_ raw: String?, since: LocalDay) -> RoutineDays? {
        let s = (raw ?? "").trimmingCharacters(in: .whitespaces).lowercased()
        if s.hasPrefix("monthdays:") {
            let days = s.dropFirst("monthdays:".count).split(separator: ",")
                .compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }.filter { (1...31).contains($0) }
            return days.isEmpty ? nil : RoutineDays(monthDays: Array(Set(days)), since: since)
        }
        if s == "weekly" { return RoutineDays(weekdays: [since.weekday], since: since) }
        if s.hasPrefix("custom:") {
            let parts = s.split(separator: ":").map(String.init)
            guard parts.count >= 4, parts[2] == "week", let every = Int(parts[1]), let mask = Int(parts[3]) else { return nil }
            let days = NebulaRecurrence.weekdays(mask)
            if days.isEmpty || (days.count == 7 && every <= 1) { return nil }
            return RoutineDays(weekdays: days, everyWeeks: every, since: since)
        }
        return nil
    }

    /// Morning, midday or evening, read from a title ("Morning skin", "PM routine", "🌙 wind down"):
    /// the backup keeps no time, so this is how routines are put in the day's order.
    public enum Part: Int, Sendable { case morning, midday, evening }

    public static func part(of title: String) -> Part {
        let t = title.lowercased()
        let words = Set(t.split(whereSeparator: { !$0.isLetter }).map(String.init))
        let moons = Set("🌙🌜🌛🌚".unicodeScalars)
        if t.unicodeScalars.contains(where: moons.contains) || t.contains("night") || t.contains("evening") || t.contains("bedtime") || words.contains("pm") {
            return .evening
        }
        let suns = Set("☀🌅🌞🌄".unicodeScalars)
        if t.unicodeScalars.contains(where: suns.contains) || t.contains("morning") || words.contains("am") || words.contains("wake") {
            return .morning
        }
        return .midday
    }
}
