import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Array where Element == Person {
    /// The people with these names, one per name, in the order given.
    public func named(_ names: [String]) -> [Person] {
        var seen = Set<String>()
        return names.compactMap { n in
            let key = n.lowercased()
            guard !seen.contains(key), let p = first(where: { $0.name.lowercased() == key }) else { return nil }
            seen.insert(key)
            return p
        }
    }
}

extension Queries {
    /// People with the next birthday first; people without one after, A to Z.
    public func people(today: LocalDay) -> [Person] {
        let all = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        return all.sorted { a, b in
            switch (a.birthday?.next(onOrAfter: today), b.birthday?.next(onOrAfter: today)) {
            case let (x?, y?) where x != y: return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.name.withoutLeadingEmoji.localizedStandardCompare(b.name.withoutLeadingEmoji) == .orderedAscending
            }
        }
    }

    /// The live people with these names, one per name (two "Sam"s after a sync merge tag once).
    public func people(named names: [String]) -> [Person] {
        guard !names.isEmpty else { return [] }
        let all = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil },
                                                              sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        return all.named(names)
    }

    /// Something in Anytime that names her, as a whole word: a gift idea for her birthday card.
    public func giftIdea(for person: Person) -> Entry? {
        anytime().first { NameMatch.mentions($0.title, name: person.name) }
    }

    public func collections() -> [LibraryCollection] {
        (try? context.fetch(FetchDescriptor<LibraryCollection>(
            predicate: #Predicate { $0.deletedAt == nil }, sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
    }

    /// One collection item, as a tracker or a link names it. A thing in a deleted collection is
    /// gone too: its trackers fall back on their own copy.
    public func collectionItem(id: UUID) -> CollectionItem? {
        guard let i = (try? context.fetch(FetchDescriptor<CollectionItem>(predicate: #Predicate { $0.id == id && $0.deletedAt == nil })))?.first,
              i.collection?.deletedAt == nil else { return nil }
        return i
    }

    /// The live trackers following something in this collection, so deleting it can ask.
    public func trackers(following collection: LibraryCollection) -> [Tracker] {
        let ids = Set((collection.items ?? []).filter { $0.deletedAt == nil }.map(\.id))
        return trackers().filter { $0.itemID.map(ids.contains) ?? false }
    }

    /// A tracker's running total over every day up to and including `day` (pages read, episodes watched).
    public func runningTotal(of tracker: Tracker, through day: LocalDay) -> Double {
        (tracker.logs ?? []).filter { $0.deletedAt == nil && $0.dayISO <= day.iso }.reduce(0) { $0 + $1.value }
    }

    /// The number a typed number tracker shows, the same on Today, the widget and the Watch:
    /// a goal or running total counts from where it started ("1,250 of 3,000"); anything else
    /// is the day's own total.
    public func shownValue(of tracker: Tracker, on day: LocalDay) -> Double {
        let c = tracker.config
        if c.resolvedMode == .number, c.resolvedFrom == .typed, (c.number ?? .total) == .goal || (c.number ?? .total) == .total {
            return (c.start ?? 0) + runningTotal(of: tracker, through: day)
        }
        return tracker.total(on: day)
    }

    /// A yes/no tracker's answer for the day: the latest one counts, as on Today's Yes and No
    /// buttons (1 yes, 0 no), and nil when she hasn't answered. The widget and its button read
    /// this, never the day's sum, so "Yes" then "No" reads as No everywhere.
    public func answer(_ tracker: Tracker, on day: LocalDay) -> Double? {
        tracker.latest(on: day)?.value
    }

    /// A collection's items, optionally only those with one tag, newest first.
    public func items(in collection: LibraryCollection, tag: String? = nil) -> [CollectionItem] {
        (collection.items ?? [])
            .filter { $0.deletedAt == nil && (tag == nil || $0.tags.contains(tag!)) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    /// Search inside one collection: title, creator or note contains the words, case and accents
    /// ignored, newest first, at most `limit`. The store does the text match, so a collection of
    /// thousands answers as fast as one of ten. `total` is how many matched before the limit.
    public func searchItems(in collection: LibraryCollection, matching text: String, tag: String? = nil,
                            limit: Int = 200) -> (items: [CollectionItem], total: Int) {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else {
            let all = items(in: collection, tag: tag)
            return (Array(all.prefix(limit)), all.count)
        }
        let cid = collection.id
        var d = FetchDescriptor<CollectionItem>(
            predicate: #Predicate { item in
                item.deletedAt == nil && item.collection?.id == cid
                    && (item.title.localizedStandardContains(q)
                        || (item.creator.flatMap { $0.localizedStandardContains(q) } ?? false)
                        || item.note.localizedStandardContains(q))
            },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        // Tags live in a list the store can't look inside, so that filter runs after the fetch.
        if tag == nil {
            let total = (try? context.fetchCount(d)) ?? 0
            d.fetchLimit = limit
            return ((try? context.fetch(d)) ?? [], total)
        }
        let hits = ((try? context.fetch(d)) ?? []).filter { $0.tags.contains(tag!) }
        return (Array(hits.prefix(limit)), hits.count)
    }

    /// How many of a collection's things have each of its tags, for the filter row.
    public func tagCounts(in collection: LibraryCollection) -> [String: Int] {
        var out: [String: Int] = [:]
        for item in collection.items ?? [] where item.deletedAt == nil {
            for t in item.tags { out[t, default: 0] += 1 }
        }
        return out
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
        // Undoing an add takes it away for good: a tracker that never was isn't kept in Trash.
        return (t, Undo("Added \(t.name)") { [self] in
            self.context.delete(t)
            self.commitLibrary()
        })
    }

    /// Deletes a tracker: it goes to Trash with its history, and Put back or Trash brings it back
    /// whole (build 13, spec 1.8). "Delete tracker" everywhere.
    public func remove(_ tracker: Tracker) -> Undo {
        tracker.deletedAt = Date()
        commitLibrary()
        return Undo("\(tracker.name.capitalizedFirst) deleted · in Trash") { [self] in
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
        return Undo(pinned ? "Pinned to the top of Notes" : "Unpinned") { [self] in
            note.isPinned = !pinned
            commitLibrary()
        }
    }

    /// Renames a topic on every note that has it.
    public func renameTopic(_ old: String, to new: String) throws -> Undo {
        let t = new.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        guard t != old else { throw DomainError.notFound }   // nothing to change, nothing to say
        let notes = Queries(context).notes().filter { $0.topic == old }
        for n in notes { n.topic = t }
        commitLibrary()
        return Undo("Renamed to \(t)") { [self] in
            for n in notes { n.topic = old }
            commitLibrary()
        }
    }

    /// Files a note under a topic (nil for none).
    public func setTopic(_ note: Entry, _ topic: String?) -> Undo {
        let was = note.topic
        let t = topic?.trimmingCharacters(in: .whitespacesAndNewlines)
        note.topic = (t?.isEmpty ?? true) ? nil : t
        note.updatedAt = .now
        commitLibrary()
        return Undo(note.topic.map { "Moved to \($0)" } ?? "No topic") { [self] in
            note.topic = was
            commitLibrary()
        }
    }

    /// Where a deleted topic's notes go: the first other topic, or none.
    public func topicAfterDeleting(_ topic: String) -> String? {
        Array(Set(Queries(context).notes().compactMap(\.topic))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }.first { $0 != topic }
    }

    /// Deletes a topic. Its notes are kept and move to the next topic, or to none.
    public func deleteTopic(_ topic: String) throws -> Undo {
        let notes = Queries(context).notes().filter { $0.topic == topic }
        guard !notes.isEmpty else { throw DomainError.notFound }
        let to = topicAfterDeleting(topic)
        for n in notes { n.topic = to }
        commitLibrary()
        return Undo(DeletedToast.words(topic, inTrash: false)) { [self] in
            for n in notes { n.topic = topic }
            commitLibrary()
        }
    }

    // MARK: People

    public func addPerson(name: String, birthday: MonthDay? = nil, about: String = "") throws -> (Person, Undo) {
        let last = lastPersonOrder()
        let p = try makePerson(name: name, birthday: birthday, about: about)
        // Someone she adds goes last in her order. Imports keep 0, so they read A to Z as before.
        p.sortOrder = last
        commitLibrary()
        return (p, Undo("\(p.name.withoutLeadingEmoji) added") { [self] in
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
        // The links stay, so Restore brings her back on everything; while she's in Trash,
        // Entry.livePeople leaves her out everywhere.
        person.deletedAt = Date()
        commitLibrary()
        return Undo(DeletedToast.words(person.name.withoutLeadingEmoji)) { [self] in
            person.deletedAt = nil
            commitLibrary()
        }
    }

    // MARK: Collections

    /// Adds a collection. With no tags it starts with a small set for its type; with no smart
    /// tags given, Mira guesses them from the tag names.
    public func addCollection(title: String, style: CollectionStyle, tags: [String]? = nil,
                              smart: (start: String?, finish: String?)? = nil) throws -> (LibraryCollection, Undo) {
        let c = try makeCollection(title: title, style: style, tags: tags, smart: smart)
        commitLibrary()
        return (c, Undo("\(c.title) created") { [self] in
            context.delete(c)
            commitLibrary()
        })
    }

    func setUpTags(_ c: LibraryCollection, _ tags: [String]?, _ smart: (start: String?, finish: String?)?) {
        let clean = Self.cleanTags(tags ?? [])
        c.tags = tags == nil ? CollectionTags.starter(for: c.itemType) : clean
        c.startTag = smart.map { $0.start } ?? CollectionTags.guessStart(c.tags)
        c.finishTag = smart.map { $0.finish } ?? CollectionTags.guessFinish(c.tags)
    }

    static func cleanTags(_ tags: [String]) -> [String] {
        var out: [String] = []
        // "#horror" is the tag "horror": a leading # is how people write tags, not part of the name.
        let trimmed = tags.map { t -> String in
            var t = t.trimmingCharacters(in: .whitespacesAndNewlines)
            while t.hasPrefix("#") { t.removeFirst() }
            return t.trimmingCharacters(in: .whitespaces)
        }
        for t in trimmed where !t.isEmpty
            && !out.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) { out.append(t) }
        return out
    }

    /// Saves a collection's name, look and tags. `renamed` maps old tag names to new ones and
    /// renames them on every item; a tag taken out comes off every item. Undo puts it all back.
    public func update(_ collection: LibraryCollection, title: String, style: CollectionStyle, tags: [String],
                       startTag: String?, finishTag: String?, renamed: [String: String] = [:],
                       lookup: (source: CollectionSource, type: ItemType)? = nil) throws -> Undo {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let clean = Self.cleanTags(tags)
        let before = (collection.title, collection.style, collection.tags, collection.startTag, collection.finishTag)
        let items = collection.items ?? []
        let itemTags = items.map(\.tags)
        let lookupBefore = (collection.sourceRaw, collection.itemTypeRaw)
        if let lookup {
            collection.source = lookup.source
            collection.itemType = lookup.type
        }
        collection.title = t
        collection.style = style
        collection.tags = clean
        collection.startTag = startTag.flatMap { clean.contains($0) ? $0 : nil }
        collection.finishTag = finishTag.flatMap { clean.contains($0) ? $0 : nil }
        let removed = Set(before.2).subtracting(clean).subtracting(renamed.keys)
        for item in items {
            var out: [String] = []
            for tag in item.tags {
                let now = renamed[tag] ?? tag
                if removed.contains(tag) || out.contains(now) { continue }
                out.append(now)
            }
            if out != item.tags { item.tags = out }
        }
        commitLibrary()
        return Undo("Collection saved") { [self] in
            collection.title = before.0
            collection.style = before.1
            collection.tags = before.2
            collection.startTag = before.3
            collection.finishTag = before.4
            collection.sourceRaw = lookupBefore.0
            collection.itemTypeRaw = lookupBefore.1
            for (item, tags) in zip(items, itemTags) { item.tags = tags }
            commitLibrary()
        }
    }

    /// Deletes a collection to Trash. Its trackers first take their own copy of what they follow
    /// (title, cover, where she is), so they never break; with `alsoTrackers` they go to Trash
    /// too. Undo brings back the collection and the trackers.
    public func delete(_ collection: LibraryCollection, alsoTrackers: Bool = false, today: LocalDay? = nil) -> Undo {
        let day = today ?? self.today()
        let trackers = Queries(context).trackers(following: collection)
        let before = trackers.map { ($0, $0.configData, $0.deletedAt) }
        for t in trackers { refreshCopy(t, through: day) }
        let now = Date()
        if alsoTrackers { for t in trackers { t.deletedAt = now } }
        collection.deletedAt = now
        commitLibrary()
        let message = alsoTrackers && !trackers.isEmpty
            ? DeletedToast.words(collection.title, with: "its " + DeletedToast.count(trackers.count, "tracker", "trackers"))
            : DeletedToast.words(collection.title)
        return Undo(message) { [self] in
            collection.deletedAt = nil
            for (t, data, deleted) in before { t.configData = data; t.deletedAt = deleted }
            commitLibrary()
        }
    }

    public func addItem(_ title: String, creator: String? = nil, to collection: LibraryCollection,
                        tags: [String] = [], coverRef: String? = nil) throws -> (CollectionItem, Undo) {
        let item = try makeItem(title, creator: creator, to: collection, tags: tags, coverRef: coverRef)
        // A thing she adds goes last in her order. Imports keep 0, so they read newest first as before.
        item.sortOrder = Self.lastItemOrder(in: collection, besides: item)
        commitLibrary()
        return (item, Undo("Added to \(collection.title)") { [self] in
            context.delete(item)
            commitLibrary()
        })
    }

    /// Sets an item's tags. Getting the finish tag records the day it was finished, the start
    /// tag the day it was started; losing the finish tag clears that day. A tag the collection
    /// doesn't have yet is added to it.
    public func setTags(_ item: CollectionItem, _ tags: [String], label: String? = nil) -> Undo {
        let before = (item.tags, item.startedAt, item.finishedAt, item.collection?.tags)
        let clean = Self.cleanTags(tags)
        item.tags = clean
        if let col = item.collection {
            let missing = clean.filter { !col.tags.contains($0) }
            if !missing.isEmpty { col.tags += missing }
        }
        if item.isDone { item.finishedAt = item.finishedAt ?? Date() } else { item.finishedAt = nil }
        if item.isStarted, item.startedAt == nil { item.startedAt = Date() }
        commitLibrary()
        let added = clean.filter { !before.0.contains($0) }
        let words = label ?? (added.count == 1 ? "Tagged \(added[0])" : "Tags saved")
        return Undo(words) { [self] in
            item.tags = before.0
            item.startedAt = before.1
            item.finishedAt = before.2
            if let t = before.3 { item.collection?.tags = t }
            commitLibrary()
        }
    }

    /// Rates an item at once from its sheet; the same star again clears it.
    public func setRating(_ item: CollectionItem, _ rating: Int?) -> Undo {
        let was = item.rating
        item.rating = rating.map { min(5, max(1, $0)) }
        commitLibrary()
        return Undo(item.rating.map { "Rated \($0) of 5" } ?? "Rating cleared") { [self] in
            item.rating = was
            commitLibrary()
        }
    }

    /// The item's note, saved as she types.
    public func setNote(_ item: CollectionItem, _ note: String) -> Undo {
        let was = item.note
        item.note = note
        commitLibrary()
        return Undo("Note saved") { [self] in
            item.note = was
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
            if let col = c.collection, col.id != item.collection?.id { item.collection = col }
            // Its tags join the collection's list, so they show as filters there.
            if let col = item.collection {
                let missing = Self.cleanTags(item.tags).filter { !col.tags.contains($0) }
                if !missing.isEmpty { col.tags += missing }
            }
        }
        var c = change
        c.title = t
        c.tags = Self.cleanTags(c.tags)
        let tagsBefore = (change.collection ?? item.collection)?.tags
        let target = change.collection ?? item.collection
        let dates = (item.startedAt, item.finishedAt)
        let moved = change.collection.map { $0.id != item.collection?.id } ?? false
        apply(c)
        // Tags chosen in the sheet count like tags set anywhere else: the finish tag records the
        // day it was finished, the start tag the day it was started.
        if item.isDone { item.finishedAt = item.finishedAt ?? Date() } else { item.finishedAt = nil }
        if item.isStarted, item.startedAt == nil { item.startedAt = Date() }
        commitLibrary()
        var onlyMoved = before
        onlyMoved.collection = c.collection
        let words = moved && onlyMoved.title == t && onlyMoved.creator == c.creator && onlyMoved.rating == c.rating
            && Self.cleanTags(onlyMoved.tags) == c.tags && onlyMoved.note == c.note
            ? "Moved to \(target?.title ?? "")" : "Saved"
        return Undo(words) { [self] in
            if let tagsBefore { target?.tags = tagsBefore }
            apply(before)
            item.startedAt = dates.0
            item.finishedAt = dates.1
            commitLibrary()
        }
    }

    public func remove(_ item: CollectionItem) -> Undo {
        item.deletedAt = Date()
        commitLibrary()
        return Undo(item.collection.map { "Removed from \($0.title) · in Trash" } ?? "Removed · in Trash") { [self] in
            item.deletedAt = nil
            commitLibrary()
        }
    }
}
