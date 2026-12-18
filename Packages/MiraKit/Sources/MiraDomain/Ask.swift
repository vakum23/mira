import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

/// A change Ask Mira offers to make. Nothing happens until the user confirms.
public enum ProposedAction: Equatable {
    case move(entryID: UUID, to: LocalDay)
    case markDone(entryID: UUID)
    case add(text: String)

    /// The words on the confirm button's card.
    @MainActor
    public func label(queries: Queries, today: LocalDay) -> String {
        switch self {
        case .move(let id, let day):
            return "Move “\(queries.entry(id: id.uuidString)?.title ?? "it")” to \(Labels.day(day, today: today).lowercasedFirstIfRelative)"
        case .markDone(let id):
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
        if q.contains("birthday") {
            return readsPeople ? birthdays()
                : AskAnswer(text: "I don’t read People. You can let me in Settings › AI.", citations: [], action: nil, facts: [])
        }
        if q.contains("inbox") { return inbox() }
        if q.contains("habit") || q.contains("streak") { return habits() }
        if q.contains("due") || q.contains("deadline") { return due() }
        if let a = projectAnswer(q) { return a }
        if q.contains("tomorrow") { return day(today.adding(days: 1), name: "tomorrow") }
        if q.contains("today") || q.contains("left") || q.contains("my day") || q.contains("on now") { return day(today, name: "today") }
        if q.contains("this week") || q.contains("week") { return week() }
        return searchAnswer(question)
    }

    // MARK: Questions

    private func day(_ d: LocalDay, name: String) -> AskAnswer {
        let items = queries.items(on: d).filter { $0.kind != .note && $0.status == .open }
        let upcoming = d == today ? items.filter { ($0.startMinute ?? 24 * 60) >= minute || $0.kind == .task } : items
        guard !upcoming.isEmpty else {
            return AskAnswer(text: d == today ? "Nothing left today." : "Nothing planned for \(name).", citations: [], action: nil, facts: [])
        }
        let lines = upcoming.prefix(8).map { i in
            i.startMinute.map { "\(Labels.time(minute: $0)): \(i.title)" } ?? i.title
        }
        let lead = upcoming.count == 1 ? "One thing \(name):" : "\(upcoming.count) things \(name):"
        return AskAnswer(text: ([lead] + lines.map { "• \($0)" }).joined(separator: "\n"),
                         citations: upcoming.prefix(8).map(doc), action: nil, facts: lines)
    }

    private func week() -> AskAnswer {
        let start = today.startOfWeek(weekStart)
        var lines: [String] = []
        var cites: [SearchDoc] = []
        for n in 0..<7 {
            let d = start.adding(days: n)
            guard d >= today else { continue }
            let items = queries.items(on: d).filter { $0.kind != .note && $0.status == .open }
            if items.isEmpty { continue }
            lines.append("\(Labels.day(d, today: today)): \(items.prefix(3).map(\.title).joined(separator: ", "))\(items.count > 3 ? " and \(items.count - 3) more" : "")")
            cites += items.prefix(3).map(doc)
        }
        guard !lines.isEmpty else { return AskAnswer(text: "The rest of the week is clear.", citations: [], action: nil, facts: []) }
        return AskAnswer(text: lines.map { "• \($0)" }.joined(separator: "\n"), citations: cites, action: nil, facts: lines)
    }

    private func due() -> AskAnswer {
        let list = queries.deadlines(in: today...today.adding(days: 60))
        guard !list.isEmpty else { return AskAnswer(text: "Nothing is due in the next two months.", citations: [], action: nil, facts: []) }
        let lines = list.prefix(6).map { d in
            "\(d.title)\(d.milestone != nil ? " (\(d.project.title))" : ""): \(DeadlinePace.label(due: d.day, today: today))\(d.kind == .hard ? ", hard" : "")"
        }
        let cites = list.prefix(6).map { SearchDoc(id: "j:\($0.project.id.uuidString)", kind: .project, title: $0.project.title, day: $0.day) }
        return AskAnswer(text: lines.map { "• \($0)" }.joined(separator: "\n"), citations: cites, action: nil, facts: lines)
    }

    private func birthdays() -> AskAnswer {
        let people = queries.people(today: today).filter { $0.birthday != nil }
        let soon = people.filter { today.days(until: $0.birthday!.next(onOrAfter: today)) <= 60 }
        guard !soon.isEmpty else { return AskAnswer(text: "No birthdays in the next two months.", citations: [], action: nil, facts: []) }
        let lines = soon.prefix(5).map { p in
            let next = p.birthday!.next(onOrAfter: today)
            return "\(p.name): \(Labels.day(next, today: today))"
        }
        let cites = soon.prefix(5).map { SearchDoc(id: "p:\($0.id.uuidString)", kind: .person, title: $0.name) }
        return AskAnswer(text: lines.map { "• \($0)" }.joined(separator: "\n"), citations: cites, action: nil, facts: lines)
    }

    private func inbox() -> AskAnswer {
        let items = queries.inbox()
        guard !items.isEmpty else { return AskAnswer(text: "Your Inbox is empty.", citations: [], action: nil, facts: []) }
        let lines = items.prefix(6).map(\.title)
        return AskAnswer(text: (["\(items.count) waiting in Inbox:"] + lines.map { "• \($0)" }).joined(separator: "\n"),
                         citations: items.prefix(6).map { doc(entry: $0) }, action: nil, facts: lines)
    }

    private func habits() -> AskAnswer {
        let habits = queries.habits().filter { !$0.isPaused }
        guard !habits.isEmpty else { return AskAnswer(text: "You have no habits yet.", citations: [], action: nil, facts: []) }
        let lines = habits.map { h -> String in
            let s = queries.stats(for: h, today: today, weekStart: weekStart)
            let streak = s.streak > 0 ? ", \(s.streak)-\(s.streakUnit == .day ? "day" : "week") streak" : ""
            return "\(h.title): \(s.isDoneToday ? "done today" : "not yet today")\(streak)"
        }
        return AskAnswer(text: lines.map { "• \($0)" }.joined(separator: "\n"), citations: [], action: nil, facts: lines)
    }

    private func projectAnswer(_ q: String) -> AskAnswer? {
        guard let p = queries.projects().first(where: { q.contains($0.title.lowercased()) }) else { return nil }
        let progress = queries.progress(of: p)
        // As the prototype: "Social club is 3 of 12 done, with a hard deadline of March 31.
        // Next up: visit three venues."
        var first = "\(p.title.prefix(1).uppercased() + p.title.dropFirst()) is \(progress.done) of \(progress.total) done"
        if let due = p.deadline {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US")
            f.dateFormat = "MMMM d"
            first += ", with a \(p.deadlineKind == .hard ? "hard" : "soft") deadline of \(f.string(from: due.date()))"
        }
        var lines = [first]
        var cites = [SearchDoc(id: "j:\(p.id.uuidString)", kind: .project, title: p.title)]
        if let next = queries.nextTask(of: p) {
            lines.append("Next up: \(next.title)")
            cites.append(SearchDoc(id: "e:\(next.id.uuidString)", kind: .item, title: next.title, day: next.day))
        } else if let next = progress.nextStep {
            lines.append("Next up: \(next)")
        }
        return AskAnswer(text: lines.joined(separator: ". ") + ".", citations: cites, action: nil, facts: lines)
    }

    private func searchAnswer(_ question: String) -> AskAnswer {
        let stop: Set<String> = ["what", "whats", "what's", "when", "is", "my", "the", "a", "an", "about", "do", "i", "have", "any", "find", "show", "me", "where", "who", "did", "of", "for"]
        let words = question.lowercased().split(whereSeparator: { $0.isWhitespace || $0 == "?" }).map(String.init).filter { !stop.contains($0) }
        let hits = queries.search(words.joined(separator: " "), today: today, weekStart: weekStart)
            .filter { (readsNotes || $0.doc.kind != .note) && (readsPeople || $0.doc.kind != .person) }
        guard !hits.isEmpty else { return AskAnswer(text: "I couldn't find anything about that.", citations: [], action: nil, facts: []) }
        let top = hits.prefix(5).map(\.doc)
        return AskAnswer(text: (["Here's what I found:"] + top.map { "• \($0.title)" }).joined(separator: "\n"),
                         citations: top, action: nil, facts: top.map(\.title))
    }

    // MARK: Changes

    private func actionAnswer(_ q: String, original: String) -> AskAnswer? {
        for prefix in ["remind me to ", "add "] where q.hasPrefix(prefix) {
            let text = String(original.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { return nil }
            return AskAnswer(text: "Want me to add this?", citations: [], action: .add(text: text), facts: [])
        }
        for prefix in ["mark ", "i finished ", "i did ", "done with "] where q.hasPrefix(prefix) {
            let rest = q.dropFirst(prefix.count).replacingOccurrences(of: " done", with: "")
            guard let e = findOpen(rest) else { return nil }
            return AskAnswer(text: "Mark this done?", citations: [doc(entry: e)], action: .markDone(entryID: e.id), facts: [])
        }
        for verb in ["move ", "push ", "reschedule "] where q.hasPrefix(verb) {
            let rest = String(q.dropFirst(verb.count))
            guard let toRange = rest.range(of: " to ", options: .backwards) else { return nil }
            let what = String(rest[..<toRange.lowerBound])
            let when = String(rest[toRange.upperBound...])
            guard let day = WhenParser.day(when, today: today), let e = findOpen(what) else { return nil }
            return AskAnswer(text: "Move it?", citations: [doc(entry: e)], action: .move(entryID: e.id, to: day), facts: [])
        }
        return nil
    }

    private func findOpen(_ text: String) -> Entry? {
        let hits = queries.search(text, kinds: [.item], today: today, weekStart: weekStart)
        for h in hits {
            if case .entry(let e)? = queries.target(of: h.doc), e.status == .open { return e }
        }
        return nil
    }

    /// Carries out a confirmed change and returns its Undo.
    public func apply(_ action: ProposedAction, with commands: Commands) throws -> Undo {
        switch action {
        case .move(let id, let day):
            guard let e = queries.entry(id: id.uuidString) else { throw DomainError.emptyTitle }
            return commands.move(e, to: .day(day))
        case .markDone(let id):
            guard let e = queries.entry(id: id.uuidString) else { throw DomainError.emptyTitle }
            return commands.toggleDone(e, on: e.isRepeating ? today : nil)
        case .add(let text):
            let people = (try? queries.context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
            let p = RuleParser.parse(text, context: ParseContext(pageDay: today, people: people.map(\.name),
                                                                 projects: queries.projects().map(\.title),
                                                                 habits: queries.habits().map(\.title)))
            var d = EntryDraft(kind: p.kind == .event ? .event : p.kind == .note ? .note : .task,
                               title: p.title.isEmpty ? text : p.title, body: p.detail ?? "", day: p.day ?? (p.isAnytime ? nil : today),
                               startMinute: p.startMinute, durationMinutes: p.durationMinutes ?? (p.startMinute == nil ? nil : 60),
                               isAnytime: p.isAnytime, repeatRule: p.repeatRule)
            d.project = queries.projects().first { $0.title == p.project }
            d.people = people.filter { p.people.contains($0.name) }
            return try commands.add(d).1
        }
    }

    // MARK: Citations

    private func doc(_ item: DayItem) -> SearchDoc {
        SearchDoc(id: "e:\(item.entry.id.uuidString)", kind: .item, title: item.title, day: item.day)
    }

    private func doc(entry e: Entry) -> SearchDoc {
        SearchDoc(id: "e:\(e.id.uuidString)", kind: e.kind == .note ? .note : .item, title: e.title, day: e.day)
    }
}

extension String {
    /// "Tomorrow" reads as "tomorrow" mid-sentence; dates stay as they are.
    public var lowercasedFirstIfRelative: String {
        ["Today", "Tomorrow", "Yesterday"].contains(self) ? lowercased() : self
    }
}
