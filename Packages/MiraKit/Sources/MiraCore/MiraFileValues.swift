import Foundation

// How the Mira file writes days, times, repeats and choices: plain words a person can type, read
// forgivingly. Each one throws `MiraUnreadable` with a sentence when it can't be read.

/// Why something in a Mira file couldn't be read, in plain words.
public struct MiraUnreadable: Error, Equatable, Sendable {
    public let why: String
    public init(_ why: String) { self.why = why }
}

/// A day, "2027-03-01". "2027-01-06 07:00" reads too, as a day with a time.
public struct MiraDate: Codable, Hashable, Sendable {
    public var day: LocalDay
    /// The time that came with the day. Mira writes times on their own, under "time".
    public var minute: Int?

    public init(_ day: LocalDay) { self.day = day }

    public init(text: String) throws {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let day = LocalDay(iso: String(s.prefix(10))) else {
            throw MiraUnreadable("“\(text)” isn't a date Mira knows. Dates look like 2027-03-01")
        }
        self.day = day
        var rest = s.dropFirst(10)
        if rest.first == "T" { rest = rest.dropFirst() }
        // Any zone after the time is left out: times in the file are local.
        let clock = rest.prefix { !"Z+-".contains($0) }.trimmingCharacters(in: .whitespaces)
        if !clock.isEmpty { minute = try MiraClock(text: clock).minute }
    }

    public init(from decoder: Decoder) throws { try self.init(text: MiraText.string(decoder, "a date such as 2027-03-01")) }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(day.iso)
    }
}

/// A time of day, "19:30". "7:30 pm" reads too.
public struct MiraClock: Codable, Hashable, Sendable {
    public var minute: Int
    public init(_ minute: Int) { self.minute = minute }

    public init(text: String) throws {
        let bad = MiraUnreadable("“\(text)” isn't a time Mira knows. Times look like 19:30")
        var s = text.lowercased().filter { !$0.isWhitespace }
        var half: Int?
        if s.hasSuffix("am") { half = 0; s.removeLast(2) } else if s.hasSuffix("pm") { half = 12; s.removeLast(2) }
        let parts = s.split(separator: ":", omittingEmptySubsequences: false).map { Int($0.prefix { $0 != "." }) }
        guard (half == nil ? 2 : 1)...3 ~= parts.count, var h = parts[0], h >= 0,
              let m = parts.count > 1 ? parts[1] : 0, (0..<60).contains(m) else { throw bad }
        if let half {
            guard (1...12).contains(h) else { throw bad }
            h = h % 12 + half
        }
        // Past 24:00 is the small hours of the next day, which only Mira itself writes.
        guard h < 48 else { throw bad }
        minute = h * 60 + m
    }

    public init(from decoder: Decoder) throws { try self.init(text: MiraText.string(decoder, "a time such as 19:30")) }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(String(format: "%02d:%02d", minute / 60, minute % 60))
    }
}

/// When something happened, to the microsecond in UTC: "2026-12-21T10:30:00Z". A plain day, or a
/// day with a local time, reads too.
public struct MiraMoment: Codable, Hashable, Sendable {
    public var date: Date
    public init(_ date: Date) { self.date = date }

    /// 2001-01-01, the day `Date` counts from.
    private static let reference = 11_323
    private static let million = 1_000_000

