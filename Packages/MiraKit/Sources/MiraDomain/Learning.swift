import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

// MARK: - Queries

extension Queries {
    public func filingRules() -> [FilingRule] {
        (try? context.fetch(FetchDescriptor<FilingRule>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
    }

    /// What Mira did on her own lately, newest first, without the ones she took back.
    public func miraDid(since: Date = Date().addingTimeInterval(-7 * 86_400), limit: Int = 40) -> [MiraAction] {
        let carried = MiraAction.Kind.carried.rawValue
        let sorted = MiraAction.Kind.sorted.rawValue
        var d = FetchDescriptor<MiraAction>(predicate: #Predicate { $0.undoneAt == nil && $0.at >= since && $0.kindRaw != carried && $0.kindRaw != sorted },
                                            sortBy: [SortDescriptor(\.at, order: .reverse)])
        d.fetchLimit = limit
        return (try? context.fetch(d)) ?? []
    }

    /// The day an open task was carried from, when its last move brought it forward to the
    /// day it's on now: the "from yesterday" chip. Nil once it moves again or goes back.
    public func carriedFrom(_ entry: Entry) -> LocalDay? {
        guard let on = entry.dayISO else { return nil }
        let carried = MiraAction.Kind.carried.rawValue
        let id: UUID? = entry.id
        var d = FetchDescriptor<MiraAction>(predicate: #Predicate { $0.kindRaw == carried && $0.targetID == id && $0.undoneAt == nil },
                                            sortBy: [SortDescriptor(\.at, order: .reverse)])
        d.fetchLimit = 1
        guard let last = (try? context.fetch(d))?.first, let days = last.tagsBefore, days.count == 2, days[1] == on else { return nil }
        return LocalDay(iso: days[0])
    }

    /// The rule that fits a line best, if any does.
    public func rule(for line: String) -> FilingRule? {
        let words = LineWords.of(line)
        guard !words.isEmpty else { return nil }
        return filingRules()
            .map { ($0, LineWords.fit(rule: $0.wordSet, line: words)) }
            .filter { $0.1 > 0 }
            // The closest fit wins; between equals, the one with more words, then the newest.
            .max { a, b in (a.1, a.0.wordSet.count, a.0.updatedAt) < (b.1, b.0.wordSet.count, b.0.updatedAt) }?.0
    }
}

// MARK: - Learning and applying

extension Commands {
    /// Remembers a correction to a line Mira read: next time, lines with the same words file
    /// the same way. Returns nil when nothing about how it files changed.
    func learn(from before: EntryDraft, to after: EntryDraft, line: String) -> Undo? {
        let kindChanged = before.kind != after.kind
        let projectChanged = before.project?.id != after.project?.id
        let topicChanged = (before.topic ?? "") != (after.topic ?? "")
        guard kindChanged || projectChanged || topicChanged else { return nil }
        let words = LineWords.of(line)
        guard !words.isEmpty else { return nil }
        let key = LineWords.key(words)
        let existing = Queries(context).filingRules().first { $0.words == key }
        let rule = existing ?? FilingRule(words: key, example: line)
        if existing == nil { context.insert(rule) }
        let snapshot = (rule.kindRaw, rule.projectID, rule.topic, rule.example, rule.updatedAt)
        if kindChanged { rule.kindRaw = after.kind.rawValue }
        if projectChanged { rule.projectID = after.project?.id }
        if topicChanged { rule.topic = after.topic?.isEmpty == true ? nil : after.topic }
        rule.example = line
        rule.updatedAt = Date()
        try? context.save()
        return Undo("Learned") { [self] in
            if existing == nil {
                self.context.delete(rule)
            } else {
                (rule.kindRaw, rule.projectID, rule.topic, rule.example, rule.updatedAt) = snapshot
            }
            try? self.context.save()
        }
    }

    /// Files a line the way she corrected one like it before. Returns the rule used.
    func applyRule(to p: inout ParsedLine, projects: [Project]) -> FilingRule? {
        guard p.kind == .task || p.kind == .event || p.kind == .note,
              let rule = Queries(context).rule(for: p.source) else { return nil }
        Self.follow(rule, on: &p, projects: projects)
        rule.uses += 1
        return rule
    }

    /// Sets a line the way the rule says to file it.
    static func follow(_ rule: FilingRule, on p: inout ParsedLine, projects: [Project]) {
        if let raw = rule.kindRaw, let kind = EntryKind(rawValue: raw) {
            switch kind {
            case .event where p.startMinute != nil: p.kind = .event
            case .event: break   // an event needs a time; keep what the line said
            case .note: p.kind = .note
            default: p.kind = .task
            }
        }
        if let pid = rule.projectID, let project = projects.first(where: { $0.id == pid }) { p.project = project.title }
        if let topic = rule.topic { p.topic = topic }
        p.confidence = max(p.confidence, 0.9)
    }

    /// The rule behind a line she has already checked, when she left it as the rule had it. Her
    /// own changes win, so nothing about the line changes here.
    func creditRule(for p: ParsedLine, projects: [Project]) -> FilingRule? {
        guard p.kind == .task || p.kind == .event || p.kind == .note,
              let rule = Queries(context).rule(for: p.source) else { return nil }
        var ruled = p
        Self.follow(rule, on: &ruled, projects: projects)
        guard ruled.kind == p.kind, ruled.project == p.project, ruled.topic == p.topic else { return nil }
        rule.uses += 1
        return rule
    }

    /// Notes one thing Mira did, for the "Mira did" list.
    @discardableResult
    /// Something made outside the app (Siri, Shortcuts) goes in "Mira did", so it can be taken
    /// back there like a filing.
    public func recordAdded(_ entry: Entry, why: String) {
        // What and where, as the toast says it (build 14, 5.62).
        _ = record(.filed, what: AddedWords.message(for: entry, today: today()), why: why, target: entry.id)
        try? context.save()
    }

    func record(_ kind: MiraAction.Kind, what: String, why: String, target: UUID?) -> MiraAction {
        let a = MiraAction(kind, what: what, why: why, targetID: target)
        context.insert(a)
        return a
    }

    /// Why Mira filed a line the way she did, in her words.
    static func why(for p: ParsedLine, rule: FilingRule?, heading: String?, today: LocalDay) -> String {
        if let rule { return "Like “\(rule.example)” before" }
        if let heading { return "It was under “\(heading)” on the page" }
        if let d = p.day, p.startMinute != nil {
            return "You wrote \(Labels.dayInSentence(d, today: today)) and a time"
        }
        if let d = p.day { return "You wrote \(Labels.dayInSentence(d, today: today))" }
        if p.startMinute != nil { return "You wrote a time" }
        if p.repeatRule != nil { return "You wrote how often" }
        if p.project != nil { return "It names \(p.project!)" }
        if !p.people.isEmpty { return "It names \(p.people.joined(separator: " and "))" }
        return "It reads like a \(p.kind == .note ? "note" : p.kind == .event ? "plan" : "thing to do")"
    }

    /// Takes back one thing from "Mira did". Undo puts it back.
    public func takeBack(_ action: MiraAction) -> Undo {
        let now = Date()
        var revert: () -> Void = {}
        let id = action.targetID
        switch action.kind {
        case .filed:
            if let e = fetchOne(Entry.self, id) {
                let before = e.deletedAt
                let line = e.sourceLine
                let mark = line?.mark
                e.deletedAt = now
                line?.mark = ""
                revert = { e.deletedAt = before; line?.mark = mark ?? "" }
            }
        case .habit:
            if let h = fetchOne(Habit.self, id) {
                h.deletedAt = now
                revert = { h.deletedAt = nil }
            }
        case .logged:
            if let l = fetchOne(HabitLog.self, id) {
                l.deletedAt = now
                revert = { l.deletedAt = nil }
            } else if let l = fetchOne(TrackerLog.self, id) {
                l.deletedAt = now
                revert = { l.deletedAt = nil }
            }
        case .added:
            if let item = fetchOne(CollectionItem.self, id) {
                item.deletedAt = now
                revert = { item.deletedAt = nil }
            }
        case .moved:
            if let item = fetchOne(CollectionItem.self, id),
               let was = action.tagsBefore?.first.flatMap(UUID.init(uuidString:)),
               let before = Queries(context).collections().first(where: { $0.id == was }) {
                let now = item.collection
                item.collection = before
                revert = { item.collection = now }
            }
        case .carried, .sorted:
            // Not in "Mira did", so never taken back from there.
            break
        case .tagged:
            if let item = fetchOne(CollectionItem.self, id) {
                let after = (item.tags, item.startedAt, item.finishedAt)
                item.tags = action.tagsBefore ?? item.tags
                item.startedAt = action.startedBefore
                item.finishedAt = action.finishedBefore
                revert = { (item.tags, item.startedAt, item.finishedAt) = after }
            }
        }
        action.undoneAt = now
        try? context.save()
        return Undo("Took back · \(action.what)") { [self] in
            revert()
            action.undoneAt = nil
            try? self.context.save()
        }
    }

    private func fetchOne(_ type: Entry.Type, _ id: UUID?) -> Entry? {
        guard let id else { return nil }
        return (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.id == id })))?.first
    }
    private func fetchOne(_ type: Habit.Type, _ id: UUID?) -> Habit? {
        guard let id else { return nil }
        return (try? context.fetch(FetchDescriptor<Habit>(predicate: #Predicate { $0.id == id })))?.first
    }
    private func fetchOne(_ type: HabitLog.Type, _ id: UUID?) -> HabitLog? {
        guard let id else { return nil }
        return (try? context.fetch(FetchDescriptor<HabitLog>(predicate: #Predicate { $0.id == id })))?.first
    }
    private func fetchOne(_ type: TrackerLog.Type, _ id: UUID?) -> TrackerLog? {
        guard let id else { return nil }
        return (try? context.fetch(FetchDescriptor<TrackerLog>(predicate: #Predicate { $0.id == id })))?.first
    }
    private func fetchOne(_ type: CollectionItem.Type, _ id: UUID?) -> CollectionItem? {
        guard let id else { return nil }
        return (try? context.fetch(FetchDescriptor<CollectionItem>(predicate: #Predicate { $0.id == id })))?.first
    }
}
