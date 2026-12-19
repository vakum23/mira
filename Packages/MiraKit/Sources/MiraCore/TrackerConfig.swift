import Foundation

/// The kinds of tracker: a daily check, a number, a thing from a collection, a few words
/// (a mantra or an intention) or a place.
public enum TrackerMode: String, Codable, Sendable, CaseIterable {
    case check, number, thing, words, place
}

/// How a daily check is answered.
public enum CheckStyle: String, Codable, Sendable, CaseIterable {
    /// The 15 mood faces.
    case faces
    /// A 1 to 5 scale.
    case scale
    case yesNo
    /// A count with a goal for the day (glasses of water).
    case count
    /// A value read from Apple Health.
    case health
}

/// What a number tracker shows.
public enum NumberKind: String, Codable, Sendable, CaseIterable {
    /// Progress toward a goal ("saving for Japan").
    case goal
    /// A running total, all time or this period.
    case total
    /// Days since a day.
    case since
    /// Days until a day.
    case until
}

/// Where a number comes from.
public enum ValueFrom: String, Codable, Sendable, CaseIterable {
    case typed, health, calendar
}

/// The window a calendar count looks at.
public enum CountPeriod: String, Codable, Sendable, CaseIterable {
    case week, month, year

    /// The days of the period `day` is in. Weeks start on `weekStart`.
    public func range(around day: LocalDay, weekStart: Weekday = .monday) -> ClosedRange<LocalDay> {
        switch self {
        case .week:
            let back = (day.weekday.rawValue - weekStart.rawValue + 7) % 7
            let start = day.adding(days: -back)
            return start...start.adding(days: 6)
        case .month:
            let start = day.adding(days: 1 - day.day)
            let end = start.addingClamped(months: 1).adding(days: -1)
            return start...end
        case .year:
            let start = day.adding(days: 1 - day.day).addingClamped(months: 1 - day.month)
            return start...start.addingClamped(months: 12).adding(days: -1)
        }
    }

    /// "this week", "this month", "this year".
    public var label: String { "this \(rawValue)" }
}

/// Everything a tracker is set to, stored as one blob so new settings need no migration:
/// every field is optional and has a default here.
public struct TrackerConfig: Codable, Sendable, Equatable {
    public var mode: TrackerMode?
    public var check: CheckStyle?
    /// Words for 1 and 5 on a scale ("rough", "great").
    public var scaleLow: String?
    public var scaleHigh: String?
    public var number: NumberKind?
    public var from: ValueFrom?
    /// A Health metric's raw value (see `HealthMetric`).
    public var healthMetric: String?
    /// For calendar counts: events whose title contains this.
    public var phrase: String?
    public var period: CountPeriod?
    /// For a goal: where it started.
    public var start: Double?
    /// For days since and until, and a total "since".
    public var dayISO: String?
    /// For a thing: what it is, so the unit follows.
    public var itemType: ItemType?
    /// For a thing: "Mark as finished?" was asked (yes or no), so Mira never asks twice.
    public var askedToFinish: Bool?
    /// For a film: also note minutes.
    public var minutes: Bool?
    /// How the tile looks; nil is the kind's own widget.
    public var tile: TileStyle?
    /// For a thing: the tracker's own copy of it (title, cover, length, where she got to).
    public var copy: ThingCopy?
    /// For a thing: the page or episode she was on when tracking began.
    public var startAt: Double?
    /// For a thing: a goal of so many a day, or a day to finish by.
    public var dailyGoal: Double?
    public var finishByISO: String?
    /// When the thing it follows now came onto the tracker. Logs from before belong to the
    /// thing it followed then (Dec 19: a film swapped in showed as already watched).
    public var itemSince: Date?
    /// For a few words: the words. For a place: its name.
    public var words: String?
    public var place: String?

    public init(mode: TrackerMode? = nil, check: CheckStyle? = nil, number: NumberKind? = nil, from: ValueFrom? = nil) {
        self.mode = mode; self.check = check; self.number = number; self.from = from
    }