    public var text: String {
        let raw = date.timeIntervalSinceReferenceDate
        let micros = Int((min(max(raw, -60_000_000_000), 200_000_000_000) * Double(Self.million)).rounded())
        func split(_ n: Int, _ by: Int) -> (Int, Int) { let r = ((n % by) + by) % by; return ((n - r) / by, r) }
        let (seconds, fraction) = split(micros, Self.million)
        let (days, s) = split(seconds, 86_400)
        var out = LocalDay(dayNumber: days + Self.reference).iso + String(format: "T%02d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
        if fraction > 0 {
            var f = String(format: "%06d", fraction)
            while f.hasSuffix("0") { f.removeLast() }
            out += "." + f
        }
        return out + "Z"
    }

    public init(text: String, calendar: Calendar = .current) throws {
        let bad = MiraUnreadable("“\(text)” isn't a date Mira knows. Dates look like 2027-03-01")
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let day = LocalDay(iso: String(s.prefix(10))) else { throw bad }
        var rest = s.dropFirst(10)
        if rest.first == "T" || rest.first == " " { rest = rest.dropFirst() }
        guard !rest.isEmpty else { date = day.date(calendar: calendar); return }
        let clock = rest.prefix { !"Z+-".contains($0) }
        let zone = rest.dropFirst(clock.count)
        let parts = clock.split(separator: ":")
        guard (2...3).contains(parts.count), let h = Int(parts[0]), let m = Int(parts[1].trimmingCharacters(in: .whitespaces)),
              (0..<24).contains(h), (0..<60).contains(m) else { throw bad }
        var seconds = 0, micros = 0
        if parts.count == 3 {
            let bits = parts[2].trimmingCharacters(in: .whitespaces).split(separator: ".")
            guard let whole = bits.first.flatMap({ Int($0) }), (0...60).contains(whole) else { throw bad }
            seconds = whole
            if bits.count > 1 {
                let digits = String(bits[1].prefix(6))
                guard let n = Int(digits) else { throw bad }
                micros = (0..<(6 - digits.count)).reduce(n) { v, _ in v * 10 }
            }
        }
        if zone.isEmpty {
            date = day.date(calendar: calendar, minute: h * 60 + m).addingTimeInterval(Double(seconds) + Double(micros) / 1e6)
            return
        }
        var offset = 0
        if zone != "Z" {
            let digits = zone.dropFirst().filter { $0 != ":" }
            guard digits.count == 4 || digits.count == 2, let n = Int(digits) else { throw bad }
            offset = (digits.count == 4 ? n / 100 * 60 + n % 100 : n * 60) * 60 * (zone.first == "-" ? -1 : 1)
        }
        let whole = (day.dayNumber - Self.reference) * 86_400 + h * 3600 + m * 60 + seconds - offset
        date = Date(timeIntervalSinceReferenceDate: Double(whole * Self.million + micros) / Double(Self.million))
    }

    public init(from decoder: Decoder) throws { try self.init(text: MiraText.string(decoder, "a date such as 2027-03-01")) }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(text)
    }
}

/// A birthday, "03-14", or with its year, "1994-03-14".
public struct MiraBirthday: Codable, Hashable, Sendable {
    public var day: MonthDay
    public init(_ day: MonthDay) { self.day = day }

    public init(from decoder: Decoder) throws {
        let s = try MiraText.string(decoder, "a birthday such as 03-14")
        let parts = s.trimmingCharacters(in: .whitespaces).split(separator: "-").map { Int($0) }
        let year = parts.count == 3 ? parts[0] : nil
        // Feb 29 is a birthday whatever the year says.
        guard parts.count == 2 || (parts.count == 3 && year != nil), let m = parts[parts.count - 2], let d = parts[parts.count - 1],
              LocalDay(year: 2000, month: m, day: d) != nil else {
            throw MiraUnreadable("“\(s)” isn't a birthday Mira knows. Birthdays look like 03-14 or 1994-03-14")
        }
        day = MonthDay(month: m, day: d, year: year)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        let md = String(format: "%02d-%02d", day.month, day.day)
        try c.encode(day.year.map { String(format: "%04d-", $0) + md } ?? md)
    }
}

/// How a task or event repeats: "weekdays", or {"every": 2, "unit": "week", "days": ["mon"]}.
public struct MiraRepeat: Codable, Hashable, Sendable {
    public var rule: RepeatRule
    public init(_ rule: RepeatRule) { self.rule = rule }

    private static let keys = ["every", "unit", "days", "until"]

