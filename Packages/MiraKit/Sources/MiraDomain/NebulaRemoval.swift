import Foundation
import SwiftData
import MiraCore
import MiraModel

/// Settings › Data › Remove what came from Nebula (Q22): what would go, and what stays.
///
/// A Nebula id alone doesn't mean the import made it: something she already had with the same
/// name is given the id too, so a second import makes no doubles. So only what's certain goes:
/// - tasks, events, notes, milestones, collection things and pages, which imports never match
///   by name, so an id there always means it came from Nebula;
/// - anything in `made`, the ids this device kept when it imported;
/// - projects and habits dated before Mira existed, which only an import can make.
/// An area, person, list, routine, collection or tracker imported on another device, or by a
/// build that kept no ids, can't be told from hers, so it stays.
///
/// Something she has built on stays too: a project, area or collection holding things of her
/// own, a person on her own tasks, a thing she's tracking, a page she has written on since.
@MainActor
public struct NebulaRemoval {
    let entries: [Entry]
    let milestones: [Milestone]
    let projects: [Project]
    let areas: [Area]
    let habits: [Habit]
    let routines: [Routine]
    let people: [Person]
    let lists: [MasterList]
    let collections: [LibraryCollection]
    let items: [CollectionItem]
    let trackers: [Tracker]
    let pages: [Page]
    /// Things that carry a Nebula id and stay.
    public let kept: Int

    public var count: Int {
        let work = entries.count + milestones.count + projects.count + areas.count + habits.count + routines.count
        let library = people.count + lists.count + collections.count + items.count + trackers.count + pages.count
        return work + library
    }
    public var isEmpty: Bool { count == 0 }

    /// Mira's first day (2026-12-18, UTC): nothing made in Mira is older.
    static let miraBegan = Date(timeIntervalSince1970: 1_797_552_000)

    /// What of `all` goes: it came from Nebula and holds nothing of hers. Counts what stays.
    /// A static function, not one nested in `init`: the release compiler won't let a nested one
    /// that captures the init's state call these closures.
    private static func going<T: PersistentModel>(stays: inout Int, _ all: [T], _ nebula: KeyPath<T, String?>,
                                                  came: (T) -> Bool, holdsHers: (T) -> Bool = { _ in false }) -> [T] {
        let out = all.filter { came($0) && !holdsHers($0) }
        let gone = Set(out.map(\.persistentModelID))
        stays += all.filter { $0[keyPath: nebula] != nil && !gone.contains($0.persistentModelID) }.count
        return out
    }

    init(_ context: ModelContext, made madeIDs: [UUID]) {
        let made = Set(madeIDs)
        var stays = 0
        func live<T: PersistentModel>(_ t: T.Type, _ deleted: KeyPath<T, Date?>) -> [T] {
            ((try? context.fetch(FetchDescriptor<T>())) ?? []).filter { $0[keyPath: deleted] == nil }
        }
        func refs<T: PersistentModel>(_ all: [T]) -> Set<PersistentIdentifier> { Set(all.map(\.persistentModelID)) }

        let allEntries = live(Entry.self, \.deletedAt)
        entries = Self.going(stays: &stays, allEntries, \.nebulaID, came: { $0.nebulaID != nil || made.contains($0.id) })
        let goneEntries = refs(entries)
        let hers = allEntries.filter { !goneEntries.contains($0.persistentModelID) }

        let allTrackers = live(Tracker.self, \.deletedAt)
        trackers = Self.going(stays: &stays, allTrackers, \.nebulaID, came: { made.contains($0.id) })
        let goneTrackers = refs(trackers)
        let tracked = Set(allTrackers.filter { !goneTrackers.contains($0.persistentModelID) }.compactMap(\.itemID))

        let allRoutines = live(Routine.self, \.deletedAt)
        routines = Self.going(stays: &stays, allRoutines, \.nebulaID, came: { made.contains($0.id) })
        let goneRoutines = refs(routines)
        let herSteps = allRoutines.filter { !goneRoutines.contains($0.persistentModelID) }.flatMap(\.steps)
        let stepHabits = Set(herSteps.compactMap(\.habitID))
        habits = Self.going(stays: &stays, live(Habit.self, \.deletedAt), \.nebulaID,
                       came: { made.contains($0.id) || ($0.nebulaID != nil && $0.createdAt < Self.miraBegan) },
                       holdsHers: { stepHabits.contains($0.id) })

        let herPeople = refs(hers.flatMap { $0.people ?? [] })
        people = Self.going(stays: &stays, live(Person.self, \.deletedAt), \.nebulaID, came: { made.contains($0.id) },
                       holdsHers: { herPeople.contains($0.persistentModelID) })
        lists = Self.going(stays: &stays, live(MasterList.self, \.deletedAt), \.nebulaID, came: { made.contains($0.id) })
        pages = Self.going(stays: &stays, live(Page.self, \.deletedAt), \.nebulaID, came: { $0.nebulaID != nil || made.contains($0.id) },
                      holdsHers: { $0.parsedAt != nil || $0.updatedAt.timeIntervalSince($0.createdAt) > 1 })

        let allItems = live(CollectionItem.self, \.deletedAt)
        items = Self.going(stays: &stays, allItems, \.nebulaID, came: { $0.nebulaID != nil || made.contains($0.id) },
                      holdsHers: { tracked.contains($0.id) })
        let goneItems = refs(items)
        let herShelves = refs(allItems.filter { !goneItems.contains($0.persistentModelID) }.compactMap(\.collection))
        collections = Self.going(stays: &stays, live(LibraryCollection.self, \.deletedAt), \.nebulaID, came: { made.contains($0.id) },
                            holdsHers: { herShelves.contains($0.persistentModelID) })

        let allMilestones = live(Milestone.self, \.deletedAt)
        let herMilestones = refs(hers.compactMap(\.milestone))
        milestones = Self.going(stays: &stays, allMilestones, \.nebulaID, came: { $0.nebulaID != nil || made.contains($0.id) },
                           holdsHers: { herMilestones.contains($0.persistentModelID) })
        let goneMilestones = refs(milestones)
        let keptMilestones = allMilestones.filter { !goneMilestones.contains($0.persistentModelID) }
        let herProjects = refs(hers.compactMap(\.project)).union(refs(keptMilestones.compactMap(\.project)))
        let allProjects = live(Project.self, \.deletedAt)
        projects = Self.going(stays: &stays, allProjects, \.nebulaID,
                         came: { made.contains($0.id) || ($0.nebulaID != nil && $0.createdAt < Self.miraBegan) },
                         holdsHers: { herProjects.contains($0.persistentModelID) })
        let goneProjects = refs(projects)
        let keptProjects = allProjects.filter { !goneProjects.contains($0.persistentModelID) }
        let herAreas = refs(hers.compactMap(\.area)).union(refs(keptProjects.compactMap(\.area)))
        areas = Self.going(stays: &stays, live(Area.self, \.deletedAt), \.nebulaID, came: { made.contains($0.id) },
                      holdsHers: { herAreas.contains($0.persistentModelID) })
        kept = stays
    }

