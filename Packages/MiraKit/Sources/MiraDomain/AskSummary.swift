import Foundation
import MiraCore
import MiraModel

// Answers on a full planner summarise (astrid, Dec 21: "what's left" was a wall of 39 lines):
// the count first, what has a time, then a few of the rest, then one link to all of it.

/// One line of an answer's list. Tapping it opens the thing, or the day or list it stands for.
public struct AskRow {
    public var text: String
    public var doc: SearchDoc?
    public var place: AskPlace?
    public init(_ text: String, doc: SearchDoc? = nil, place: AskPlace? = nil) {
        self.text = text
        self.doc = doc
        self.place = place
    }
}

/// Where an answer's "+27 more" goes.
public enum AskPlace: Equatable, Sendable {
    case day(LocalDay), project(UUID), person(UUID)
    case inbox, people, habits, anytime, vision, search
}

/// What an answer left out, and where to see it.
public struct AskMore: Equatable, Sendable {
    public var count: Int
    public var place: AskPlace
    public var label: String
    public init(_ count: Int, _ place: AskPlace, label: String? = nil) {
        self.count = count
        self.place = place
        self.label = label ?? "+\(count) more"
    }
}

/// One thing that could be listed.
struct AskThing {
    var title: String
    var minute: Int?
    var doc: SearchDoc?
}

enum AskSummary {
    static let timedShown = 8
    static let restShown = 5

    /// Timed things first, then a few of the rest, with repeats of the same thing as one line.
    /// `hidden` is how many things no line stands for.
    static func rows(_ things: [AskThing], timed: Int = timedShown, rest: Int = restShown,
                     place: AskPlace) -> (rows: [AskRow], hidden: Int) {
        let lines = grouped(things)
        let clock = lines.filter { $0.minute != nil }.sorted { $0.minute! < $1.minute! }
        let loose = lines.filter { $0.minute == nil }
        // Up to two repeat lines always show: they stand for the most.
        let repeats = loose.filter { $0.count > 1 }.sorted { $0.count > $1.count }
        let kept = repeats.prefix(min(2, rest))
        let singles = loose.filter { $0.count == 1 }.prefix(rest - kept.count)
        let extra = repeats.dropFirst(kept.count).prefix(rest - kept.count - singles.count)
        let shown = Array(clock.prefix(timed)) + Array(singles) + Array(kept) + Array(extra)
        return (shown.map { l in
            AskRow(l.minute.map { "\(Labels.time(minute: $0)): \(l.title)" } ?? l.title, doc: l.doc, place: l.doc == nil && l.count > 1 ? place : nil)
        }, things.count - shown.reduce(0) { $0 + $1.count })
    }

    struct Line {
        var title: String
        var minute: Int?
        var count: Int
        var doc: SearchDoc?
    }

    /// Repeats at the same time (or with none) as one line: "20 check-ins", "3 × water the ferns".
    static func grouped(_ things: [AskThing]) -> [Line] {
        struct Key: Hashable { var minute: Int?; var words: String }
        let same = Dictionary(grouping: things) { Key(minute: $0.minute, words: words($0.title).joined(separator: " ")) }
        let alike = Dictionary(grouping: things.filter { stem($0.title) != nil }) { Key(minute: $0.minute, words: stem($0.title)!) }
        var out: [Line] = []
        var done = Set<Key>()
        for t in things {
            if let s = stem(t.title), let all = alike[Key(minute: t.minute, words: s)], all.count >= 3 {
                if done.insert(Key(minute: t.minute, words: "~" + s)).inserted {
                    out.append(Line(title: name(s, count: all.count), minute: t.minute, count: all.count))
                }
                continue
            }
            let key = Key(minute: t.minute, words: words(t.title).joined(separator: " "))
            if !key.words.isEmpty, let all = same[key], all.count > 1 {
                if done.insert(key).inserted {
                    out.append(Line(title: "\(all.count) × \(ThingTitle.lookup(t.title))", minute: t.minute, count: all.count))
                }
                continue
            }
            out.append(Line(title: t.title, minute: t.minute, count: 1, doc: t.doc))
        }
        return out
    }

    /// "check in with" for "🌿 Check in with Zoya": what repeated things share.
    static func stem(_ title: String) -> String? {
        let w = words(title)
        guard let i = w.prefix(4).firstIndex(where: { ["with", "to", "for", "about"].contains($0) }), i > 0, i + 1 < w.count else { return nil }
        return w[...i].joined(separator: " ")
    }

    private static let plurals = [
        "check in with": "check-ins", "check in on": "check-ins", "catch up with": "catch-ups", "follow up with": "follow-ups",
        "call with": "calls", "meeting with": "meetings", "coffee with": "coffees", "lunch with": "lunches",
        "dinner with": "dinners", "reply to": "replies",
    ]