    public init(from decoder: Decoder) throws {
        if let word = try? decoder.singleValueContainer().decode(String.self) {
            switch word.trimmingCharacters(in: .whitespaces).lowercased() {
            case "daily", "day", "every day": rule = .daily
            case "weekdays", "weekday": rule = .weekdays
            case "weekly", "week", "every week": rule = .weekly()
            case "monthly", "month", "every month": rule = .monthly
            case "yearly", "year", "every year": rule = RepeatRule(freq: .custom, every: 12, unit: .month)
            default: throw MiraUnreadable("“\(word)” isn't a repeat Mira knows. Try \"weekdays\" or {\"every\": 1, \"unit\": \"week\"}")
            }
            return
        }
        guard let c = try? decoder.container(keyedBy: MiraKey.self) else {
            throw MiraUnreadable("its repeat should look like {\"every\": 1, \"unit\": \"week\"}")
        }
        MiraReadLog.of(decoder)?.unknown(c.allKeys, besides: Self.keys, in: decoder)
        let every = try c.decodeIfPresent(Int.self, forKey: "every") ?? 1
        guard every >= 1 else { throw MiraUnreadable("it repeats every \(every), which should be 1 or more") }
        let days = try (c.decodeIfPresent([String].self, forKey: "days") ?? []).map(MiraText.weekday)
        let until = try c.decodeIfPresent(MiraDate.self, forKey: "until")?.day
        let unit = try c.decodeIfPresent(String.self, forKey: "unit") ?? (days.isEmpty ? "day" : "week")
        switch unit.trimmingCharacters(in: .whitespaces).lowercased() {
        case "day", "days": rule = every == 1 ? .daily : RepeatRule(freq: .custom, every: every, unit: .day)
        case "weekday", "weekdays": rule = .weekdays
        case "week", "weeks": rule = every == 1 ? .weekly(days) : RepeatRule(freq: .custom, every: every, unit: .week, days: days)
        case "month", "months": rule = every == 1 ? .monthly : RepeatRule(freq: .custom, every: every, unit: .month)
        case "year", "years": rule = RepeatRule(freq: .custom, every: every * 12, unit: .month)
        default: throw MiraUnreadable("it repeats by “\(unit)”, which should be day, week, month or year")
        }
        rule.until = until
    }

    public func encode(to encoder: Encoder) throws {
        if rule.freq == .weekdays && rule.until == nil {
            var c = encoder.singleValueContainer()
            try c.encode("weekdays")
            return
        }
        var c = encoder.container(keyedBy: MiraKey.self)
        var every = rule.freq == .custom ? rule.every : 1
        var unit: String
        switch rule.freq {
        case .none, .daily: unit = "day"
        case .weekdays: unit = "weekday"
        case .weekly: unit = "week"
        case .monthly: unit = "month"
        case .custom: unit = rule.unit.rawValue
        }
        if unit == "month", every % 12 == 0 { unit = "year"; every /= 12 }
        try c.encode(every, forKey: "every")
        try c.encode(unit, forKey: "unit")
        if unit == "week", !rule.days.isEmpty { try c.encode(rule.days.map(MiraText.short), forKey: "days") }
        try c.encodeIfPresent(rule.until, forKey: "until")
    }
}

/// How often a habit is meant to happen: "daily", {"days": ["mon"]}, {"timesPerWeek": 3} or
/// {"amountPerDay": 8, "unit": "glasses"}.
public struct MiraRhythm: Codable, Hashable, Sendable {
    public var rhythm: HabitRhythm
    public var unit: String?
    public init(_ rhythm: HabitRhythm, unit: String? = nil) { self.rhythm = rhythm; self.unit = unit }

    public init(from decoder: Decoder) throws {
        let help = "Try \"daily\", {\"days\": [\"mon\"]}, {\"timesPerWeek\": 3} or {\"amountPerDay\": 8}"
        if let word = try? decoder.singleValueContainer().decode(String.self) {
            switch word.trimmingCharacters(in: .whitespaces).lowercased() {
            case "daily", "every day": rhythm = .daily
            case "weekdays": rhythm = .onDays(Weekday.allCases.filter(\.isWeekday))
            case "weekly", "once a week": rhythm = .timesPerWeek(1)
            default: throw MiraUnreadable("“\(word)” isn't a rhythm Mira knows. \(help)")
            }
            return
        }
        guard let c = try? decoder.container(keyedBy: MiraKey.self) else { throw MiraUnreadable("Mira can't read its rhythm. \(help)") }
        MiraReadLog.of(decoder)?.unknown(c.allKeys, besides: ["days", "timesPerWeek", "amountPerDay", "unit"], in: decoder)
        unit = try c.decodeIfPresent(String.self, forKey: "unit")
        if let days = try c.decodeIfPresent([String].self, forKey: "days") {
            rhythm = .onDays(try days.map(MiraText.weekday))
        } else if let n = try c.decodeIfPresent(Int.self, forKey: "timesPerWeek") {
            rhythm = .timesPerWeek(n)
        } else if let a = try c.decodeIfPresent(Double.self, forKey: "amountPerDay") {
            rhythm = .amountPerDay(a)
        } else if unit != nil {
            rhythm = .daily
        } else {
            throw MiraUnreadable("Mira can't read its rhythm. \(help)")
        }
    }

