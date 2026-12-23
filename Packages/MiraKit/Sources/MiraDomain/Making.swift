import Foundation
import SwiftData
import MiraCore
import MiraModel

/// The inserting half of each `add…` command: it makes the record with the same rules (order,
/// deadline kind, starter tags…) and inserts it, but doesn't save or make an Undo. Each `add…`
/// calls it, then saves and returns its Undo; a bulk change (the Nebula import) calls it many
/// times and saves once, with one Undo for the lot. So a rule fixed here is fixed everywhere.
extension Commands {
    func makeEntry(_ draft: EntryDraft) throws -> Entry {
        guard let title = draft.validTitle else { throw DomainError.emptyTitle }
        let entry = Entry(kind: draft.kind, title: title)
        context.insert(entry)
        var d = draft
        d.title = title
        d.apply(to: entry)
        entry.sortOrder = Date().timeIntervalSinceReferenceDate
        if draft.people.isEmpty { linkCheckIn(entry) }
        return entry
    }

    func makeProject(title: String, why: String = "", deadline: LocalDay? = nil,
                     deadlineKind: DeadlineKind? = nil, area: Area? = nil) throws -> Project {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let p = Project(title: t, why: why)
        p.deadline = deadline
        p.deadlineKind = deadline == nil ? nil : (deadlineKind ?? .soft)
        p.area = area
        // A new project goes at the end of Projects, which is one list across areas.
        p.sortOrder = (Queries(context).projects().map(\.sortOrder).max() ?? 0) + 1
        context.insert(p)
        return p
    }

    /// A new area after the others. The caller checks for one by that name first.
    func makeArea(_ name: String) -> Area? {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        let a = Area(name: t, sortOrder: (Queries(context).areas().map(\.sortOrder).max() ?? 0) + 1)
        context.insert(a)
        return a
    }

    func makeMilestone(_ title: String, to project: Project, day: LocalDay? = nil) throws -> Milestone {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let order = ((project.milestones ?? []).filter { $0.deletedAt == nil }.map(\.order).max() ?? -1) + 1
        let m = Milestone(title: t, order: order, day: day)
        m.project = project
        context.insert(m)
        return m
    }

    func makeRoutine(title: String, timeMinute: Int?, steps: [RoutineStep]) throws -> Routine {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let r = Routine(title: t, timeMinute: timeMinute, steps: steps)
        r.sortOrder = (Queries(context).routines().map(\.sortOrder).max() ?? 0) + 1
        context.insert(r)
        return r
    }

    func makeHabit(title: String, rhythm: HabitRhythm, unit: String? = nil, startedOn: LocalDay? = nil) throws -> Habit {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let h = Habit(title: t, rhythm: rhythm, unit: unit)
        h.startedOn = startedOn ?? today()
        h.sortOrder = (Queries(context).habits(includeArchived: true).map(\.sortOrder).max() ?? 0) + 1
        context.insert(h)
        return h
    }

    func makePerson(name: String, birthday: MonthDay? = nil, about: String = "") throws -> Person {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { throw DomainError.emptyTitle }
        let p = Person(name: n, about: about, birthday: birthday)
        // Once she has put People in her own order, someone new (an import too) goes last, not
        // first (build 13). Before that everyone keeps 0 and People reads A to Z.
        if lastPersonOrder() > 1 { p.sortOrder = lastPersonOrder() }
        context.insert(p)
        return p
    }

    /// The place after everyone in People (her order, build 12): one past the last.
    func lastPersonOrder() -> Double {
        var d = FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }, sortBy: [SortDescriptor(\.sortOrder, order: .reverse)])
        d.fetchLimit = 1
        return ((try? context.fetch(d))?.first?.sortOrder ?? 0) + 1
    }

    /// The place after every thing in a collection (her order, build 12): one past the last.
    static func lastItemOrder(in collection: LibraryCollection, besides item: CollectionItem? = nil) -> Double {
        ((collection.items ?? []).filter { $0.deletedAt == nil && $0 !== item }.map(\.sortOrder).max() ?? 0) + 1
    }

    func makeList(_ title: String, lines: [String] = []) throws -> MasterList {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let list = MasterList(title: t, lines: lines)
        list.sortOrder = (Queries(context).masterLists().map(\.sortOrder).max() ?? 0) + 1
        context.insert(list)
        return list
    }

    func makeCollection(title: String, style: CollectionStyle, tags: [String]? = nil,
                        smart: (start: String?, finish: String?)? = nil) throws -> LibraryCollection {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let c = LibraryCollection(title: t, style: style)
        c.sortOrder = (Queries(context).collections().map(\.sortOrder).max() ?? 0) + 1
        context.insert(c)
        setUpTags(c, tags, smart)
        return c
    }

    /// A collection that looks things up in `source`, with its type's starter tags and smart tags.
    func makeCollection(title: String, source: CollectionSource, type: ItemType? = nil, style: CollectionStyle? = nil,
                        tags: [String]? = nil, smart: (start: String?, finish: String?)? = nil) throws -> LibraryCollection {
        let c = try makeCollection(title: title, style: style ?? source.style, tags: tags, smart: smart)
        c.source = source
        c.itemType = type ?? source.defaultType
        if tags == nil { setUpTags(c, nil, smart) }
        return c
    }

    func makeItem(_ title: String, creator: String? = nil, to collection: LibraryCollection,
                  tags: [String] = [], coverRef: String? = nil) throws -> CollectionItem {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let item = CollectionItem(title: t, creator: creator, status: "", collection: collection)
        item.tags = Self.cleanTags(tags)
        item.coverRef = coverRef
        // Once the collection is in her own order, a new thing (an import too) goes last.
        let last = Self.lastItemOrder(in: collection, besides: item)
        if last > 1 { item.sortOrder = last }
        context.insert(item)
        return item
    }

    func makeTracker(name: String, config: TrackerConfig, unit: String? = nil, goal: Double? = nil,
                     kind: TrackerKind = .custom) throws -> Tracker {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { throw DomainError.emptyTitle }
        let t = Tracker(kind: kind, name: n, style: Self.style(for: config), unit: unit, goal: goal)
        t.config = config
        t.readsHealth = config.check == .health || config.from == .health
        t.targetDayISO = config.number == .until ? config.dayISO : nil
        t.sortOrder = (Queries(context).trackers().map(\.sortOrder).max() ?? 0) + 1
        context.insert(t)
        return t
    }

    /// Fills a collection thing's cover from its catalogue, as adding one by hand does.
    public func setCover(_ item: CollectionItem, _ ref: String) -> Undo {
        let before = item.coverRef
        item.coverRef = ref
        try? context.save()
        return Undo("Cover added") { [self] in
            item.coverRef = before
            try? self.context.save()
        }
    }
}
