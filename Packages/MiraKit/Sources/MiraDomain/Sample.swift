import Foundation
import SwiftData
import MiraCore
import MiraModel

/// The welcome's sample (astrid, Dec 19): "I should be able to clear the sample if I see it."
/// What the sample made is exactly what its parse made (`FileSummary.made`), plus a fresh page
/// it started, never a diff of the store: iCloud downloads, Watch and Siri adds arrive while it
/// reads, and today's own page is hers (architect 2). The ids are kept in preferences and only
/// ever added to, so a second sample or a relaunch never loses the first (UI expert 3). Clearing moves exactly those to Trash, in one Undo. A sample thing she later
/// edited still counts as sample: it came from the sample, and Undo brings it back if she minds.
/// Things made before ids were kept (older builds) are never in the list, so never cleared.
extension Commands {
    /// What a sample read made: its parse's things, and the page when the welcome had to start
    /// a fresh one. Today's page, which was hers or will be, is never sample.
    public static func sampleMade(by summary: FileSummary, freshPage: Page?) -> [UUID] {
        summary.made + (freshPage.map { [$0.id] } ?? [])
    }

    /// Adds a new sample's ids to those already kept. Only clearing empties the list.
    public static func addingSample(_ ids: [UUID], to kept: [UUID]?) -> [UUID] {
        var out = kept ?? []
        for id in ids where !out.contains(id) { out.append(id) }
        return out
    }

    /// The sample's live things, leaving out its page and the people its lines mentioned.
    static func shownSample(_ ids: [UUID], in context: ModelContext) -> Set<UUID> {
        guard !ids.isEmpty else { return [] }
        let skip = Set(((try? context.fetch(FetchDescriptor<Page>())) ?? []).map(\.id))
            .union(((try? context.fetch(FetchDescriptor<Person>())) ?? []).map(\.id))
        return Set(ids).intersection(liveIDs(in: context)).subtracting(skip)
    }

    /// Every live thing that can be cleared, by id.
    public func liveIDs() -> Set<UUID> { Self.liveIDs(in: context) }

    static func liveIDs(in context: ModelContext) -> Set<UUID> {
        var ids = Set<UUID>()
        func add<T: PersistentModel>(_ type: T.Type, _ id: KeyPath<T, UUID>, _ deleted: KeyPath<T, Date?>) {
            for m in (try? context.fetch(FetchDescriptor<T>())) ?? [] where m[keyPath: deleted] == nil { ids.insert(m[keyPath: id]) }
        }
        add(Entry.self, \.id, \.deletedAt)
        add(Area.self, \.id, \.deletedAt)
        add(Project.self, \.id, \.deletedAt)
        add(Milestone.self, \.id, \.deletedAt)
        add(Habit.self, \.id, \.deletedAt)
        add(Routine.self, \.id, \.deletedAt)
        add(MasterList.self, \.id, \.deletedAt)
        add(Tracker.self, \.id, \.deletedAt)
        add(Person.self, \.id, \.deletedAt)
        add(LibraryCollection.self, \.id, \.deletedAt)
        add(CollectionItem.self, \.id, \.deletedAt)
        add(Page.self, \.id, \.deletedAt)
        return ids
    }

    /// Moves the sample's things that are still around to Trash. One Undo brings them all back.
    public func clearSample(_ ids: [UUID]) -> (count: Int, undo: Undo) {
        let wanted = Set(ids)
        let shown = Self.shownSample(ids, in: context)
        var cleared: [(Date?) -> Void] = []
        let now = Date()
        func clear<T: PersistentModel>(_ type: T.Type, _ id: KeyPath<T, UUID>, _ deleted: ReferenceWritableKeyPath<T, Date?>) {
            for m in (try? context.fetch(FetchDescriptor<T>())) ?? [] where m[keyPath: deleted] == nil && wanted.contains(m[keyPath: id]) {
                m[keyPath: deleted] = now
                cleared.append { m[keyPath: deleted] = $0 }
            }
        }
        clear(Entry.self, \.id, \.deletedAt)
        clear(Area.self, \.id, \.deletedAt)
        clear(Project.self, \.id, \.deletedAt)
        clear(Milestone.self, \.id, \.deletedAt)
        clear(Habit.self, \.id, \.deletedAt)
        clear(Routine.self, \.id, \.deletedAt)
        clear(MasterList.self, \.id, \.deletedAt)
        clear(Tracker.self, \.id, \.deletedAt)
        clear(Person.self, \.id, \.deletedAt)
        clear(LibraryCollection.self, \.id, \.deletedAt)
        clear(CollectionItem.self, \.id, \.deletedAt)
        clear(Page.self, \.id, \.deletedAt)
        try? context.save()
        let n = cleared.count
        // The toast counts what the welcome listed, as the Sample card does: not the page they
        // were written on, nor a person a line mentioned.
        let things = shown.count
        let undo = Undo(things == 1 ? "Cleared 1 sample thing" : "Cleared \(things) sample things") { [context] in
            for restore in cleared { restore(nil) }
            try context.save()
        }
        return (n, undo)
    }
}

extension Queries {
    /// The sample's things as the welcome listed them, still here: the count the Sample card and
    /// its toast both say.
    public func sampleThingsLeft(_ ids: [UUID]?) -> Int {
        Commands.shownSample(ids ?? [], in: context).count
    }

    /// How many of the sample's things are still around (none once cleared, or if she deleted them).
    public func sampleLeft(_ ids: [UUID]?) -> Int {
        guard let ids, !ids.isEmpty else { return 0 }
        return Set(ids).intersection(Commands.liveIDs(in: context)).count
    }
}

extension Queries {
    /// What Delete everything would remove: live things, and notebook pages counted apart.
    public func everythingCount() -> (things: Int, pages: Int) {
        let all = Commands.liveIDs(in: context)
        let pages = Set(((try? context.fetch(FetchDescriptor<Page>())) ?? []).filter { $0.deletedAt == nil }.map(\.id))
        return (all.subtracting(pages).count, pages.count)
    }
}
