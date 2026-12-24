import Foundation
import MiraCore

/// What a written line became, before anything is filed.
public struct ParsedLine: Equatable, Sendable {
    public enum Kind: String, Sendable, Equatable, CaseIterable {
        case task, event, note
        /// A habit was done: "spanish ✓".
        case habit
        /// How the day felt: "feeling calm today".
        case mood
    }

    /// The original text, as written.
    public var source: String
    public var kind: Kind
    /// The cleaned title, with the date and time words taken out.
    public var title: String
    /// Anything after an arrow, kept as the item's notes: "walk at 5:30 → 15k".
    public var detail: String?
    public var day: LocalDay?
    public var startMinute: Int?
    public var durationMinutes: Int?
    public var repeatRule: RepeatRule?
    /// No day was written and none is implied: it belongs in Anytime.
    public var isAnytime: Bool
    public var isDone: Bool
    /// Names of people already in the model that the line mentions.
    public var people: [String]
    /// The title of a project already in the model that the line names.
    public var project: String?
    /// For notes: a topic such as "Ideas".
    public var topic: String?
    /// For moods: the feeling word.
    public var mood: String?
    /// For habits: the habit's title as it's known in the model.
    public var habit: String?
    /// 0 to 1. Lines under the confidence gate go to Inbox with this guess as a suggestion.
    public var confidence: Double
    /// True when the rules couldn't settle the kind, so the on-device model should look.
    public var needsModel: Bool

    public init(source: String, kind: Kind = .task, title: String = "", detail: String? = nil, day: LocalDay? = nil,
                startMinute: Int? = nil, durationMinutes: Int? = nil, repeatRule: RepeatRule? = nil,
                isAnytime: Bool = false, isDone: Bool = false, people: [String] = [], project: String? = nil,
                topic: String? = nil, mood: String? = nil, habit: String? = nil, confidence: Double = 1,
                needsModel: Bool = false) {
        self.source = source
        self.kind = kind
        self.title = title
        self.detail = detail
        self.day = day
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.repeatRule = repeatRule
        self.isAnytime = isAnytime
        self.isDone = isDone
        self.people = people
        self.project = project
        self.topic = topic
        self.mood = mood
        self.habit = habit
        self.confidence = confidence
        self.needsModel = needsModel
    }

    /// The short guess shown on an Inbox chip: "event · Sat 2 PM", "task · January".
    public func suggestionLabel(today: LocalDay) -> String {
        var parts = [kind.rawValue]
        var when: [String] = []
        if let day { when.append(Labels.day(day, today: today)) }
        if let startMinute { when.append(Labels.time(minute: startMinute)) }
        if !when.isEmpty { parts.append(when.joined(separator: " ")) }
        if let project { parts.append(project) }
        return parts.joined(separator: " · ")
    }
}

/// What the parser knows about the user's world, so it can match names.
public struct ParseContext: Sendable {
    /// The day the line was written: the notebook page's date.
    public var pageDay: LocalDay
    public var people: [String]
    public var projects: [String]
    public var habits: [String]

    public init(pageDay: LocalDay, people: [String] = [], projects: [String] = [], habits: [String] = []) {
        self.pageDay = pageDay
        self.people = people
        self.projects = projects
        self.habits = habits
    }
}

/// The rules-first parser. Deterministic, fast and free: it pulls out dates, times,
/// durations, repeats, people and project names. Most lines finish here. What it can't
/// settle is flagged `needsModel` for the on-device model.
public enum RuleParser {
    /// Feelings the mood tracker knows, from the prototype's moods.
    public static let moods = ["happy", "calm", "content", "hopeful", "grateful", "excited", "proud", "focused",
                               "tired", "sad", "anxious", "stressed", "angry", "low", "meh", "okay", "ok",
                               "overwhelmed", "restless", "lonely", "rested", "energized", "sick"]

    static let eventWords = ["meeting", "study", "class", "dinner", "lunch with", "brunch", "party", "church",
                             "appointment", "appt", "dentist", "doctor", "vet", "flight", "concert", "game",
                             "standup", "review", "interview", "call with", "drinks", "date night", "wedding",
                             "service", "practice", "rehearsal", "show", "tour", "viewing", "visit", "muay thai", "fight"]

    static let noteMarkers: [(String, String?)] = [("idea:", "Ideas"), ("ideas:", "Ideas"), ("note:", nil),
                                                   ("remember:", "Things to remember"), ("thought:", "Reflections"),
                                                   ("list:", "Lists"), ("plan:", "Plans")]

