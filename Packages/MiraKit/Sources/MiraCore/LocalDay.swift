import Foundation

/// A calendar day with no time and no time zone, such as 2026-12-17.
///
/// Mira plans in days, so most of the model stores a `LocalDay` (as its ISO string)
/// instead of a `Date`. Arithmetic is pure integer math on the proleptic Gregorian
/// calendar, which keeps it deterministic in tests and across time zones.
public struct LocalDay: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    /// Creates a day, or returns nil when the day doesn't exist (Feb 30).
    public init?(year: Int, month: Int, day: Int) {
        guard (1...12).contains(month), day >= 1, day <= LocalDay.daysIn(month: month, year: year) else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    private init(unchecked year: Int, _ month: Int, _ day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Parses "YYYY-MM-DD".
    public init?(iso: String) {
        let parts = iso.split(separator: "-")
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return nil }
        self.init(year: y, month: m, day: d)
    }

    /// The day `date` falls on in `calendar`'s time zone.
    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(unchecked: c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    public static func today(calendar: Calendar = .current, now: Date = Date()) -> LocalDay {
        LocalDay(now, calendar: calendar)
    }

    public var iso: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public var description: String { iso }

    // MARK: Codable as a plain ISO string

    public init(from decoder: Decoder) throws {
        let s = try decoder.singleValueContainer().decode(String.self)
        guard let d = LocalDay(iso: s) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad day \(s)"))
        }
        self = d
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(iso)
    }

    // MARK: Arithmetic

    public static func < (a: LocalDay, b: LocalDay) -> Bool { a.dayNumber < b.dayNumber }

    /// Days since 1970-01-01 (Howard Hinnant's days_from_civil).
    public var dayNumber: Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    public init(dayNumber z0: Int) {
        let z = z0 + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        let y = yoe + era * 400 + (m <= 2 ? 1 : 0)
        self.init(unchecked: y, m, d)
    }

    public func adding(days n: Int) -> LocalDay { LocalDay(dayNumber: dayNumber + n) }

    /// Same day of month `n` months later, or nil when that month is too short.
    public func adding(months n: Int) -> LocalDay? {
        let total = year * 12 + (month - 1) + n
        return LocalDay(year: total / 12, month: total % 12 + 1, day: day)
    }

    /// Same day of month `n` months later, clamped to the month's last day.
    public func addingClamped(months n: Int) -> LocalDay {
        let total = year * 12 + (month - 1) + n
        let y = total / 12, m = total % 12 + 1
        return LocalDay(unchecked: y, m, min(day, LocalDay.daysIn(month: m, year: y)))
    }

    public func days(until other: LocalDay) -> Int { other.dayNumber - dayNumber }

    public var weekday: Weekday {
        // 1970-01-01 was a Thursday (Mon = 0 → Thu = 3).
        Weekday(rawValue: ((dayNumber % 7) + 7 + 3) % 7)!
    }

    public var firstOfMonth: LocalDay { LocalDay(unchecked: year, month, 1) }

    /// The first day of this day's week, for a week that starts on `start`.
    public func startOfWeek(_ start: Weekday = .monday) -> LocalDay {
        let back = (weekday.rawValue - start.rawValue + 7) % 7
        return adding(days: -back)
    }

    public var monthsSinceEpoch: Int { year * 12 + (month - 1) }

    /// Midnight at the start of this day in `calendar`'s time zone.
    public func date(calendar: Calendar = .current, minute: Int = 0) -> Date {
        var c = DateComponents()
        c.year = year; c.month = month; c.day = day
        c.hour = minute / 60; c.minute = minute % 60
        return calendar.date(from: c) ?? Date(timeIntervalSince1970: TimeInterval(dayNumber) * 86_400)
    }

    public static func daysIn(month: Int, year: Int) -> Int {
        switch month {
        case 2: return (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }
}

/// Days of the week, Monday first. Raw values match the prototype (Mon = 0).
public enum Weekday: Int, CaseIterable, Codable, Sendable, Comparable {
    case monday, tuesday, wednesday, thursday, friday, saturday, sunday

    public static func < (a: Weekday, b: Weekday) -> Bool { a.rawValue < b.rawValue }

    public var isWeekday: Bool { rawValue < 5 }

    public var short: String {
        ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][rawValue]
    }

    public var initial: String {
        ["M", "T", "W", "T", "F", "S", "S"][rawValue]
    }

    /// "Thursday".
    public var fullName: String {
        ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"][rawValue]
    }

    /// Days of the week in display order for a week starting on `start`.
    public static func ordered(from start: Weekday) -> [Weekday] {
        (0..<7).map { Weekday(rawValue: (start.rawValue + $0) % 7)! }
    }
}
