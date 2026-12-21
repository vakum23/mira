import Foundation
import SwiftData
import MiraCore
import MiraModel

/// A search result with the thing it points at, so a tap can open it.
public enum SearchTarget {
    case entry(Entry)
    case person(Person)
    case collection(LibraryCollection)
    case item(CollectionItem)
    case project(Project)
    case habit(Habit)
    /// A handwritten line, on its page.
    case page(Page, line: String)
    /// A day, in Calendar.
    case day(LocalDay)
}

extension Queries {
    /// Everything searchable, as plain docs. Things let go, deleted, or in a deleted collection
    /// stay out, by the same rules as the lists (`items(on:)`).
    public func searchDocs(today: LocalDay = .today()) -> [SearchDoc] {
        var docs: [SearchDoc] = []
        let letGo = EntryStatus.letGo.rawValue
        let entries = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.deletedAt == nil && $0.statusRaw != letGo }))) ?? []
        for e in entries {
            // A repeating thing is shown on when it's next due, not the day it started.
            let day = SearchWords.shownDay(e, today: today)
            docs.append(SearchDoc(id: "e:\(e.id.uuidString)", kind: e.kind == .note ? .note : .item,
                                  title: e.title, body: [e.body, e.topic ?? "", e.project?.title ?? ""].joined(separator: " "),
                                  day: day, sub: SearchWords.sub(entry: e, day: day), isEvent: e.kind == .event))
        }
        for h in habits() {
            docs.append(SearchDoc(id: "h:\(h.id.uuidString)", kind: .habit, title: h.title,
                                  sub: "habit · \(h.isPaused ? "paused" : h.rhythm.label(unit: h.unit))"))
        }
        for p in (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [] {
            var sub = p.about
            if let b = p.birthday { sub = (sub.isEmpty ? "" : sub + " · ") + "birthday \(Labels.shortMonthName(b.month)) \(b.day)" }
            docs.append(SearchDoc(id: "p:\(p.id.uuidString)", kind: .person, title: p.name, body: p.about, sub: sub.isEmpty ? "person" : sub))
        }
        for c in collections() {
            docs.append(SearchDoc(id: "c:\(c.id.uuidString)", kind: .collection, title: c.title, sub: "collection"))
            for i in items(in: c) {
                docs.append(SearchDoc(id: "i:\(i.id.uuidString)", kind: .collection, title: i.title,
                                      body: [i.creator ?? "", i.note, i.tags.joined(separator: " "), c.title].joined(separator: " "),
                                      sub: ["in \(c.title)", i.creator].compactMap { $0 }.joined(separator: " · ")))
            }
        }
        for p in projects() {
            let pr = progress(of: p)
            let due = p.deadline.map { " · \(Labels.shortMonthName($0.month)) \($0.day)" } ?? ""
            docs.append(SearchDoc(id: "j:\(p.id.uuidString)", kind: .project, title: p.title, body: p.why, day: p.deadline,
                                  sub: "project · \(pr.done) of \(pr.total) done\(due)"))
        }
        // Handwriting: every line on her pages, matched by the same rule as everything else.
        for page in pages() {
            let day = LocalDay(iso: page.dayISO)
            for line in page.shownLines where !line.text.trimmingCharacters(in: .whitespaces).isEmpty {
                let became = line.entry.map { SearchWords.kindWord($0) } ?? ""
                docs.append(SearchDoc(id: "l:\(page.id.uuidString)#\(line.order)", kind: .handwriting, title: line.text,
                                      day: day, sub: became))
            }
        }
        return docs
    }

    /// Finds what a search doc points at. Something deleted since (an older Ask answer, a stale
    /// row) is gone: nil.
    public func target(of doc: SearchDoc) -> SearchTarget? {
        let parts = doc.id.split(separator: ":", maxSplits: 1)
        guard parts.count == 2 else { return nil }
        if parts[0] == "l" {
            let bits = parts[1].split(separator: "#")
            guard let uuid = UUID(uuidString: String(bits[0])), let p = page(id: uuid), p.deletedAt == nil else { return nil }
            return .page(p, line: doc.title)
        }
        // Dates: a day itself, or a project's deadline (the project's id, then the milestone's).
        if parts[0] == "d" { return LocalDay(iso: String(parts[1])).map(SearchTarget.day) }
        let ref = parts[0] == "x" ? parts[1].prefix { $0 != "#" } : parts[1]
        guard let uuid = UUID(uuidString: String(ref)) else { return nil }
        switch parts[0] {
        case "e":
            return (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.id == uuid && $0.deletedAt == nil })).first).map(SearchTarget.entry)
        case "n":
            return trackers().first { $0.id == uuid }.flatMap { $0.config.day ?? $0.targetDay }.map(SearchTarget.day)
        case "p", "b":
            return (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.id == uuid && $0.deletedAt == nil })).first).map(SearchTarget.person)
        case "c":
            return (try? context.fetch(FetchDescriptor<LibraryCollection>(predicate: #Predicate { $0.id == uuid && $0.deletedAt == nil })).first).map(SearchTarget.collection)
        case "i":
            guard let i = collectionItem(id: uuid), i.collection?.deletedAt == nil else { return nil }
            return .item(i)
        case "j", "x":
            return (try? context.fetch(FetchDescriptor<Project>(predicate: #Predicate { $0.id == uuid && $0.deletedAt == nil })).first).map(SearchTarget.project)
        case "h":
            return (try? context.fetch(FetchDescriptor<Habit>(predicate: #Predicate { $0.id == uuid && $0.deletedAt == nil })).first).map(SearchTarget.habit)
        default:
            return nil
        }
    }

    public func search(_ text: String, kinds: Set<SearchKind> = Set(SearchKind.allCases), today: LocalDay,
                       weekStart: Weekday = .monday) -> [SearchHit] {
        Search.run(text, in: searchDocs(), kinds: kinds, today: today, weekStart: weekStart)
    }
}

/// The words under a search result or an Ask source card, the same in both (prototype `cite()`).
public enum SearchWords {
    /// "task", "event", "note", "habit".
    @MainActor
    public static func kindWord(_ e: Entry) -> String {
        switch e.kind {
        case .event: return "event"
        case .note: return "note"
        default: return "task"
        }
    }

    /// "task · social club · Dec 18", "note · Dec 16", "event · Dec 17".
    @MainActor
    public static func sub(entry e: Entry, day: LocalDay? = nil) -> String {
        var parts = [kindWord(e)]
        if let p = e.project?.title, e.kind != .note { parts.append(p) }
        if let d = day ?? e.day { parts.append("\(Labels.shortMonthName(d.month)) \(d.day)") }
        return parts.joined(separator: " · ")
    }

    /// The day a thing is shown on in results: a repeating one's next due day (today, if it's
    /// due today), anything else its own day.
    @MainActor
    public static func shownDay(_ e: Entry, today: LocalDay) -> LocalDay? {
        guard let start = e.day, e.isRepeating, start < today else { return e.day }
        if RecurrenceEngine.occurs(e.repeatRule, start: start, on: today) { return today }
        return RecurrenceEngine.next(e.repeatRule, start: start, after: today) ?? e.day
    }
}
