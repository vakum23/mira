import Foundation

/// What a search result is.
public enum SearchKind: String, Sendable, CaseIterable, Codable {
    case item, note, person, collection, project
    /// A habit: found under Items, as "habit · every day".
    case habit
    /// A line written on a notebook page.
    case handwriting
    /// A birthday, a deadline, or a day.
    case date
    /// A list in Library › Collections, or one of its lines (build 13).
    case list
    /// A routine, or one of its steps (build 13).
    case routine
    /// A tracker (build 13).
    case tracker
}

/// One searchable thing, as plain values.
public struct SearchDoc: Sendable, Equatable, Identifiable {
    public var id: String
    public var kind: SearchKind
    public var title: String
    public var body: String
    public var day: LocalDay?
    /// What the result row says under the title ("task · social club", "in Books"), worked out
    /// once when the index is built, so rows never look their target up again.
    public var sub: String
    /// For a task or event: an event (drawn ●) rather than a task (▢).
    public var isEvent: Bool
    /// For a task: ticked off (for a repeating one, on the day the result names). Done tasks
    /// come after open ones in Search (build 14 review, Y).
    public var isDone: Bool

    public init(id: String, kind: SearchKind, title: String, body: String = "", day: LocalDay? = nil,
                sub: String = "", isEvent: Bool = false, isDone: Bool = false) {
        self.id = id
        self.kind = kind
        self.title = title
        self.body = body
        self.day = day
        self.sub = sub
        self.isEvent = isEvent
        self.isDone = isDone
    }
}

public struct SearchHit: Sendable, Equatable, Identifiable {
    public var doc: SearchDoc
    public var score: Double
    public var id: String { doc.id }
}

/// Plain-words search: every word must appear in the title or body, title matches and word
/// starts count more. A date phrase ("tomorrow", "this week", "friday", "dec 24") narrows to days.
public enum Search {
    public static func run(_ query: String, in docs: [SearchDoc], kinds: Set<SearchKind> = Set(SearchKind.allCases),
                           today: LocalDay, weekStart: Weekday = .monday) -> [SearchHit] {
        var text = query.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        var range: ClosedRange<LocalDay>?

        if let r = phraseRange(&text, today: today, weekStart: weekStart) { range = r }
        let words = text.split(whereSeparator: { $0.isWhitespace || $0.isPunctuation }).map(String.init)
        guard !words.isEmpty || range != nil else { return [] }

        var hits: [SearchHit] = []
        for doc in docs where kinds.contains(doc.kind) {
            if let range {
                guard let d = doc.day, range.contains(d) else { continue }
            }
            let title = doc.title.lowercased()
            let body = doc.body.lowercased()
            var score = 0.0
            var all = true
            // Words match at the start of a word: "art" finds "art class", not "start" or
            // "party" (QA, Dec 19).
            for w in words {
                if title.hasPrefix(w) { score += 4 }
                else if startsWord(w, in: title) { score += 3 }
                else if startsWord(w, in: body) { score += 1 }
                else { all = false; break }
            }
            guard all else { continue }
            if words.isEmpty { score = 1 }
            if title == text { score += 5 }
            hits.append(SearchHit(doc: doc, score: score))
        }
        return hits.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            switch ($0.doc.day, $1.doc.day) {
            case let (a?, b?): return a < b
            default: return $0.doc.title.localizedStandardCompare($1.doc.title) == .orderedAscending
            }
        }
    }

    /// Open things first, then done tasks, each group keeping the order it came in (build 14
    /// review, Y: Search listed done tasks above open ones).
    public static func openFirst(_ hits: [SearchHit]) -> [SearchHit] {
        hits.filter { !$0.doc.isDone } + hits.filter(\.doc.isDone)
    }

    /// The one day a query names when it is only a date ("friday", "dec 24"); nil for "this week",
    /// or when there are other words with it.
    public static func onlyDay(in query: String, today: LocalDay, weekStart: Weekday = .monday) -> LocalDay? {
        var text = query.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard let r = phraseRange(&text, today: today, weekStart: weekStart), r.lowerBound == r.upperBound,
              text.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return r.lowerBound
    }

    /// True when `word` starts a word in `text`.
    static func startsWord(_ word: String, in text: String) -> Bool {
        var from = text.startIndex
        while let r = text.range(of: word, range: from..<text.endIndex) {
            if r.lowerBound == text.startIndex { return true }
            let before = text[text.index(before: r.lowerBound)]
            if !(before.isLetter || before.isNumber) { return true }
            from = text.index(after: r.lowerBound)
        }
        return false
    }

    static let fullDays: Set<String> = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday",
                                        "today", "tonight", "tomorrow", "yesterday"]
    static let monthWords: Set<String> = ["jan", "january", "feb", "february", "mar", "march", "apr", "april", "may", "jun", "june",
                                          "jul", "july", "aug", "august", "sep", "sept", "september", "oct", "october",
                                          "nov", "november", "dec", "december"]

    /// A whole day name, or a month with a day number ("dec 24", "24 dec").
    static func isDatePhrase(_ tail: String) -> Bool {
        let w = tail.split(separator: " ").map { String($0).trimmingCharacters(in: .punctuationCharacters) }
        if w.contains(where: fullDays.contains) { return true }
        return w.contains(where: monthWords.contains) && w.contains(where: { Int($0.filter(\.isNumber)) != nil && $0.first?.isNumber == true })
    }

    /// Pulls a date phrase out of the query and returns the days it means.
    static func phraseRange(_ text: inout String, today: LocalDay, weekStart: Weekday) -> ClosedRange<LocalDay>? {
        let phrases: [(String, () -> ClosedRange<LocalDay>)] = [
            ("this week", { let s = today.startOfWeek(weekStart); return s...s.adding(days: 6) }),
            ("next week", { let s = today.startOfWeek(weekStart).adding(days: 7); return s...s.adding(days: 6) }),
            ("this month", { let s = today.firstOfMonth; return s...s.adding(days: LocalDay.daysIn(month: s.month, year: s.year) - 1) }),
        ]
        for (phrase, range) in phrases where text.contains(phrase) {
            text = text.replacingOccurrences(of: phrase, with: " ")
            return range()
        }
        // Single days: try the last one or two words as a day, but only a plain date phrase
        // ("friday", "tomorrow", "dec 24"). A bare "7", "jan" or "sa" is searched as words, or
        // "ch 7", a person called June and half-typed names all lost their results (QA, Dec 19).
        let words = text.split(separator: " ").map(String.init)
        for n in [2, 1] where words.count >= n {
            let tail = words.suffix(n).joined(separator: " ")
            if isDatePhrase(tail), let day = WhenParser.day(tail, today: today) {
                text = words.dropLast(n).joined(separator: " ")
                return day...day
            }
        }
        return nil
    }
}

/// What Search opened last, shown before anything is typed (build 14, 5.52). Kept on the device as
/// plain lines, newest first, five at most, each thing once.
public enum SearchOpened {
    public static let key = "mira.searchOpened"
    public static let most = 5

    public static func line(_ d: SearchDoc) -> String { "\(d.kind.rawValue)\t\(d.id)\t\(d.title)" }

    public static func doc(_ line: String) -> SearchDoc? {
        let parts = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 3, let kind = SearchKind(rawValue: parts[0]) else { return nil }
        return SearchDoc(id: parts[1], kind: kind, title: parts[2])
    }

    public static func adding(_ d: SearchDoc, to lines: [String]) -> [String] {
        Array(([line(d)] + lines.filter { doc($0)?.id != d.id }).prefix(most))
    }
}
