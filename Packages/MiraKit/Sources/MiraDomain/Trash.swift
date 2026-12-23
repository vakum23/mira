import Foundation
import SwiftData
import MiraCore
import MiraModel

/// One thing in Trash: a task, event or note, or a whole page, project, collection, person or list
/// (audit, Dec 18: only the first three showed, so the rest had a few seconds of Undo and were
/// never purged).
@MainActor
public enum Trashed: @MainActor Identifiable {
    case entry(Entry), page(Page), project(Project), collection(LibraryCollection), person(Person), list(MasterList)
    case routine(Routine), milestone(Milestone)
    /// One thing taken out of a collection (library review, architect #4).
    case item(CollectionItem)
    /// Dec 21: habits and areas can be deleted too.
    case habit(Habit), area(Area)
    /// Build 13 (spec 1.8): a tracker deleted from Today, with its history.
    case tracker(Tracker)

    public var id: PersistentIdentifier { model.persistentModelID }

    var model: any PersistentModel {
        switch self {
        case .entry(let m): m
        case .page(let m): m
        case .project(let m): m
        case .collection(let m): m
        case .person(let m): m
        case .list(let m): m
        case .routine(let m): m
        case .milestone(let m): m
        case .item(let m): m
        case .habit(let m): m
        case .area(let m): m
        case .tracker(let m): m
        }
    }

    public var title: String {
        switch self {
        case .entry(let e): e.title
        case .page(let p): LocalDay(iso: p.dayISO).map { "Page · \(Labels.day($0, today: LocalDay.today()))" } ?? "Page"
        case .project(let p): p.title
        case .collection(let c): c.title
        case .person(let p): p.name
        case .list(let l): l.title
        case .routine(let r): r.title
        case .milestone(let m): m.project.map { "\(m.title) · \($0.title)" } ?? m.title
        case .item(let i): i.title
        case .habit(let h): h.title
        case .area(let a): a.name
        case .tracker(let t): t.name.capitalizedFirst
        }
    }

    /// What it was, in a word, for the Trash row: "page", "project"…; nil for a task or note,
    /// whose title says enough.
    public var what: String? {
        switch self {
        case .entry: nil
        case .page: nil
        case .project: "project"
        case .collection: "collection"
        case .person: "person"
        case .list: "list"
        case .routine: "routine"
        case .milestone: "milestone"
        case .item(let i): i.collection.map { "from \($0.title)" }
        case .habit: "habit"
        case .area: "area"
        case .tracker: "tracker"
        }
    }

    public var deletedAt: Date {
        let d: Date? = switch self {
        case .entry(let e): e.deletedAt
        case .page(let p): p.deletedAt
        case .project(let p): p.deletedAt
        case .collection(let c): c.deletedAt
        case .person(let p): p.deletedAt
        case .list(let l): l.deletedAt
        case .routine(let r): r.deletedAt
        case .milestone(let m): m.deletedAt
        case .item(let i): i.deletedAt
        case .habit(let h): h.deletedAt
        case .area(let a): a.deletedAt
        case .tracker(let t): t.deletedAt
        }
        return d ?? .distantPast
    }

    func setDeleted(_ d: Date?) {
        switch self {
        case .entry(let e): e.deletedAt = d
        case .page(let p): p.deletedAt = d
        case .project(let p): p.deletedAt = d
        case .collection(let c): c.deletedAt = d
        case .person(let p): p.deletedAt = d
        case .list(let l): l.deletedAt = d
        case .routine(let r): r.deletedAt = d
        case .milestone(let m): m.deletedAt = d
        case .item(let i): i.deletedAt = d
        case .habit(let h): h.deletedAt = d
        case .area(let a): a.deletedAt = d
        case .tracker(let t): t.deletedAt = d
        }
    }
}

/// What Empty Trash is about to delete for good, hidden from Trash until the toast closes.
@MainActor
enum Purging {
    static var ids = Set<PersistentIdentifier>()
}