    static func name(_ stem: String, count: Int) -> String {
        plurals[stem].map { "\(count) \($0)" } ?? "\(count) that start “\(stem)”"
    }

    /// Lower-case words, without emoji or punctuation.
    static func words(_ s: String) -> [String] {
        s.lowercased().replacingOccurrences(of: "’", with: "'")
            .split { !$0.isLetter && !$0.isNumber && $0 != "'" }.map(String.init)
    }
}

extension AskAnswer {
    /// A list: the count in a sentence, the lines, then what was left out.
    init(lead: String, rows: [AskRow], more: AskMore? = nil, total: Int? = nil, citations: [SearchDoc]? = nil) {
        self.init(text: ([lead] + rows.map { "• \($0.text)" }).joined(separator: "\n"),
                  citations: citations ?? rows.compactMap(\.doc), action: nil,
                  facts: rows.map(\.text) + (more.map { m in ["\(m.count) more aren’t listed here\(total.map { ", out of \($0) in all" } ?? "")"] } ?? []))
        self.lead = lead
        self.rows = rows
        self.more = more
    }
}

// MARK: - Something specific

extension AskEngine {
    /// Words after "for", "about" or "on" that aren't a name: a time, or her planner itself.
    private static let general: Set<String> = [
        "today", "tonight", "tomorrow", "morning", "afternoon", "evening", "week", "weeks", "weekend", "month", "months", "year",
        "day", "days", "now", "soon", "later", "next", "january", "february", "march", "april", "may", "june", "july", "august",
        "september", "october", "november", "december", "me", "it", "that", "this", "inbox", "habits", "anytime", "calendar", "schedule",
        "list", "plate", "plan", "planner", "agenda", "mind", "vision", "library", "notes", "tasks", "projects", "people",
    ]

    /// What the question is about: "social club" in "what's left for the social club?".
    static func subject(_ q: String) -> String? {
        let w = AskSummary.words(q)
        guard let i = w.lastIndex(where: { ["for", "about", "on", "with", "of", "in"].contains($0) }) else { return nil }
        var rest = Array(w[(i + 1)...])
        while let f = rest.first, ["the", "my", "our", "a", "an"].contains(f) { rest.removeFirst() }
        return rest.isEmpty ? nil : rest.joined(separator: " ")
    }

    /// The project, area, habit, person or day the question names. Nil when it's about her
    /// planner in general; when it names something Mira can't find, the answer says so plainly
    /// instead of listing the whole day.
    func specific(_ q: String) -> AskAnswer? {
        let asked = AskSummary.words(q)
        func named(_ name: String) -> Bool {
            let n = AskSummary.words(name)
            return !n.isEmpty && n.count <= asked.count && (0...(asked.count - n.count)).contains { Array(asked[$0..<($0 + n.count)]) == n }
        }
        func longest<T>(_ all: [T], _ name: (T) -> String) -> T? {
            all.filter { named(name($0)) }.max { AskSummary.words(name($0)).count < AskSummary.words(name($1)).count }
        }
        let projects = queries.projects(), areas = queries.areas()
        let subject = Self.subject(q)
        let general = subject.map { !Set(AskSummary.words($0)).isDisjoint(with: Self.general) } ?? true

        if let p = longest(projects, \.title) { return project(p) }
        if let subject, !general {
            let s = Set(AskSummary.words(subject))
            /// "fight night" finds "🥊 compete in the december fight night".
            func fits(_ name: String) -> Bool { s.isSubset(of: AskSummary.words(name)) }
            if let a = areas.first(where: { fits($0.name) }) { return area(a) }
            if let p = projects.first(where: { fits($0.title) }) { return project(p) }
            if readsPeople, let p = queries.people(today: today).first(where: { fits($0.name) }) { return person(p) }
            if let h = queries.habits().first(where: { fits($0.title) }) { return habits([h]) }
            if let d = WhenParser.day(subject, today: today) { return day(d, name: "on \(Labels.day(d, today: today))") }
            let plans = ["left", "due", "deadline", "today", "week", "next", "planned", "going", "habit"].contains { q.contains($0) }
            guard plans else { return nil }
            let found = searchAnswer(subject)
            return found.citations.isEmpty
                ? AskAnswer(text: "I couldn’t find anything called “\(subject)”.", citations: [], action: nil, facts: []) : found
        }
        if let a = longest(areas, \.name), q.contains("left") || q.contains("going") || q.contains("how") { return area(a) }
        if q.contains("going") || q.contains("streak"), let h = longest(queries.habits().filter { !$0.isPaused }, \.title) { return habits([h]) }
        return nil
    }

