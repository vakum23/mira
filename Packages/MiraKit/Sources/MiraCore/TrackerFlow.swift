import Foundation

/// How a tracker's tile looks (walkthrough step 5): the kind's own living widget (water glass,
/// steps path, sleep ring, breathing orb, cover and progress, countdown, mood faces), a
/// progress ring, or just the number.
public enum TileStyle: String, Codable, Sendable, CaseIterable {
    case widget, ring, number

    /// The chip's words. The widget's name depends on the kind.
    public func label(for mode: TrackerMode) -> String {
        switch self {
        case .widget: mode == .thing ? "Cover and progress" : "Number and Add button"
        case .ring: "Progress ring"
        case .number: "Just the number"
        }
    }
}

/// The tracker's own copy of the thing it follows: title, cover, length and where she got to.
/// Kept so the tile never breaks when the item leaves the library (walkthrough step 9).
public struct ThingCopy: Codable, Sendable, Equatable {
    public var title: String
    public var creator: String?
    public var coverRef: String?
    public var type: ItemType
    public var total: Double?
    /// The page or episode she last said she reached.
    public var reached: Double?

    public init(title: String, creator: String? = nil, coverRef: String? = nil, type: ItemType,
                total: Double? = nil, reached: Double? = nil) {
        self.title = title; self.creator = creator; self.coverRef = coverRef
        self.type = type; self.total = total; self.reached = reached
    }
}

/// The five kinds the new-tracker sheet offers (walkthrough step 2).
public enum TrackerChoice: String, CaseIterable, Sendable {
    case thing, check, number, words, place

    public var title: String {
        switch self {
        case .thing: "A thing"
        case .check: "A daily check"
        case .number: "A number"
        case .words: "A few words"
        case .place: "A place"
        }
    }

    public var about: String {
        switch self {
        case .thing: "A book, show, game or recipe, with its picture"
        case .check: "One tap a day: mood, energy, moved my body"
        case .number: "Water, steps, savings, days until"
        case .words: "A mantra, an intention, a question"
        case .place: "Where you are, or where you're headed"
        }
    }

    public var mode: TrackerMode {
        switch self {
        case .thing: .thing
        case .check: .check
        case .number: .number
        case .words: .words
        case .place: .place
        }
    }
}

/// What the name suggests, so the sheet can pick for her (she can still pick another).
public struct TrackerSuggestion: Equatable, Sendable {
    public var choice: TrackerChoice
    /// For a thing: what kind of thing, and so where to look it up.
    public var itemType: ItemType?
    /// For a daily check: how it's answered.
    public var check: CheckStyle?
    /// For a number: a kind Mira knows (water, steps…), which brings its own widget.
    public var kind: TrackerKind?
}

public enum TrackerSuggest {
    /// "Reading" picks a thing (a book), "Energy" a daily check, "Water" a number, "Mantra" a few
    /// words, "Trip" a place. Nil when the name says nothing.
    public static func from(name: String) -> TrackerSuggestion? {
        let n = " " + name.lowercased().map { $0.isLetter || $0.isNumber ? $0 : " " }.reduce(into: "") { $0.append($1) } + " "
        func has(_ words: [String]) -> Bool { words.contains { n.contains(" \($0) ") || n.contains(" \($0)s ") } }
        // What she's doing wins over when: "Bedtime reading" is a book, not sleep.
        if has(["reading", "read"]) { return .init(choice: .thing, itemType: .book) }
        if has(["watching", "watch"]) { return .init(choice: .thing, itemType: .show) }
        if has(["playing", "play"]) { return .init(choice: .thing, itemType: .game) }
        if has(["listening", "listen"]) { return .init(choice: .thing, itemType: .podcast) }
        if has(["cooking", "baking"]) { return .init(choice: .thing, itemType: .recipe) }
        if has(["water", "glass", "hydrate", "hydration"]) { return .init(choice: .number, kind: .water) }
        if has(["step", "walk", "walking"]) { return .init(choice: .number, kind: .steps) }
        if has(["sleep", "slept", "bedtime"]) { return .init(choice: .number, kind: .sleep) }
        if has(["mindful", "meditate", "meditation", "breathe", "breathing"]) { return .init(choice: .number, kind: .mindful) }
        if has(["until", "countdown", "days to"]) { return .init(choice: .number, kind: .countdown) }
        if has(["mood", "feeling", "feel"]) { return .init(choice: .check, check: .faces, kind: .mood) }
        if has(["energy", "stress", "anxiety", "focus", "pain", "motivation"]) { return .init(choice: .check, check: .scale) }
        if has(["moved", "workout", "exercise", "gym", "yoga", "run", "stretch", "floss", "vitamin"]) { return .init(choice: .check, check: .yesNo) }
        if has(["saving", "savings", "save", "budget", "spent", "km", "miles"]) { return .init(choice: .number) }
        if has(["mantra", "intention", "affirmation", "word", "question", "quote", "motto"]) { return .init(choice: .words) }
        if has(["trip", "travel", "where", "headed", "place", "city", "home"]) { return .init(choice: .place) }
        // A catalogue's own word ("anime", "podcast").
        if let m = SourceMatcher.match(name), m.type != .other, m.type != .music { return .init(choice: .thing, itemType: m.type) }
        return nil
    }