    /// What the confirmation says: what goes, that her changes to it go too, and what stays.
    public var words: String {
        func of(_ kind: EntryKind) -> Int { entries.filter { $0.kind == kind }.count }
        let all: [(Int, String, String)] = [
            (of(.task), "task", "tasks"), (of(.event), "event", "events"), (of(.note), "note", "notes"),
            (pages.count, "notebook page", "notebook pages"), (areas.count, "area", "areas"),
            (projects.count, "project", "projects"), (milestones.count, "milestone", "milestones"),
            (habits.count, "habit", "habits"), (routines.count, "routine", "routines"),
            (people.count, "person", "people"), (lists.count, "list", "lists"),
            (collections.count, "collection", "collections"),
            (items.count, "thing in collections", "things in collections"),
            (trackers.count, "tracker", "trackers"),
        ]
        let parts = all.filter { $0.0 > 0 }.map { "\($0.0) \($0.0 == 1 ? $0.1 : $0.2)" }
        var out = "This removes \(ListFormatter.localizedString(byJoining: parts)), with any changes you've made to them"
        out += habits.isEmpty && trackers.isEmpty ? "." : " and everything logged on them."
        out += " Things you added yourself stay."
        if kept == 1 {
            out += " 1 thing from Nebula stays too, because you've added to it or may have had it before."
        } else if kept > 1 {
            out += " \(kept) things from Nebula stay too, because you've added to them or may have had them before."
        }
        return out + " You can undo this right after."
    }
}

extension Queries {
    /// What "Remove what came from Nebula" would take away now. `made`: `Preferences.nebulaMade`.
    public func nebulaRemoval(made: [UUID]?) -> NebulaRemoval { NebulaRemoval(context, made: made ?? []) }
}

extension Commands {
    /// Moves what came from Nebula to Trash, in one save with one Undo.
    public func removeNebulaImport(made: [UUID]?) -> Undo {
        let going = Queries(context).nebulaRemoval(made: made)
        let now = Date()
        var reverts: [() -> Void] = []
        func remove<T: PersistentModel>(_ all: [T], _ deleted: ReferenceWritableKeyPath<T, Date?>) {
            for m in all {
                m[keyPath: deleted] = now
                reverts.append { m[keyPath: deleted] = nil }
            }
        }
        remove(going.entries, \.deletedAt)
        remove(going.milestones, \.deletedAt)
        remove(going.projects, \.deletedAt)
        remove(going.areas, \.deletedAt)
        remove(going.habits, \.deletedAt)
        remove(going.routines, \.deletedAt)
        remove(going.people, \.deletedAt)
        remove(going.lists, \.deletedAt)
        remove(going.collections, \.deletedAt)
        remove(going.items, \.deletedAt)
        remove(going.trackers, \.deletedAt)
        remove(going.pages, \.deletedAt)
        // A habit that stays is no longer in a routine that went.
        for r in going.routines {
            for h in (r.habits ?? []) where h.deletedAt == nil {
                h.routine = nil
                reverts.append { h.routine = r }
            }
        }
        try? context.save()
        let n = going.count
        return Undo(n == 1 ? "Removed 1 thing from Nebula" : "Removed \(n) things from Nebula") { [self] in
            for r in reverts.reversed() { r() }
            try self.context.save()
        }
    }
}