    public var resolvedMode: TrackerMode { mode ?? .check }
    public var resolvedFrom: ValueFrom { from ?? .typed }
    public var resolvedPeriod: CountPeriod { period ?? .month }
    public var resolvedTile: TileStyle { tile ?? .widget }
    public var finishBy: LocalDay? {
        get { finishByISO.flatMap(LocalDay.init(iso:)) }
        set { finishByISO = newValue?.iso }
    }
    public var day: LocalDay? {
        get { dayISO.flatMap(LocalDay.init(iso:)) }
        set { dayISO = newValue?.iso }
    }
}

/// How a thing tracker counts, by what the thing is.
public struct ThingUnit: Equatable, Sendable {
    /// The unit word: "pages", "episodes", "chapters"; nil for a yes ("played today").
    public var unit: String?
    /// What logging says: "pages read today", "played today".
    public var prompt: String
    /// True when one tap is the whole log (a film watched, a game played).
    public var isYes: Bool

    public static func of(_ type: ItemType) -> ThingUnit {
        switch type {
        case .book: ThingUnit(unit: "pages", prompt: "pages read today", isYes: false)
        case .show, .anime: ThingUnit(unit: "episodes", prompt: "episodes watched today", isYes: false)
        case .film: ThingUnit(unit: nil, prompt: "watched", isYes: true)
        case .game: ThingUnit(unit: nil, prompt: "played today", isYes: true)
        case .podcast, .audiobook: ThingUnit(unit: "episodes", prompt: "episodes today", isYes: false)
        case .manga: ThingUnit(unit: "chapters", prompt: "chapters read today", isYes: false)
        case .music, .art, .recipe, .other: ThingUnit(unit: nil, prompt: "done today", isYes: true)
        }
    }
}

/// The small rules that keep a tracker and the library agreeing, without nagging.
public enum ThingRules {
    /// Ask "Mark as finished?" only once, only at the end, and only if it isn't already done.
    /// A film or anything logged with one tap ends on its first log.
    public static func shouldAskToFinish(type: ItemType, total: Double?, logged: Double,
                                         isDone: Bool, alreadyAsked: Bool) -> Bool {
        guard !isDone, !alreadyAsked else { return false }
        if type == .film { return logged > 0 }
        guard let total, total > 0 else { return false }
        return logged >= total
    }

    /// An item's tags once tracking starts: her start tag added, or nil to leave them (no start
    /// tag chosen, already there, or already finished).
    public static func tagsOnStart(_ tags: [String], start: String?, finish: String?) -> [String]? {
        guard let start, !start.isEmpty, !tags.contains(start) else { return nil }
        if let finish, tags.contains(finish) { return nil }
        return tags + [start]
    }

    /// An item's tags once she says it's finished: her finish tag added and the start tag
    /// taken off. Nil when there's no finish tag or nothing would change.
    public static func tagsOnFinish(_ tags: [String], start: String?, finish: String?) -> [String]? {
        guard let finish, !finish.isEmpty else { return nil }
        var out = tags.filter { $0 != start }
        if !out.contains(finish) { out.append(finish) }
        return out == tags ? nil : out
    }
}

/// Counts calendar events whose title contains a phrase, in a period.
public enum CalendarCount {
    public struct Event: Sendable {
        public var title: String
        public var day: LocalDay
        public init(title: String, day: LocalDay) { self.title = title; self.day = day }
    }

    public static func count(_ events: [Event], phrase: String, period: CountPeriod, today: LocalDay, weekStart: Weekday = .monday) -> Int {
        let p = normalized(phrase)
        guard !p.isEmpty else { return 0 }
        let range = period.range(around: today, weekStart: weekStart)
        return events.filter { range.contains($0.day) && normalized($0.title).contains(p) }.count
    }

    /// Case, accents and extra spaces don't matter: "Date Night 🌙" holds "date night".
    static func normalized(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
}