    /// The sources offered on "Look it up from", in order (walkthrough step 3). A nil type is
    /// "Nothing": just the name, no picture and nothing to look up.
    public static let lookups: [(type: ItemType?, title: String, about: String)] = [
        (.book, "Books", "Covers and authors · or scan the barcode"),
        (.show, "Shows and films", "Posters, seasons and episodes"),
        (.anime, "Anime", "Series and episodes, with covers"),
        (.manga, "Manga", "Volumes and chapters, with covers"),
        (.podcast, "Podcasts", "Shows and episodes"),
        (.audiobook, "Audiobooks", "What you listen to"),
        (.music, "Apple Music", "Albums and songs"),
        (.game, "Video games", "What you're playing, with its art"),
        (.recipe, "Recipes", "Paste a recipe link"),
        (.art, "Art", "Paintings from museum collections"),
        (.other, "Any link or my own photo", "A link's picture, or one of yours"),
        (nil, "Nothing", "Just the name, no picture"),
    ]

    /// The lookup row a type belongs to: a film is under shows.
    public static func lookupRow(for type: ItemType) -> ItemType {
        switch type {
        case .film: .show
        default: type
        }
    }
}

/// Where she stopped, rather than how much she did (walkthrough step 7).
public enum WhereStopped {
    /// What to log for reaching `page` from `current`: the pages read in between (never below
    /// zero: going back a page is a correction, which a negative log fixes).
    public static func amount(reaching page: Double, from current: Double) -> Double {
        page - current
    }

    /// "Page 60 of 256", or "Page 60" with no length.
    public static func pageLine(_ page: Double, total: Double?, unit: String = "page") -> String {
        let word = unit.prefix(1).uppercased() + unit.dropFirst()
        return total.map { "\(word) \(Int(page)) of \(Int($0))" } ?? "\(word) \(Int(page))"
    }

    /// "Today 40 → 60 · 20 pages".
    public static func todayLine(from start: Double, to page: Double, unit: String = "pages") -> String {
        let n = Int(page - start)
        let u = abs(n) == 1 ? String(unit.dropLast()) : unit
        return "Today \(Int(start)) → \(Int(page)) · \(n) \(u)"
    }

    /// "about 5h left" for a book, from about 1.4 minutes a page; nil when it's done or unknown.
    public static func timeLeft(page: Double, total: Double?, minutesPerPage: Double = 1.4) -> String? {
        guard let total, total > page else { return nil }
        let minutes = (total - page) * minutesPerPage
        if minutes < 55 { return "about \(max(5, Int((minutes / 5).rounded()) * 5))m left" }
        return "about \(Int((minutes / 60).rounded()))h left"
    }
}

/// A show's tile (the prototype's): what's up next, and a dot for each episode.
public enum ShowTile {
    /// "Up next · ep. 5", or "Season finished" once she's seen them all.
    public static func line(watched: Double, total: Double?) -> String {
        isOver(watched: watched, total: total) ? "Season finished" : "Up next · ep. \(Int(max(0, watched)) + 1)"
    }

    public static func isOver(watched: Double, total: Double?) -> Bool {
        guard let total, total > 0 else { return false }
        return watched >= total
    }

    /// How many dots to draw; nil when the length isn't known, or there are too many to read.
    public static func dots(total: Double?) -> Int? {
        guard let total, total >= 1, total <= 26 else { return nil }
        return Int(total)
    }
}
