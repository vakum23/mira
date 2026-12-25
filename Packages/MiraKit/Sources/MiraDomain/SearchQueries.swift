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
    /// A list, opened at a line when the match was one of its lines.
    case list(MasterList, line: Int?)
    /// A routine, from its name or one of its steps.
    case routine(Routine)
    case tracker(Tracker)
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
                                  day: day, sub: SearchWords.sub(entry: e, day: day), isEvent: e.kind == .event,
                                  // Done as its row's tick reads it: a repeating task on the day shown.
                                  isDone: e.kind == .task && isDone(e, on: day ?? today)))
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
            // The one measure, named (5.18), and the year when it isn't this one (5.20).
            let sub = ["project", pr.words, p.deadline.map { DeadlineWords.date($0, today: .today()) }].compactMap { $0 }
            docs.append(SearchDoc(id: "j:\(p.id.uuidString)", kind: .project, title: p.title, body: p.why, day: p.deadline,
                                  sub: sub.joined(separator: " · ")))
        }
        // Lists, and every line on them, so a list opens at the line (build 13, spec 1.7).
        for l in masterLists() {
            docs.append(SearchDoc(id: "m:\(l.id.uuidString)", kind: .list, title: l.title,
                                  sub: ["list", linesLeft(in: l).words].filter { !$0.isEmpty }.joined(separator: " · ")))
            for (n, line) in l.lines.enumerated() where !line.trimmingCharacters(in: .whitespaces).isEmpty {
                // Found by its own words only, so a list's name brings the list, not every line on it (5.52).
                docs.append(SearchDoc(id: "m:\(l.id.uuidString)#\(n)", kind: .list, title: line,
                                      sub: "in \(l.title)\(l.isDone(line: n) ? " · ticked" : "")"))
            }
        }
        // Routines by name and by their steps; trackers by name.
        for r in routines() {
            let steps = r.steps
            docs.append(SearchDoc(id: "r:\(r.id.uuidString)", kind: .routine, title: r.title,
                                  sub: "routine · \(steps.count == 1 ? "1 step" : "\(steps.count) steps")"))
            for (n, step) in steps.enumerated() where !step.title.trimmingCharacters(in: .whitespaces).isEmpty {
                docs.append(SearchDoc(id: "r:\(r.id.uuidString)#\(n)", kind: .routine, title: step.title, body: r.title,
                                      sub: "step in \(r.title)"))
            }
        }
        for t in trackers() {
            docs.append(SearchDoc(id: "t:\(t.id.uuidString)", kind: .tracker, title: t.name.capitalizedFirst, sub: "tracker"))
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
        let ref = ["x", "m", "r"].contains(parts[0]) ? parts[1].prefix { $0 != "#" } : parts[1]
        let line = parts[1].split(separator: "#").dropFirst().first.flatMap { Int($0) }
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
        case "m":
            guard let l = masterList(id: uuid) else { return nil }
            // The line by its place; if the list changed since, by its words.
            guard let n = line else { return .list(l, line: nil) }
            if l.lines.indices.contains(n), l.lines[n] == doc.title { return .list(l, line: n) }
            return .list(l, line: l.lines.firstIndex(of: doc.title))
        case "r":
            return routines().first { $0.id == uuid }.map(SearchTarget.routine)
        case "t":
            return trackers().first { $0.id == uuid }.map(SearchTarget.tracker)
        default:
            return nil
        }
    }

    /// How many things in Trash a search's words match, by the same rule as search itself, so a
    /// search with no result can say "Look in Trash" when that's where it is (spec 3.2). Nil when
    /// Trash is empty: then there's nowhere to look.
    public func trashMatches(_ text: String, today: LocalDay = .today()) -> Int? {
        let trashed = trashAll()
        guard !trashed.isEmpty else { return nil }
        let docs = trashed.enumerated().map { SearchDoc(id: "trash:\($0.offset)", kind: .item, title: $0.element.title) }
        return Search.run(text, in: docs, today: today).count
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