    static let daypartTimes: [(String, Int)] = [("after dinner", 20 * 60), ("before bed", 22 * 60),
                                                ("this morning", 9 * 60), ("in the morning", 9 * 60),
                                                ("this afternoon", 14 * 60), ("in the afternoon", 14 * 60),
                                                ("this evening", 19 * 60), ("lunchtime", 12 * 60),
                                                ("at lunch", 12 * 60)]

    public static func parse(_ line: String, context: ParseContext) -> ParsedLine {
        let today = context.pageDay
        var out = ParsedLine(source: line)
        var text = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            out.kind = .note
            out.confidence = 0
            return out
        }

        // Detail after an arrow.
        for arrow in ["→", "->", "=>"] {
            if let r = text.range(of: arrow) {
                let detail = text[r.upperBound...].trimmingCharacters(in: .whitespaces)
                out.detail = detail.isEmpty ? nil : detail
                text = String(text[..<r.lowerBound])
                break
            }
        }

        // Checkbox and done marks.
        var explicitTask = false
        for box in ["- [ ]", "[ ]", "☐", "□", "- [x]", "[x]", "☑", "☒"] where text.hasPrefix(box) {
            explicitTask = true
            out.isDone = box.contains("x") || box == "☑" || box == "☒"
            text = String(text.dropFirst(box.count))
            break
        }
        for mark in ["✓", "✔", "✅", " done!!", " done!", " done"] {
            if text.lowercased().hasSuffix(mark) {
                out.isDone = true
                text = String(text.dropLast(mark.count))
            }
        }