extension Queries {
    /// Everything in Trash, most recently deleted first.
    public func trashAll() -> [Trashed] {
        func fetch<T: PersistentModel>(_ t: T.Type, _ p: Predicate<T>) -> [T] { (try? context.fetch(FetchDescriptor<T>(predicate: p))) ?? [] }
        var out: [Trashed] = trash().map { .entry($0) }
        out += fetch(Page.self, #Predicate { $0.deletedAt != nil }).map { .page($0) }
        out += fetch(Project.self, #Predicate { $0.deletedAt != nil }).map { .project($0) }
        out += fetch(LibraryCollection.self, #Predicate { $0.deletedAt != nil }).map { .collection($0) }
        out += fetch(Person.self, #Predicate { $0.deletedAt != nil }).map { .person($0) }
        out += fetch(MasterList.self, #Predicate { $0.deletedAt != nil }).map { .list($0) }
        out += fetch(Routine.self, #Predicate { $0.deletedAt != nil }).map { .routine($0) }
        out += fetch(Habit.self, #Predicate { $0.deletedAt != nil }).map { .habit($0) }
        out += fetch(Area.self, #Predicate { $0.deletedAt != nil }).map { .area($0) }
        out += removedTrackers().map { .tracker($0) }
        // A milestone whose project is in Trash too comes back with the project, so only loose ones show.
        out += fetch(Milestone.self, #Predicate { $0.deletedAt != nil }).filter { $0.project?.deletedAt == nil }.map { .milestone($0) }
        // A thing taken out of a live collection; one in a deleted collection goes with it.
        out += fetch(CollectionItem.self, #Predicate { $0.deletedAt != nil })
            .filter { $0.collection?.deletedAt == nil }.map { .item($0) }
        return out.filter { !Purging.ids.contains($0.id) }.sorted { $0.deletedAt > $1.deletedAt }
    }
}

extension Queries {
    /// Trackers deleted from Today that can come back, newest first (spec 1.8): not one that comes
    /// back with its deleted collection, and not the spare a book tracker made when it moved on to
    /// the next book (it shares the live tracker's book).
    public func removedTrackers() -> [Tracker] {
        let gone = (try? context.fetch(FetchDescriptor<Tracker>(predicate: #Predicate { $0.deletedAt != nil }))) ?? []
        let liveItems = Set(trackers().compactMap(\.itemID))
        let collections = (try? context.fetch(FetchDescriptor<LibraryCollection>(predicate: #Predicate { $0.deletedAt != nil }))) ?? []
        var withCollection: [UUID: Date] = [:]
        for c in collections { for i in c.items ?? [] { if let d = c.deletedAt { withCollection[i.id] = d } } }
        return gone.filter { t in
            if let id = t.itemID, liveItems.contains(id) { return false }
            if let id = t.itemID, let d = withCollection[id], d == t.deletedAt { return false }
            return true
        }
        .sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
    }

    /// The last day anything was logged on a tracker: "last used Dec 12" when putting one back.
    public func lastUsed(_ tracker: Tracker) -> LocalDay? {
        (tracker.logs ?? []).filter { $0.deletedAt == nil }.compactMap { LocalDay(iso: $0.dayISO) }.max()
    }

    /// Tasks let go before build 13, when "Let go" hid a task without deleting it. Trash lists them
    /// under "Let go earlier" with Put back. They are not in Trash, so Empty Trash never takes them
    /// (build 13, 1.5). Newest first.
    public func letGoEarlier() -> [Entry] {
        let letGo = EntryStatus.letGo.rawValue
        let d = FetchDescriptor<Entry>(predicate: #Predicate { $0.deletedAt == nil && $0.statusRaw == letGo },
                                       sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        return (try? context.fetch(d)) ?? []
    }

    /// What the Trash row on Settings counts: everything in Trash, and the tasks let go earlier
    /// that it lists too.
    public func trashRowCount() -> Int { trashAll().count + letGoEarlier().count }
}

extension Commands {
    /// Takes one thing out of Trash. A page deleted with its items brings them back too.
    public func restore(_ thing: Trashed) -> Undo {
        if case .entry(let e) = thing { return restore(e) }
        let when = thing.deletedAt
        var alongside: [Entry] = []
        if case .page(let p) = thing {
            alongside = (p.lines ?? []).compactMap(\.entry).filter { $0.deletedAt == when }
        }
        // A project deleted with its tasks brings them back too.
        if case .project(let p) = thing {
            alongside = (p.entries ?? []).filter { $0.deletedAt == when }
        }
        // A collection deleted with its trackers brings them back too.
        var trackers: [Tracker] = []
        if case .collection(let c) = thing {
            let ids = Set((c.items ?? []).map(\.id))
            trackers = ((try? context.fetch(FetchDescriptor<Tracker>(predicate: #Predicate { $0.deletedAt != nil }))) ?? [])
                .filter { $0.deletedAt == when && ($0.itemID.map(ids.contains) ?? false) }
        }
        thing.setDeleted(nil)
        for e in alongside { e.deletedAt = nil }
        for t in trackers { t.deletedAt = nil }
        try? context.save()
        return Undo("Restored \(thing.title)") { [self] in
            thing.setDeleted(when)
            for e in alongside { e.deletedAt = when }
            for t in trackers { t.deletedAt = when }
            try? self.context.save()
        }
    }

    /// Empties all of Trash after she confirms. Things leave Trash at once but are deleted for
    /// good only when the toast closes, so Undo still works.
    public func emptyAllTrash() -> Undo {
        let things = Queries(context).trashAll()
        let ids = Set(things.map(\.id))
        let entries = things.compactMap { if case .entry(let e) = $0 { e } else { nil } }
        for e in entries { e.isPurging = true }
        Purging.ids.formUnion(ids)
        pendingPurgeModels.append(contentsOf: things.map(\.model))
        return Undo("Emptied \(things.count) from Trash") { [self] in
            for e in entries { e.isPurging = false }
            Purging.ids.subtract(ids)
            self.pendingPurgeModels.removeAll { ids.contains($0.persistentModelID) }
        }
    }
}