    private func thing(_ e: Entry) -> AskThing { AskThing(title: e.title, minute: nil, doc: doc(entry: e)) }

    /// What's open in an area and its projects.
    private func area(_ a: Area) -> AskAnswer {
        let key = a.name.lowercased()
        let same = queries.areas().filter { $0.name.lowercased() == key }
        let ids = Set(same.map(\.id))
        var all: [Entry] = same.flatMap { $0.entries ?? [] }
        for p in queries.projects() where p.status != .done {
            if let home = p.liveArea, ids.contains(home.id) { all += queries.tasks(of: p) }
        }
        var seen = Set<UUID>()
        let open: [Entry] = all.filter { e in
            guard e.deletedAt == nil, e.kind != .note, e.state == .filed, e.status == .open else { return false }
            return seen.insert(e.id).inserted
        }
        let name = a.name.emojiSpaced
        guard !open.isEmpty else { return AskAnswer(text: "Nothing is open in \(name).", citations: [], action: nil, facts: []) }
        let s = AskSummary.rows(open.map(thing), place: .vision)
        return AskAnswer(lead: open.count == 1 ? "One thing open in \(name):" : "\(open.count) things open in \(name):", rows: s.rows,
                         more: s.hidden > 0 ? AskMore(s.hidden, .vision) : nil, total: open.count)
    }

    /// What's planned with someone, soonest first, and their birthday.
    private func person(_ p: Person) -> AskAnswer {
        let open = queries.entries(about: p).filter { $0.kind != .note && $0.status == .open && $0.state == .filed }
            .sorted { ($0.day?.iso ?? "9") < ($1.day?.iso ?? "9") }
        let name = p.name.emojiSpaced
        let card = SearchDoc(id: "p:\(p.id.uuidString)", kind: .person, title: p.name)
        let birthday = p.birthday.map { "Birthday \(Labels.dayInSentence($0.next(onOrAfter: today), today: today))." }
        guard !open.isEmpty else {
            return AskAnswer(text: ["Nothing open with \(name).", birthday].compactMap { $0 }.joined(separator: " "), citations: [card], action: nil, facts: [])
        }
        let shown = open.prefix(AskSummary.restShown)
        let hidden = open.count - shown.count
        let lead = open.count == 1 ? "One thing open with \(name)." : "\(open.count) things open with \(name)."
        return AskAnswer(lead: [lead, birthday].compactMap { $0 }.joined(separator: " "),
                         rows: shown.map { e in AskRow(e.title + (e.day.map { ": \(Labels.day($0, today: today))" } ?? ""), doc: doc(entry: e)) },
                         more: hidden > 0 ? AskMore(hidden, .person(p.id)) : nil, total: open.count)
    }

    /// "When is Zoya's birthday?": hers alone. Nil when the question names nobody.
    func birthdayOf(_ q: String) -> AskAnswer? {
        let plain = q.replacingOccurrences(of: "’", with: "'")
        guard let r = plain.range(of: "[\\p{L}\\p{N} ]+(?='s birthday)", options: .regularExpression) else { return nil }
        let skip: Set<String> = ["s", "when", "is", "what", "whats", "was", "day", "on", "it", "the", "my", "about", "for", "until", "till", "how", "long", "many", "days"]
        let who = AskSummary.words(String(plain[r])).filter { !skip.contains($0) }
        guard !who.isEmpty, Set(who).isDisjoint(with: Self.general.subtracting(["may", "june", "april", "august"])) else { return nil }
        guard let p = queries.people(today: today).first(where: { Set(who).isSubset(of: AskSummary.words($0.name)) }) else {
            return AskAnswer(text: "I couldn’t find anyone called “\(who.joined(separator: " "))”.", citations: [], action: nil, facts: [])
        }
        let card = SearchDoc(id: "p:\(p.id.uuidString)", kind: .person, title: p.name)
        let name = p.name.emojiSpaced
        guard let b = p.birthday else { return AskAnswer(text: "You haven’t added a birthday for \(name).", citations: [card], action: nil, facts: []) }
        return AskAnswer(text: "\(name)’s birthday is \(Labels.dayInSentence(b.next(onOrAfter: today), today: today)).", citations: [card], action: nil, facts: [])
    }

    /// Everything with no day.
    func anytimeAnswer() -> AskAnswer {
        let all = queries.anytime()
        guard !all.isEmpty else { return AskAnswer(text: "Nothing is in Anytime.", citations: [], action: nil, facts: []) }
        let s = AskSummary.rows(all.map(thing), place: .anytime)
        return AskAnswer(lead: all.count == 1 ? "One thing in Anytime:" : "\(all.count) things in Anytime:", rows: s.rows,
                         more: s.hidden > 0 ? AskMore(s.hidden, .anytime) : nil, total: all.count)
    }
}