        let questions = text.hasSuffix("??") || text.hasSuffix("?")
        let emphatic = text.hasSuffix("!!")
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: "?! .,;-").union(.whitespaces))
        var lower = text.lowercased()

        // Notes with a marker.
        for (marker, topic) in noteMarkers where lower.hasPrefix(marker) {
            out.kind = .note
            out.topic = topic
            out.title = cleaned(String(text.dropFirst(marker.count)))
            out.project = matchProject(lower, context.projects)
            out.people = matchPeople(lower, context.people)
            out.confidence = 0.95
            return out
        }

        // Moods: "feeling calm today", "tired. bed early".
        if let mood = moodWord(lower) {
            let startsWithFeeling = lower.hasPrefix("feeling ") || lower.hasPrefix("feel ") || lower.hasPrefix("felt ")
            let firstWord = lower.split(whereSeparator: { !$0.isLetter }).first.map(String.init)
            if startsWithFeeling || firstWord == mood {
                out.kind = .mood
                out.mood = mood == "ok" ? "okay" : mood
                out.title = mood
                out.day = today
                out.confidence = startsWithFeeling ? 0.95 : 0.8
                return out
            }
        }

        // Habits done: "spanish ✓".
        if out.isDone, let habit = context.habits.first(where: { lower.contains($0.lowercased()) || $0.lowercased().contains(lower) }) {
            out.kind = .habit
            out.habit = habit
            out.title = habit
            out.day = today
            out.confidence = 0.9
            return out
        }

        // Repeats.
        if let (rule, range) = repeatRule(in: lower, start: today) {
            out.repeatRule = rule
            text.removeSubrange(convert(range, in: lower, to: text))
            lower = text.lowercased()
        }

        // Durations: "for 30 min", "for 2 hours".
        if let (minutes, range) = duration(in: lower) {
            out.durationMinutes = minutes
            text.removeSubrange(convert(range, in: lower, to: text))
            lower = text.lowercased()
        }

        // "sat 2pm": a short weekday right before a time is a day. Read it before the time goes.
        let weekdayBeforeTime = lower.range(of: #"\b(sat|sun|wed)\s+(at\s+)?\d"#, options: .regularExpression) != nil

        // Time ranges: "3pm to 4pm", "3-4pm", "from 12 to 1:30pm". Both ends leave the title.
        if let (minute, length, range) = timeRange(in: lower) {
            out.startMinute = minute
            if out.durationMinutes == nil { out.durationMinutes = length }
            text.removeSubrange(convert(range, in: lower, to: text))
            lower = text.lowercased()
        }

        // Times.
        if out.startMinute == nil, let (minute, range) = time(in: lower) {
            out.startMinute = minute
            text.removeSubrange(convert(range, in: lower, to: text))
            lower = text.lowercased()
        }

        // Days.
        // What follows "re:" is the subject, not the when: "call mom sunday re: jan 9" is Sunday.
        let reAt = lower.range(of: " re:")?.lowerBound ?? lower.range(of: " re ")?.lowerBound
        let dayHit = reAt.flatMap { cut -> (LocalDay, Range<String.Index>)? in
            let head = String(lower[..<cut])
            guard let (d, r) = day(in: head, today: today, weekdayBeforeTime: weekdayBeforeTime) else { return nil }
            // Back into the whole line's indices: the head is its prefix.
            let lo = lower.utf16.index(lower.startIndex, offsetBy: head.utf16.distance(from: head.startIndex, to: r.lowerBound))
            let hi = lower.utf16.index(lower.startIndex, offsetBy: head.utf16.distance(from: head.startIndex, to: r.upperBound))
            return (d, lo..<hi)
        } ?? spanDay(in: lower, today: today) ?? day(in: lower, today: today, weekdayBeforeTime: weekdayBeforeTime)
        if let (d, range) = dayHit {
            // "this week" names a span, not a day: no day, so it waits in Anytime under This week
            // instead of landing on today (build 14, 5.8). The words still leave the title.
            if !Self.saysThisWeek(String(lower[range])) { out.day = d }
            text.removeSubrange(convert(range, in: lower, to: text))
            lower = text.lowercased()
        }
        if lower.contains("tonight") && out.day == nil { out.day = today }

        out.people = matchPeople(lower, context.people)
        out.project = matchProject(lower, context.projects)
        out.title = cleaned(text, dateRemoved: dayHit != nil)

        // Kind.
        let eventish = eventWords.contains { lower.contains($0) }
        if explicitTask {
            out.kind = .task
        } else if out.startMinute != nil && eventish {
            out.kind = .event
        } else if looksLikeNote(lower) && out.day == nil && out.startMinute == nil {
            out.kind = .note
        } else {
            out.kind = .task
        }

        // A repeating item with no day starts on the page's day.
        if out.repeatRule != nil && out.day == nil { out.day = today }
        // A timed item with no day is for the page's day.
        if out.startMinute != nil && out.day == nil { out.day = today }
        // An emphatic line with no day is for today: "cat food for nebula!!".
        if emphatic && out.day == nil { out.day = today }
        out.isAnytime = out.day == nil

        // Confidence.
        var confidence = 0.85
        if explicitTask || out.startMinute != nil || out.day != nil { confidence = 0.92 }
        if questions { confidence -= 0.3 }
        if out.title.split(separator: " ").count <= 1 && !explicitTask { confidence -= 0.25 }
        if looksLikeNote(lower) { confidence -= out.kind == .note ? 0.15 : 0.3 }
        out.confidence = max(0.05, min(1, confidence))
        out.needsModel = out.confidence < 0.7 || (out.project == nil && !context.projects.isEmpty && out.kind != .event)
        return out
    }

    // MARK: Pieces

    static func moodWord(_ lower: String) -> String? {
        let words = lower.split(whereSeparator: { !$0.isLetter }).map(String.init)
        return words.first { moods.contains($0) }
    }

    static func looksLikeNote(_ lower: String) -> Bool {
        let hedges = [" might ", " maybe ", " could ", " wondering ", " i think ", " what if "]
        let padded = " " + lower + " "
        return hedges.contains { padded.contains($0) }
    }

    static func matchPeople(_ lower: String, _ people: [String]) -> [String] {
        NameMatch.mentioned(in: lower, among: people)
    }

    static func matchProject(_ lower: String, _ projects: [String]) -> String? {
        projects
            .filter { lower.contains($0.lowercased()) }
            .max { $0.count < $1.count }
    }

    static func cleaned(_ s: String, dateRemoved: Bool = false) -> String {
        var t = s.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        // Connectors left dangling once the date and time words are gone. "in" only when a date
        // went ("trip in january"), so "check in" keeps its word.
        let tails = [" at", " on", " by", " from", " for", " this", " next", " every", ","] + (dateRemoved ? [" in"] : [])
        for tail in tails {
            while t.lowercased().hasSuffix(tail) { t = String(t.dropLast(tail.count)) }
        }
        for head in ["at ", "on "] where t.lowercased().hasPrefix(head) { t = String(t.dropFirst(head.count)) }
        t = t.replacingOccurrences(of: " ,", with: ",")
        let collapsed = t.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return collapsed.trimmingCharacters(in: CharacterSet(charactersIn: " ,;-").union(.whitespaces))
    }

    /// Maps a range found in `lower` onto `text`. Lowercasing keeps lengths for the text
    /// a planner holds, so the offsets carry across.
    static func convert(_ r: Range<String.Index>, in lower: String, to text: String) -> Range<String.Index> {
        let a = lower.distance(from: lower.startIndex, to: r.lowerBound)
        let b = lower.distance(from: lower.startIndex, to: r.upperBound)
        let lo = text.index(text.startIndex, offsetBy: min(a, text.count))
        let hi = text.index(text.startIndex, offsetBy: min(b, text.count))
        return lo..<hi
    }

    /// "3pm to 4pm", "3-4pm", "6:30pm - 7:45pm", "from 12 to 1:30pm", "10pm to 2am": the start,
    /// the length in minutes and the words. One end needs am, pm or minutes, so "2 to 3 lemons"
    /// and "pages 10-20" stay counts. An end without am or pm takes the other end's.
    static func timeRange(in lower: String) -> (Int, Int, Range<String.Index>)? {
        let clock = #"(\d{1,2}(?::\d{2})?)\s*(am|pm|a|p)?"#
        guard let regex = try? Regex(#"\b(?:from\s+|at\s+)?"# + clock + #"\s*(?:-|–|—|to|until|till)\s*"# + clock + #"(?![\w:])"#),
              let m = lower.firstMatch(of: regex),
              let a = m.output[1].substring.map(String.init),
              let b = m.output[3].substring.map(String.init) else { return nil }
        let aPeriod = m.output[2].substring.map(String.init)
        let bPeriod = m.output[4].substring.map(String.init)
        guard aPeriod != nil || bPeriod != nil || a.contains(":") || b.contains(":") else { return nil }
        guard let end = WhenParser.minute(b + (bPeriod ?? aPeriod ?? "")) else { return nil }
        var start: Int?
        if let aPeriod {
            start = WhenParser.minute(a + aPeriod)
        } else if let bPeriod {
            // "3-4pm" is 3 PM; "11 to 1pm" is 11 AM, since 11 PM would end before it started.
            start = WhenParser.minute(a + bPeriod)
            if let s = start, s > end, let am = WhenParser.minute(a + "am"), am < end { start = am }
        } else {
            start = WhenParser.minute(a)
        }
        guard let start else { return nil }
        var length = end - start
        if length <= 0 { length += 24 * 60 }
        guard length > 0, length <= 16 * 60 else { return nil }
        return (start, length, m.range)
    }

    static func time(in lower: String) -> (Int, Range<String.Index>)? {
        for (phrase, minute) in daypartTimes {
            if let r = lower.range(of: phrase) { return (minute, r) }
        }
        // "tomorrow morning", "friday evening": the part of the day after a day word is a time,
        // and the day word stays for the day reader.
        let parts: [(String, Int)] = [("morning", 9 * 60), ("afternoon", 14 * 60), ("evening", 19 * 60), ("night", 20 * 60)]
        if let regex = try? Regex(#"\b(?:today|tomorrow|tmrw|mon|monday|tue|tues|tuesday|wed|wednesday|thu|thur|thurs|thursday|fri|friday|sat|saturday|sun|sunday)\s+(morning|afternoon|evening|night)\b"#),
           let m = lower.firstMatch(of: regex), let part = m.output[1].substring, let r = m.output[1].range,
           let minute = parts.first(where: { $0.0 == part })?.1 {
            // Take the space before it too, so the day word is left on its own.
            let lo = lower.index(before: r.lowerBound)
            return (minute, lo..<r.upperBound)
        }
        // "at 5:30", "6:15", "6pm", "at 7", "noon".
        let patterns = [
            #"\bat\s+(\d{1,2}(:\d{2})?\s*(am|pm|a|p)?)\b"#,
            #"\b(\d{1,2}:\d{2}\s*(am|pm|a|p)?)\b"#,
            #"\b(\d{1,2}\s*(am|pm))\b"#,
            #"\b(?:at\s+)?(noon|midnight)\b"#,
        ]
        for p in patterns {
            guard let regex = try? Regex(p),
                  let m = lower.firstMatch(of: regex),
                  let group = m.output[1].substring,
                  let minute = WhenParser.minute(String(group)) else { continue }
            return (minute, m.range)
        }
        return nil
    }

    /// Spans of days (UX review, Dec 21: "book a dentist visit this week" went to Anytime). Each
    /// gives a sensible day: what's left of this week or month starts today, next week on its
    /// Monday, a weekend on its Saturday, and "end of the month" (or "by" one) on its last day.
    /// A leading "by", "in", "for", "during" or "before" goes with the words.
    static func spanDay(in lower: String, today: LocalDay) -> (LocalDay, Range<String.Index>)? {
        let wd = today.weekday.rawValue   // Monday 0 … Sunday 6
        let saturday = today.adding(days: wd == 6 ? -1 : (5 - wd + 7) % 7)
        let lastOfMonth = today.firstOfMonth.addingClamped(months: 1).adding(days: -1)
        let spans: [(String, LocalDay)] = [
            (#"(?:the\s+)?end\s+of\s+(?:the\s+)?month"#, lastOfMonth),
            (#"(?:the\s+)?end\s+of\s+(?:the\s+)?year"#, LocalDay(year: today.year, month: 12, day: 31) ?? today),
            (#"(?:the\s+)?end\s+of\s+(?:the\s+)?week"#, wd <= 4 ? today.adding(days: 4 - wd) : today),
            (#"next\s+weekend"#, saturday.adding(days: 7)),
            // "this weekend", "over the weekend"; a bare "weekend" ("a weekend trip") is not a day.
            (#"(?:this|the)\s+weekend"#, wd >= 5 ? today : saturday),
            (#"this\s+week"#, today),
            (#"this\s+month"#, today),
            (#"next\s+year"#, LocalDay(year: today.year + 1, month: 1, day: 1) ?? today),
        ]
        for (words, day) in spans {
            guard let regex = try? Regex(#"\b(?:(?:by|in|for|during|before|over)\s+)?(?:the\s+)?"# + words + #"\b"#),
                  let m = lower.firstMatch(of: regex) else { continue }
            return (day, m.range)
        }
        return nil
    }

    static func day(in lower: String, today: LocalDay, weekdayBeforeTime: Bool = false) -> (LocalDay, Range<String.Index>)? {
        // Try word windows, longest first, and skip bare numbers (they are counts, not days).
        let tokens = tokenRanges(lower)
        for size in stride(from: 3, through: 1, by: -1) {
            guard tokens.count >= size else { continue }
            for i in 0...(tokens.count - size) {
                var lo = tokens[i].lowerBound
                let hi = tokens[i + size - 1].upperBound
                let phrase = String(lower[lo..<hi])
                if size == 1, phrase.allSatisfy(\.isNumber) || phrase.count < 3 { continue }
                // A date never spans a comma: "read book 19, feb 3" is Feb 3, not "19 feb".
                if size > 1, phrase.contains(",") { continue }
                if size > 1, isCountNotDay(tokens, at: i, in: lower) { continue }
                if size == 1, ["may", "sat", "sun", "wed", "mar"].contains(phrase) && !lowerHasDayCue(lower, before: lo)
                    && !weekdayBeforeTime && !timeFollows(tokens, after: i, in: lower) { continue }
                // A bare ordinal is a date only as "the 9th": "the loft on 9th" is a street.
                if size == 1, phrase.range(of: #"^\d{1,2}(st|nd|rd|th)$"#, options: .regularExpression) != nil,
                   i == 0 || String(lower[tokens[i - 1]]) != "the" { continue }
                guard let d = WhenParser.day(phrase, today: today) else { continue }
                // Take a leading "the" ("on the 1st"), then a leading "on" or "by", with it.
                var j = i
                if j > 0, String(lower[tokens[j - 1]]) == "the" { j -= 1; lo = tokens[j].lowerBound }
                if j > 0 {
                    let prev = String(lower[tokens[j - 1]])
                    if prev == "on" || prev == "by" { lo = tokens[j - 1].lowerBound }
                }
                return (d, lo..<hi)
            }
        }
        return nil
    }

    /// Words that make the number after them a count, not a day: "chapter 5", "part 1", "book 19".
    static let countWords: Set<String> = [
        "chapter", "ch", "chap", "part", "pt", "book", "vol", "volume", "episode", "ep", "season",
        "lesson", "unit", "module", "page", "pages", "step", "level", "week", "day", "no", "number", "#",
    ]

    /// A window that starts with a bare number ("5 jan") is not a date when the number counts
    /// something ("chapter 5 jan 4") or when the month is followed by its own day ("5 jan 4"
    /// reads as Jan 4). Then the "mon D" window later in the line wins.
    private static func isCountNotDay(_ tokens: [Range<String.Index>], at i: Int, in lower: String) -> Bool {
        let first = String(lower[tokens[i]])
        guard !first.isEmpty, first.allSatisfy(\.isNumber) else { return false }
        if i > 0 {
            let prev = String(lower[tokens[i - 1]])
            if countWords.contains(prev) { return true }
            // "#5 jan 4": the token holds no "#", so look at the character before the number.
            if lower[..<tokens[i].lowerBound].hasSuffix("#") { return true }
        } else if lower[..<tokens[i].lowerBound].hasSuffix("#") {
            return true
        }
        if i + 2 < tokens.count {
            let next2 = String(lower[tokens[i + 2]])
            if let n = Int(next2), (1...31).contains(n),
               WhenParser.day(String(lower[tokens[i + 1].lowerBound..<tokens[i + 2].upperBound]),
                              today: LocalDay(year: 2026, month: 1, day: 1)!) != nil {
                return true
            }
        }
        return false
    }

    /// "sat 2pm", "sun at 10": a short weekday followed by a time is a day.
    private static func timeFollows(_ tokens: [Range<String.Index>], after i: Int, in lower: String) -> Bool {
        guard i + 1 < tokens.count else { return false }
        let next = String(lower[tokens[i + 1]])
        return next == "at" || next.range(of: #"^\d{1,2}(:\d{2})?(am|pm)?$"#, options: .regularExpression) != nil
    }

    private static func lowerHasDayCue(_ lower: String, before index: String.Index) -> Bool {
        // The word just before: "trip in may" is the month, "it may rain" is not.
        let before = lower[..<index].split(whereSeparator: { !$0.isLetter }).last.map(String.init) ?? ""
        return ["on", "next", "this", "by", "in", "until", "till", "before", "after", "from", "since", "early", "mid", "late"]
            .contains(before)
    }

    static func tokenRanges(_ s: String) -> [Range<String.Index>] {
        var out: [Range<String.Index>] = []
        var start: String.Index?
        var i = s.startIndex
        while i < s.endIndex {
            let c = s[i]
            let isWordChar = c.isLetter || c.isNumber || c == "/" || c == "-"
            if isWordChar, start == nil { start = i }
            if !isWordChar, let st = start { out.append(st..<i); start = nil }
            i = s.index(after: i)
        }
        if let st = start { out.append(st..<s.endIndex) }
        return out
    }

    static func repeatRule(in lower: String, start: LocalDay) -> (RepeatRule, Range<String.Index>)? {
        let simple: [(String, RepeatRule)] = [
            ("every morning", .daily), ("every night", .daily), ("every evening", .daily),
            ("every day", .daily), ("everyday", .daily), ("daily", .daily),
            ("every weekday", .weekdays), ("weekdays", .weekdays),
            ("every week", .weekly()), ("weekly", .weekly()),
            ("every month", .monthly), ("monthly", .monthly),
            ("every other week", RepeatRule(freq: .custom, every: 2, unit: .week)),
        ]
        // "every thursday", "every mon and thu"
        let names = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
        if let r = lower.range(of: "every ") {
            var days: [Weekday] = []
            var end = r.upperBound
            for token in tokenRanges(lower) where token.lowerBound >= r.upperBound {
                let word = String(lower[token])
                if word == "and" { continue }
                guard word.count >= 3, let i = names.firstIndex(where: { $0.hasPrefix(word) }) else { break }
                days.append(Weekday(rawValue: i)!)
                end = token.upperBound
            }
            if !days.isEmpty { return (.weekly(days), r.lowerBound..<end) }
        }
        for (phrase, rule) in simple {
            if let r = lower.range(of: phrase) {
                var rule = rule
                if rule.freq == .weekly && rule.days.isEmpty { rule.days = [start.weekday] }
                return (rule, r)
            }
        }
        return nil
    }

    static func duration(in lower: String) -> (Int, Range<String.Index>)? {
        guard let regex = try? Regex(#"\bfor\s+(\d+(?:\.\d+)?)\s*(m|min|mins|minutes|h|hr|hrs|hour|hours)\b"#),
              let m = lower.firstMatch(of: regex),
              let n = m.output[1].substring.flatMap({ Double($0) }),
              let unit = m.output[2].substring else { return nil }
        let minutes = unit.hasPrefix("h") ? Int(n * 60) : Int(n)
        return (minutes, m.range)
    }
}
