import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

/// A change Ask Mira makes. A plain request for one thing is done at once (`AskAnswer.actsNow`);
/// she asks first only when she isn't sure what was meant, or which days a repeat means
/// (build 14, 5.61).
public enum ProposedAction: Equatable {
    /// `from` is the occurrence day when the entry repeats: the confirm then asks "Just this one"
    /// or "All future", as the editor does.
    case move(entryID: UUID, to: LocalDay, from: LocalDay? = nil)
    /// `on` is the day to mark, for a repeating entry (today).
    case markDone(entryID: UUID, on: LocalDay? = nil)
    case add(text: String)

    /// A move of one day of a repeating item: the confirm offers both scopes.
    public var asksScope: Bool {
        if case .move(_, _, let from) = self { return from != nil }
        return false
    }

    /// The words on the confirm button's card.
    @MainActor
    public func label(queries: Queries, today: LocalDay) -> String {
        switch self {
        case .move(let id, let day, _):
            return "Move “\(queries.entry(id: id.uuidString)?.title ?? "it")” to \(Labels.day(day, today: today).lowercasedFirstIfRelative)"
        case .markDone(let id, _):
            return "Mark “\(queries.entry(id: id.uuidString)?.title ?? "it")” done"
        case .add(let text):
            return "Add “\(text)”"
        }
    }
}

/// Ask Mira's reply: words, the things they came from, and maybe a change to confirm.
public struct AskAnswer {
    public var text: String
    public var citations: [SearchDoc]
    public var action: ProposedAction?
    /// Plain facts the on-device model may reword. The rules' own text is used when there is no model.
    public var facts: [String]
    /// "I did gym" when gym is already done today: nothing to confirm, and a toast says so.
    public var alreadyDone = false
    /// "Plan my day" when today holds more than fits: the answer shows the Plan my day card.
    public var plansDay = false
    /// A list answer's sentence and lines, which `text` spells out; empty for a plain sentence.
    public var lead = ""
    public var rows: [AskRow] = []
    /// What the answer left out, and where all of it is.
    public var more: AskMore?
    /// The change is done as soon as it's asked for, and the reply is its own words with Undo
    /// ("Added “milk” to Anytime"): no "Want me to add this?" (build 14, 5.61).
    public var actsNow = false

    public init(text: String, citations: [SearchDoc], action: ProposedAction?, facts: [String], alreadyDone: Bool = false) {
        self.text = text
        self.citations = citations
        self.action = action
        self.facts = facts
        self.alreadyDone = alreadyDone
    }
}

/// One event from her calendars, for "What's left today?".
public struct AskEvent: Sendable, Equatable {
    public var title: String
    public var startMinute: Int?
    public var durationMinutes: Int?
    public init(title: String, startMinute: Int?, durationMinutes: Int?) {
        self.title = title
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
    }
}

/// Answers questions from the store with plain rules. The on-device model, where present,
/// only rewords these answers; it never invents items, and every change goes through a confirm.
@MainActor
public struct AskEngine {
    public let queries: Queries
    public let today: LocalDay
    public let minute: Int
    public var weekStart: Weekday = .monday
    /// Settings › What Ask may read. Tasks and events are always read.
    public var readsNotes = true
    public var readsPeople = true
    /// Her calendars' events on a day, as Today's Schedule shows them (switched-off calendars
    /// left out). The app passes them in; Mira's own items come from Queries.
    public var calendarEvents: (LocalDay) -> [AskEvent] = { _ in [] }

    /// Today's plan, as Today's Plan my day card works it out; nil when nothing needs to move.
    /// The app passes it in, since it counts her calendars too.
    public var planToday: () -> DayPlanner.Plan? = { nil }

    public init(queries: Queries, today: LocalDay, minute: Int, weekStart: Weekday = .monday,
                readsNotes: Bool = true, readsPeople: Bool = true) {
        self.queries = queries
        self.today = today
        self.minute = minute
        self.weekStart = weekStart
        self.readsNotes = readsNotes
        self.readsPeople = readsPeople
    }

    /// Questions shown as chips before the user types.
    public static let suggestions = [
        "What's left today?",
        "What's due soon?",
        "Whose birthday is coming up?",
        "How are my habits going?",
        "What's in my Inbox?",
    ]

    public func answer(_ question: String) -> AskAnswer {
        let q = question.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return AskAnswer(text: "Ask me about your day, projects, habits or people.", citations: [], action: nil, facts: []) }