    public func encode(to encoder: Encoder) throws {
        if case .daily = rhythm, unit == nil {
            var c = encoder.singleValueContainer()
            try c.encode("daily")
            return
        }
        var c = encoder.container(keyedBy: MiraKey.self)
        switch rhythm {
        case .daily: break
        case .onDays(let days): try c.encode(days.map(MiraText.short), forKey: "days")
        case .timesPerWeek(let n): try c.encode(n, forKey: "timesPerWeek")
        case .amountPerDay(let a): try c.encode(a, forKey: "amountPerDay")
        }
        try c.encodeIfPresent(unit, forKey: "unit")
    }
}

/// Something chosen from a few words, such as a project's status.
public protocol MiraChoice: Hashable, Sendable {
    /// Each word and what it means. The first word for a meaning is the one Mira writes.
    static var words: [(String, Self)] { get }
}

extension MiraChoice where Self: CaseIterable & RawRepresentable, RawValue == String {
    public static var words: [(String, Self)] { allCases.map { ($0.rawValue, $0) } }
}

public struct MiraWord<Choice: MiraChoice>: Codable, Hashable, Sendable {
    public var value: Choice
    public init(_ value: Choice) { self.value = value }

    static func key(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }

    public init(from decoder: Decoder) throws {
        let s = try MiraText.string(decoder, "a word")
        guard let found = Choice.words.first(where: { Self.key($0.0) == Self.key(s) }) else {
            var seen = Set<Choice>()
            let known = Choice.words.filter { seen.insert($0.1).inserted }.map(\.0).joined(separator: ", ")
            throw MiraUnreadable("“\(s)” isn't one Mira knows. It can be \(known)")
        }
        value = found.1
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(Choice.words.first { $0.1 == value }?.0)
    }
}

extension ProjectStatus: MiraChoice {
    public static var words: [(String, ProjectStatus)] {
        [("active", .active), ("paused", .paused), ("someday", .someday), ("done", .done),
         ("on hold", .paused), ("in progress", .active), ("finished", .done), ("completed", .done), ("later", .someday)]
    }
}
extension DeadlineKind: MiraChoice {}
extension EntryKind: MiraChoice {}
extension HabitSource: MiraChoice {}
extension TrackerKind: MiraChoice {}
extension TrackerStyle: MiraChoice {}
extension TrackerMode: MiraChoice {}
extension CollectionStyle: MiraChoice {}
extension CollectionSource: MiraChoice {}
extension ItemType: MiraChoice {
    /// "books" and "book" both read. Places are things with a photo.
    public static var words: [(String, ItemType)] {
        allCases.map { ($0.plural, $0) } + allCases.map { ($0.rawValue, $0) }
            + [("things", .other), ("thing", .other), ("places", .other), ("place", .other), ("movies", .film), ("movie", .film), ("tv", .show)]
    }
}

/// Where a tracker shows. Mira shows every tracker on Today for now, so "library" lands there too.
public enum MiraShow: String, MiraChoice, CaseIterable { case today, week, month, library }

enum MiraText {
    static func string(_ decoder: Decoder, _ what: String) throws -> String {
        guard let s = try? decoder.singleValueContainer().decode(String.self) else {
            throw MiraUnreadable("“\(decoder.codingPath.last?.stringValue ?? "it")” should be \(what), in quotes")
        }
        return s
    }

    static func short(_ d: Weekday) -> String { d.short.lowercased() }

    static func weekday(_ s: String) throws -> Weekday {
        let key = s.trimmingCharacters(in: .whitespaces).lowercased()
        guard key.count >= 3, let d = Weekday.allCases.first(where: { $0.fullName.lowercased().hasPrefix(key) || key == short($0) || key == short($0) + "s" })
        else { throw MiraUnreadable("“\(s)” isn't a day of the week. Days are mon, tue, wed, thu, fri, sat and sun") }
        return d
    }
}
