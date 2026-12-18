import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Queries {
    /// Note topics in use, A to Z.
    public func noteTopics() -> [String] {
        Array(Set(notes().compactMap(\.topic).filter { !$0.isEmpty })).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// People with the next birthday first; people without one after, A to Z.
    public func people(today: LocalDay) -> [Person] {
        let all = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        return all.sorted { a, b in
            switch (a.birthday?.next(onOrAfter: today), b.birthday?.next(onOrAfter: today)) {
            case let (x?, y?) where x != y: return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
        }
    }

    public func collections() -> [LibraryCollection] {
        (try? context.fetch(FetchDescriptor<LibraryCollection>(
            predicate: #Predicate { $0.deletedAt == nil }, sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
    }

    /// One collection item, as a tracker or a link names it.
    public func collectionItem(id: UUID) -> CollectionItem? {
        (try? context.fetch(FetchDescriptor<CollectionItem>(predicate: #Predicate { $0.id == id && $0.deletedAt == nil })))?.first
    }

    /// A tracker's running total over every day up to and including `day` (pages read, episodes watched).
    public func runningTotal(of tracker: Tracker, through day: LocalDay) -> Double {
        (tracker.logs ?? []).filter { $0.deletedAt == nil && $0.dayISO <= day.iso }.reduce(0) { $0 + $1.value }
    }

    /// A collection's items, optionally with one status, newest first.
    public func items(in collection: LibraryCollection, status: String? = nil) -> [CollectionItem] {
        (collection.items ?? [])
            .filter { $0.deletedAt == nil && (status == nil || $0.status == status) }
            .sorted { $0.createdAt > $1.createdAt }
    }
}

extension Commands {
    /// Puts a tracker on Today, after the others.
    public func addTracker(_ kind: TrackerKind, name: String? = nil) -> (Tracker, Undo) {
        let defaults: [TrackerKind: (String, TrackerStyle, String?, Double?, Bool)] = [
            .mood: ("mood", .faces, nil, nil, false), .water: ("water", .count, "glasses", 8, false),
            .steps: ("steps", .number, "steps", 10_000, true), .sleep: ("sleep", .number, "hours", 8, true),
            .mindful: ("mindful", .number, "minutes", 10, true), .reading: ("reading", .number, "pages", 300, false),
            .watching: ("watching", .count, "episodes", 8, false), .countdown: ("countdown", .count, nil, nil, false),
            .custom: ("tracker", .count, nil, nil, false),
        ]
        let d = defaults[kind] ?? ("tracker", .count, nil, nil, false)
        let t = Tracker(kind: kind, name: name ?? d.0, style: d.1, unit: d.2, goal: d.3)
        t.readsHealth = d.4
        t.sortOrder = (Queries(context).trackers().map(\.sortOrder).max() ?? 0) + 1
        context.insert(t)
        commitLibrary()
        return (t, Undo("Added \(t.name)") { [self] in
            t.deletedAt = Date()
            self.commitLibrary()
        })
    }

    /// Takes a tracker off Today. Its history stays, so Undo brings it back whole.
    public func remove(_ tracker: Tracker) -> Undo {
        tracker.deletedAt = Date()
        commitLibrary()
        return Undo("Removed \(tracker.name)") { [self] in
            tracker.deletedAt = nil
            self.commitLibrary()
        }
    }

    private func commitLibrary() { try? context.save() }

    // MARK: Notes

    public func addNote(title: String, body: String = "", topic: String? = nil) throws -> (Entry, Undo) {
        try add(EntryDraft(kind: .note, title: title, body: body, topic: topic))
    }

    public func setPinned(_ note: Entry, _ pinned: Bool) -> Undo {
        note.isPinned = pinned
        commitLibrary()
        return Undo(pinned ? "Pinned" : "Unpinned") { [self] in
            note.isPinned = !pinned
            commitLibrary()
        }
    }

    /// Renames a topic on every note that has it.
    public func renameTopic(_ old: String, to new: String) throws -> Undo {
        let t = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let notes = Queries(context).notes().filter { $0.topic == old }
        for n in notes { n.topic = t }
        commitLibrary()
        return Undo("Topic renamed") { [self] in
            for n in notes { n.topic = old }
            commitLibrary()
        }
    }

    // MARK: People

    public func addPerson(name: String, birthday: MonthDay? = nil, about: String = "") throws -> (Person, Undo) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { throw DomainError.emptyTitle }
        let p = Person(name: n, about: about, birthday: birthday)
        context.insert(p)
        commitLibrary()
        return (p, Undo("Person added") { [self] in
            context.delete(p)
            commitLibrary()
        })
    }

    public func update(_ person: Person, name: String, birthday: MonthDay?, about: String) throws -> Undo {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { throw DomainError.emptyTitle }
        let before = (person.name, person.birthday, person.about)
        person.name = n
        person.birthday = birthday
        person.about = about
        commitLibrary()
        return Undo("Saved") { [self] in
            person.name = before.0
            person.birthday = before.1
            person.about = before.2
            commitLibrary()
        }
    }

    /// Deletes a person. Their entries stay; the tag goes, and Undo puts it back.
    public func delete(_ person: Person) -> Undo {
        let entries = person.entries ?? []
        person.deletedAt = Date()
        commitLibrary()
        return Undo("Person deleted") { [self] in
            person.deletedAt = nil
            person.entries = entries
            commitLibrary()
        }
    }

    // MARK: Collections

    public func addCollection(title: String, style: CollectionStyle, statuses: [String]? = nil) throws -> (LibraryCollection, Undo) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let clean = statuses?.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let c = LibraryCollection(title: t, style: style, statuses: clean?.isEmpty == false ? clean : nil)
        c.sortOrder = (Queries(context).collections().map(\.sortOrder).max() ?? 0) + 1
        context.insert(c)
        commitLibrary()
        return (c, Undo("Collection added") { [self] in
            context.delete(c)
            commitLibrary()
        })
    }

    public func update(_ collection: LibraryCollection, title: String, style: CollectionStyle, statuses: [String]) throws -> Undo {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let clean = statuses.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !t.isEmpty, !clean.isEmpty else { throw DomainError.emptyTitle }
        let before = (collection.title, collection.style, collection.statuses)
        collection.title = t
        collection.style = style
        collection.statuses = clean
        commitLibrary()
        return Undo("Saved") { [self] in
            collection.title = before.0
            collection.style = before.1
            collection.statuses = before.2
            commitLibrary()
        }
    }

    public func delete(_ collection: LibraryCollection) -> Undo {
        collection.deletedAt = Date()
        commitLibrary()
        return Undo("Collection deleted") { [self] in
            collection.deletedAt = nil
            commitLibrary()
        }
    }

    public func addItem(_ title: String, creator: String? = nil, to collection: LibraryCollection,
                        status: String? = nil, coverRef: String? = nil) throws -> (CollectionItem, Undo) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let item = CollectionItem(title: t, creator: creator, status: status ?? collection.statuses.first ?? "", collection: collection)
        item.coverRef = coverRef
        context.insert(item)
        commitLibrary()
        return (item, Undo("Added to \(collection.title)") { [self] in
            context.delete(item)
            commitLibrary()
        })
    }

    /// Changes an item's status. The last status counts as finished and records the date;
    /// moving off it clears the date.
    public func setStatus(_ item: CollectionItem, _ status: String) -> Undo {
        let before = (item.status, item.startedAt, item.finishedAt)
        let statuses = item.collection?.statuses ?? []
        item.status = status
        if status == statuses.last { item.finishedAt = item.finishedAt ?? Date() } else { item.finishedAt = nil }
        if statuses.count > 2, status == statuses[1], item.startedAt == nil { item.startedAt = Date() }
        commitLibrary()
        return Undo("Moved to \(status)") { [self] in
            item.status = before.0
            item.startedAt = before.1
            item.finishedAt = before.2
            commitLibrary()
        }
    }

    public struct ItemChange {
        public var title: String
        public var creator: String?
        public var rating: Int?
        public var tags: [String]
        public var note: String
        public var collection: LibraryCollection?
        public init(_ item: CollectionItem) {
            title = item.title
            creator = item.creator
            rating = item.rating
            tags = item.tags
            note = item.note
            collection = item.collection
        }
    }

    public func update(_ item: CollectionItem, _ change: ItemChange) throws -> Undo {
        let t = change.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let before = ItemChange(item)
        func apply(_ c: ItemChange) {
            item.title = c.title
            item.creator = c.creator
            item.rating = c.rating
            item.tags = c.tags
            item.note = c.note
            if let col = c.collection, col.id != item.collection?.id {
                item.collection = col
                if !col.statuses.contains(item.status) { item.status = col.statuses.first ?? item.status }
            }
        }
        var c = change
        c.title = t
        let statusBefore = item.status
        apply(c)
        commitLibrary()
        return Undo("Saved") { [self] in
            apply(before)
            item.status = statusBefore
            commitLibrary()
        }
    }

    public func remove(_ item: CollectionItem) -> Undo {
        item.deletedAt = Date()
        commitLibrary()
        return Undo("Removed") { [self] in
            item.deletedAt = nil
            commitLibrary()
        }
    }
}