        if let a = actionAnswer(q, original: question) { return a }
        if Self.asksForPlan(q) { return planAnswer() }
        if q.contains("birthday") {
            guard readsPeople else {
                return AskAnswer(text: "I don’t read People. You can let me in Settings › AI.", citations: [], action: nil, facts: [])
            }
            return birthdayOf(q) ?? birthdays()
        }
        if q.contains("inbox") { return inbox() }
        // A project, area, person or day by name comes before her planner in general.
        if let a = specific(q) { return a }
        if q.contains("habit") || q.contains("streak") { return habits() }
        if q.contains("due") || q.contains("deadline") { return due(q) }
        if q.contains("anytime") { return anytimeAnswer() }
        if q.contains("tomorrow") { return day(today.adding(days: 1), name: "tomorrow") }
        if q.contains("today") { return day(today, name: "today") }
        if q.contains("week") { return week() }
        if q.contains("left") || q.contains("my day") || q.contains("on now") { return day(today, name: "today") }
        return searchAnswer(question)
    }

    // MARK: Questions

    static func asksForPlan(_ q: String) -> Bool {
        ["plan my day", "plan today", "plan the day"].contains { q.contains($0) }
    }

    /// "Plan my day": the card when today is too full, else what's on today and that it can stay.
    private func planAnswer() -> AskAnswer {
        guard planToday() != nil else {
            var a = day(today, name: "today")
            if !a.facts.isEmpty { a.text = "Nothing needs to move today.\n" + a.text; a.lead = "Nothing needs to move today. " + a.lead }
            return a
        }
        var a = AskAnswer(text: "Today holds more than fits. Here’s a plan:", citations: [], action: nil, facts: [])
        a.plansDay = true
        return a
    }

    func day(_ d: LocalDay, name: String) -> AskAnswer {
        let items = queries.items(on: d).filter { $0.kind != .note && $0.status == .open }
        // "Left" means it hasn't ended: an event under way still counts, as Today shows it "now".
        let upcoming = d == today ? items.filter { i in
            guard i.kind != .task, let s = i.startMinute else { return true }
            return s + max(1, i.durationMinutes ?? 60) > minute
        } : items
        // Her calendars' events, as Today's Schedule shows them (hidden calendars left out).
        let device = calendarEvents(d).filter { e in
            d != today || e.startMinute.map { $0 + max(1, e.durationMinutes ?? 60) > minute } ?? true
        }
        guard !upcoming.isEmpty || !device.isEmpty else {
            return AskAnswer(text: d == today ? "Nothing left today." : "Nothing planned for \(name).", citations: [], action: nil, facts: [])
        }
        let things = upcoming.map { AskThing(title: $0.title, minute: $0.startMinute, doc: doc($0)) }
            + device.map { AskThing(title: $0.title, minute: $0.startMinute, doc: nil) }
        let s = AskSummary.rows(things, place: .day(d))
        // The count first; on a full day, how much of it has a time.
        let timed = things.filter { $0.minute != nil }.count
        let lead = things.count == 1 ? "One thing \(name):"
            : "\(things.count) things \(name)\(s.hidden > 0 && timed > 0 && timed < things.count ? ", \(timed) with a time" : ""):"
        return AskAnswer(lead: lead, rows: s.rows, more: s.hidden > 0 ? AskMore(s.hidden, .day(d)) : nil, total: things.count)
    }

    /// A line for each day left this week: what has a time first, then how many more.
    private func week() -> AskAnswer {
        let start = today.startOfWeek(weekStart)
        var rows: [AskRow] = []
        var total = 0
        for n in 0..<7 {
            let d = start.adding(days: n)
            guard d >= today else { continue }
            let things = queries.items(on: d).filter { $0.kind != .note && $0.status == .open }.map { AskThing(title: $0.title, minute: $0.startMinute, doc: nil) }
                + calendarEvents(d).map { AskThing(title: $0.title, minute: $0.startMinute, doc: nil) }
            if things.isEmpty { continue }
            total += things.count
            let lines = AskSummary.grouped(things).sorted { ($0.minute ?? 1440) < ($1.minute ?? 1440) }
            let shown = lines.prefix(3)
            let hidden = things.count - shown.reduce(0) { $0 + $1.count }
            rows.append(AskRow("\(Labels.day(d, today: today)): \(shown.map(\.title).joined(separator: ", "))\(hidden > 0 ? " and \(hidden) more" : "")",
                               place: .day(d)))
        }
        guard !rows.isEmpty else { return AskAnswer(text: "The rest of the week is clear.", citations: [], action: nil, facts: []) }
        return AskAnswer(lead: total == 1 ? "One thing left this week:" : "\(total) things left this week:", rows: rows)
    }

    private func due(_ q: String) -> AskAnswer {
        let (end, when): (LocalDay, String) = q.contains("today") ? (today, "today")
            : q.contains("tomorrow") ? (today.adding(days: 1), "by tomorrow")
            : q.contains("week") && !q.contains("next") ? (today.startOfWeek(weekStart).adding(days: 6), "this week")
            : (today.adding(days: 60), "in the next two months")
        let list = queries.deadlines(in: today...end)
        guard !list.isEmpty else { return AskAnswer(text: "Nothing is due \(when).", citations: [], action: nil, facts: []) }
        let rows = list.prefix(AskSummary.restShown).map { d in
            AskRow("\(d.title)\(d.milestone != nil ? " (\(d.project.title))" : ""): \(DeadlinePace.label(due: d.day, today: today))\(d.kind == .hard ? ", hard" : "")",
                   doc: SearchDoc(id: "j:\(d.project.id.uuidString)", kind: .project, title: d.project.title, day: d.day))
        }
        let hidden = list.count - rows.count
        return AskAnswer(lead: list.count == 1 ? "One thing is due \(when):" : "\(list.count) things are due \(when):", rows: Array(rows),
                         more: hidden > 0 ? AskMore(hidden, .vision) : nil, total: list.count)
    }

    private func birthdays() -> AskAnswer {
        let people = queries.people(today: today).filter { $0.birthday != nil }
        let soon = people.filter { today.days(until: $0.birthday!.next(onOrAfter: today)) <= 60 }
        guard !soon.isEmpty else { return AskAnswer(text: "No birthdays in the next two months.", citations: [], action: nil, facts: []) }
        let rows = soon.prefix(AskSummary.restShown).map { p in
            AskRow("\(p.name.withoutLeadingEmoji): \(Labels.day(p.birthday!.next(onOrAfter: today), today: today))",
                   doc: SearchDoc(id: "p:\(p.id.uuidString)", kind: .person, title: p.name))
        }
        let hidden = soon.count - rows.count
        return AskAnswer(lead: soon.count == 1 ? "One birthday in the next two months:" : "\(soon.count) birthdays in the next two months:",
                         rows: Array(rows), more: hidden > 0 ? AskMore(hidden, .people) : nil, total: soon.count)
    }

    private func inbox() -> AskAnswer {
        // Settings › What Ask may read: with Notes off, Inbox notes stay out too.
        let items = queries.inbox().filter { readsNotes || $0.kind != .note }
        guard !items.isEmpty else { return AskAnswer(text: "Your Inbox is empty.", citations: [], action: nil, facts: []) }
        let s = AskSummary.rows(items.map { AskThing(title: $0.title, minute: nil, doc: doc(entry: $0)) }, place: .inbox)
        return AskAnswer(lead: "\(items.count) waiting in Inbox:", rows: s.rows,
                         more: s.hidden > 0 ? AskMore(s.hidden, .inbox) : nil, total: items.count)
    }

    private func habits() -> AskAnswer {
        habits(queries.habits().filter { !$0.isPaused })
    }

    /// The ones still to do today first, then done, then those not due today.
    func habits(_ habits: [Habit]) -> AskAnswer {
        guard !habits.isEmpty else { return AskAnswer(text: "You have no habits yet.", citations: [], action: nil, facts: []) }
        // Only habits due today are "done today" or "not yet today", as on Today; the rest
        // show just their streak.
        let due = Set(queries.habitsDue(on: today).map(\.id))
        var lines: [(rank: Int, row: AskRow)] = []
        for h in habits {
            let s = queries.stats(for: h, today: today, weekStart: weekStart)
            let streakWords = s.streak > 0 ? "\(s.streak)-\(s.streakUnit == .day ? "day" : "week") streak" : nil
            let isDue = due.contains(h.id)
            let words = isDue ? "\(s.isDoneToday ? "done today" : "not yet today")\(streakWords.map { ", \($0)" } ?? "")" : streakWords ?? "not due today"
            lines.append((isDue ? (s.isDoneToday ? 1 : 0) : 2,
                          AskRow("\(h.title): \(words)", doc: SearchDoc(id: "h:\(h.id.uuidString)", kind: .habit, title: h.title))))
        }
        let sorted = (0...2).flatMap { r in lines.filter { $0.rank == r }.map(\.row) }
        if sorted.count == 1 {
            return AskAnswer(text: sorted[0].text + ".", citations: sorted.compactMap(\.doc), action: nil, facts: [sorted[0].text])
        }
        let done = lines.filter { $0.rank == 1 }.count, today = lines.filter { $0.rank < 2 }.count
        let hidden = max(0, sorted.count - AskSummary.restShown)
        return AskAnswer(lead: today == 0 ? "None of your \(sorted.count) habits is due today:" : "\(done) of \(today) habits done today:",
                         rows: Array(sorted.prefix(AskSummary.restShown)),
                         more: hidden > 0 ? AskMore(hidden, .habits) : nil, total: sorted.count)
    }

    func project(_ p: Project) -> AskAnswer {
        let progress = queries.progress(of: p)
        // "Social club is 3 of 12 done, and must be done by March 31. Next up: visit three venues."
        // (build 13, 3.7: the deadline words everywhere are "Must be done by" and "Aim for").
        let name = p.title.emojiSpaced
        // The one measure, named (build 14, 5.18): "is at 2 of 4 milestones", "is at 3 of 12 tasks".
        var first = "\(name.prefix(1).uppercased() + name.dropFirst())" + (progress.words.map { " is at \($0)" } ?? " has nothing to count yet")
        if let due = p.deadline {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US")
            // The year whenever it isn't this one (5.20).
            f.dateFormat = due.year == today.year ? "MMMM d" : "MMMM d, yyyy"
            first += p.deadlineKind == .hard ? ", and must be done by \(f.string(from: due.date()))"
                                              : ", aiming for \(f.string(from: due.date()))"
        }
        var lines = [first]
        var cites = [SearchDoc(id: "j:\(p.id.uuidString)", kind: .project, title: p.title)]
        if let next = queries.nextTask(of: p, today: today) {
            lines.append("Next up: \(next.title)")
            cites.append(SearchDoc(id: "e:\(next.id.uuidString)", kind: .item, title: next.title, day: next.day))
        } else if let next = progress.nextStep {
            lines.append("Next up: \(next)")
        }
        var a = AskAnswer(text: lines.joined(separator: ". ") + ".", citations: cites, action: nil, facts: lines)
        let after = progress.total - progress.done - 1
        if after > 0 { a.more = AskMore(after, .project(p.id), label: "+\(after) more to do") }
        return a
    }

    func searchAnswer(_ question: String) -> AskAnswer {
        let stop: Set<String> = ["what", "whats", "what's", "when", "is", "my", "the", "a", "an", "about", "do", "i", "have", "any", "find", "show", "me", "where", "who", "did", "of", "for"]
        let words = question.lowercased().split(whereSeparator: { $0.isWhitespace || $0 == "?" }).map(String.init).filter { !stop.contains($0) }
        let hits = queries.search(words.joined(separator: " "), today: today, weekStart: weekStart)
            .filter { (readsNotes || $0.doc.kind != .note) && (readsPeople || $0.doc.kind != .person) }
        guard !hits.isEmpty else { return AskAnswer(text: "I couldn't find anything about that.", citations: [], action: nil, facts: []) }
        let top = hits.prefix(AskSummary.restShown).map(\.doc)
        let hidden = hits.count - top.count
        return AskAnswer(lead: hidden > 0 ? "\(hits.count) things match:" : "Here's what I found:", rows: top.map { AskRow($0.title, doc: $0) },
                         more: hidden > 0 ? AskMore(hidden, .search) : nil, total: hits.count)
    }

    // MARK: Changes

    private func actionAnswer(_ q: String, original: String) -> AskAnswer? {
        for prefix in ["remind me to ", "add "] where q.hasPrefix(prefix) {
            let text = String(original.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { return nil }
            // She asked for it: done at once (build 14, 5.61).
            var a = AskAnswer(text: ProposedAction.add(text: text).label(queries: queries, today: today), citations: [],
                              action: .add(text: text), facts: [])
            a.actsNow = true
            return a
        }
        for prefix in ["mark ", "i finished ", "i did ", "done with "] where q.hasPrefix(prefix) {
            let rest = q.dropFirst(prefix.count).replacingOccurrences(of: " done", with: "")
            // "I did gym" for a repeating task reads today's tick, not the series, and never
            // un-ticks: saying it again is answered, with nothing to confirm.
            switch findToMark(rest) {
            case .none: return nil
            case .alreadyDone(let e):
                return AskAnswer(text: "“\(e.title)” is already done today.", citations: [doc(entry: e)], action: nil,
                                 facts: [], alreadyDone: true)
            case .open(let e, let day):
                // Done at once when the words name it; asked first when it was a guess.
                var a = AskAnswer(text: "Mark this done?", citations: [doc(entry: e)], action: .markDone(entryID: e.id, on: day), facts: [])
                a.actsNow = Self.names(e, rest)
                return a
            }
        }
        for verb in ["move ", "push ", "reschedule "] where q.hasPrefix(verb) {
            let rest = String(q.dropFirst(verb.count))
            guard let toRange = rest.range(of: " to ", options: .backwards) else { return nil }
            let what = String(rest[..<toRange.lowerBound])
            let when = String(rest[toRange.upperBound...])
            guard let day = WhenParser.day(when, today: today), let (e, from) = findToMove(what) else { return nil }
            // A repeating item asks "Just this one" or "All future", as the editor does. One
            // the words name is moved at once; a guess is asked first.
            var a = AskAnswer(text: e.isRepeating ? "Move just this one, or every time from now on?" : "Move it?",
                              citations: [doc(entry: e)], action: .move(entryID: e.id, to: day, from: from), facts: [])
            a.actsNow = !e.isRepeating && Self.names(e, what)
            return a
        }
        return nil
    }

    /// True when the words are the thing's own name (case and spaces aside): Mira is sure what
    /// was meant, so she does it without asking.
    static func names(_ e: Entry, _ words: String) -> Bool {
        func plain(_ s: String) -> String {
            s.withoutLeadingEmoji.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
        let said = plain(words)
        return !said.isEmpty && plain(e.title) == said
    }

    enum MarkMatch { case none, open(Entry, LocalDay?), alreadyDone(Entry) }

    /// The item "I did …" names: an open one first; else one already done today, to say so.
    private func findToMark(_ text: String) -> MarkMatch {
        var done: Entry?
        for e in matchingEntries(text) {
            if e.isRepeating {
                guard RecurrenceEngine.occurs(e.repeatRule, start: e.day ?? today, on: today, weekStart: queries.weekStart) else { continue }
                if queries.isDone(e, on: today) { done = done ?? e } else { return .open(e, today) }
            } else if e.status == .open {
                return .open(e, nil)
            } else if e.status == .done, e.day == today {
                done = done ?? e
            }
        }
        return done.map(MarkMatch.alreadyDone) ?? .none
    }

    /// The item "move …" names, and for a repeating one the day to move: today's when it's
    /// still open, else its next open day.
    private func findToMove(_ text: String) -> (Entry, LocalDay?)? {
        for e in matchingEntries(text) {
            if e.isRepeating {
                if let d = nextOpenDay(of: e) { return (e, d) }
            } else if e.status == .open {
                return (e, nil)
            }
        }
        return nil
    }

    /// A repeating item's next day still to do: today's when it's open, else the next one.
    public func nextOpenDay(of e: Entry) -> LocalDay? {
        queries.nextOpenDay(of: e, from: today)
    }

    private func matchingEntries(_ text: String) -> [Entry] {
        queries.search(text, kinds: [.item], today: today, weekStart: weekStart).compactMap { h in
            if case .entry(let e)? = queries.target(of: h.doc) { return e }
            return nil
        }
    }

    /// Carries out a confirmed change and returns its Undo. A move of one day of a repeating
    /// item uses `scope`: just that day, or every time from now on. Something deleted since the
    /// answer throws `notFound`; something already done throws `alreadyDone`.
    public func apply(_ action: ProposedAction, scope: RepeatScope = .thisDayOnly, with commands: Commands) throws -> Undo {
        switch action {
        case .move(let id, let day, let from):
            guard let e = queries.entry(id: id.uuidString) else { throw DomainError.notFound }
            if e.isRepeating, let from {
                if scope == .thisDayOnly { return commands.move(e, to: .day(day), scope: .thisDayOnly, from: from) }
                // All future: the series moves on from the day she named, by the same number of days.
                return commands.move(e, to: .day((e.day ?? from).adding(days: from.days(until: day))))
            }
            return commands.move(e, to: .day(day))
        case .markDone(let id, let day):
            guard let e = queries.entry(id: id.uuidString) else { throw DomainError.notFound }
            return try commands.markDone(e, on: e.isRepeating ? (day ?? today) : nil)
        case .add(let text):
            return try add(text, with: commands).1
        }
    }

    /// Adds what the words say, read by the notebook's rules. Siri's "Add to Mira" uses this too.
    /// One rule for things said to Mira, as Parse files a line (build 14, 5.65): no day said,
    /// Anytime. A time with no day, or an event, still goes on today, since it needs a day.
    public func add(_ text: String, with commands: Commands) throws -> (Entry, Undo) {
        let people = (try? queries.context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        let p = RuleParser.parse(text, context: ParseContext(pageDay: today, people: people.map(\.name),
                                                             projects: queries.projects().map(\.title),
                                                             habits: queries.habits().map(\.title)))
        let kind: EntryKind = p.kind == .event ? .event : p.kind == .note ? .note : .task
        let day = kind == .note ? p.day : Self.saidDay(p, kind: kind, today: today)
        var d = EntryDraft(kind: kind, title: p.title.isEmpty ? text : p.title, body: p.detail ?? "", day: day,
                           startMinute: p.startMinute, durationMinutes: p.durationMinutes ?? (p.startMinute == nil ? nil : 60),
                           isAnytime: kind != .note && day == nil, repeatRule: p.repeatRule)
        d.project = queries.projects().first { $0.title == p.project }
        d.people = people.named(p.people)
        return try commands.add(d)
    }

    /// The day a thing said to Mira goes on: the day said; else today for an event or a time;
    /// else none (Anytime).
    static func saidDay(_ p: ParsedLine, kind: EntryKind, today: LocalDay) -> LocalDay? {
        if let d = p.day { return d }
        if kind == .event || p.startMinute != nil { return CaptureDefaults.day(for: p, capturedOn: today) }
        return nil
    }

    // MARK: Citations

    private func doc(_ item: DayItem) -> SearchDoc {
        SearchDoc(id: "e:\(item.entry.id.uuidString)", kind: .item, title: item.title, day: item.day)
    }

    func doc(entry e: Entry) -> SearchDoc {
        SearchDoc(id: "e:\(e.id.uuidString)", kind: e.kind == .note ? .note : .item, title: e.title, day: e.day)
    }
}

extension String {
    /// "Tomorrow" reads as "tomorrow" mid-sentence; dates stay as they are.
    public var lowercasedFirstIfRelative: String {
        ["Today", "Tomorrow", "Yesterday"].contains(self) ? lowercased() : self
    }
}

/// Who words an answer: her Claude key when it's on, else the on-device model, else the rules'
/// own text (nil). Claude sees only the facts the rules found, already filtered by Settings ›
/// What Ask may read; a reply with a number that isn't Mira's own is thrown away. Changes are
/// never worded here: they stay confirm cards.
@MainActor
public enum AskWording {
    public static func text(for answer: AskAnswer, question: String, cloud: (any CloudHelper)?,
                            onDevice: @Sendable (String, [String]) async -> String?) async -> String? {
        guard answer.action == nil, !answer.alreadyDone, !answer.facts.isEmpty else { return nil }
        if let cloud, let worded = await cloud.answer(question: question, facts: answer.facts) { return worded }
        return await onDevice(question, answer.facts)
    }
}

/// The sentences for Mira noticed and Plan my day. Mira's own words stay unless her Claude key
/// is on and its sentence keeps every number from her data.
@MainActor
public enum CloudSentence {
    public static func noticed(_ text: String, cloud: (any CloudHelper)?) async -> String? {
        guard let cloud else { return nil }
        return await cloud.sentence(task: "Reword this observation about the user's own week as one gentle sentence.", facts: [text])
    }

    public static func planMyDay(open: Int, room: Int, first: [String], cloud: (any CloudHelper)?) async -> String? {
        guard let cloud else { return nil }
        let facts = ["Today has \(open) open things and room for about \(room)."] + first.enumerated().map { "Do first \($0.offset + 1): \($0.element)" }
        return await cloud.sentence(task: "Write one sentence that says today is too full and suggests starting with the first thing.", facts: facts)
    }
}
