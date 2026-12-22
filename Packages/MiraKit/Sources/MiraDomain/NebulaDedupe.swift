import Foundation
import SwiftData
import MiraCore
import MiraModel

/// Merges the doubles two devices make when each ran "Import from Nebula" before iCloud had
/// carried the other's records over: same Nebula id, different records. After sync both show.
///
/// For each kind of record with a Nebula id, the oldest live one stays (made first, then the
/// smallest id, so every device picks the same one). Each other copy hands what hangs off it to
/// the one that stays (projects, milestones, tasks, logs, collection things, people on tasks)
/// and goes to Trash the way the app trashes (`deletedAt`). Nothing is hard-deleted and no child
/// is dropped: a child the kept record already has its own of (the same log on the same day, a
/// page's lines) stays with the copy in Trash rather than showing twice.
///
/// Parents go first (areas, projects, milestones, then tasks), so what moves lands on the one
/// that stays and is merged again at its own level.
///
/// Every function here is static: the release compiler won't accept nested generic functions
/// that capture local state.
@MainActor
public enum NebulaDedupe {
    /// Merges every double and saves. Returns how many copies went to Trash; 0 when none.
    @discardableResult
    public static func run(in context: ModelContext, now: Date = Date()) -> Int {
        var map: [UUID: UUID] = [:]
        var n = 0
        n += areas(context, now, &map)
        n += projects(context, now, &map)
        n += milestones(context, now, &map)
        n += people(context, now, &map)
        n += entries(context, now, &map)
        n += routines(context, now, &map)
        n += habits(context, now, &map)
        n += collections(context, now, &map)
        n += items(context, now, &map)
        n += trackers(context, now, &map)
        n += lists(context, now, &map)
        n += pages(context, now, &map)
        guard n > 0 else { return 0 }
        repoint(context, map)
        try? context.save()
        return n
    }

    // MARK: Grouping

    private static func fetch<T: PersistentModel>(_ context: ModelContext, _ predicate: Predicate<T>) -> [T] {
        (try? context.fetch(FetchDescriptor<T>(predicate: predicate))) ?? []
    }

    /// Live records sharing a Nebula id: the one that stays, and its copies. Groups of one are left out.
    private static func groups<T: PersistentModel>(_ all: [T], nebula: KeyPath<T, String?>, id: KeyPath<T, UUID>,
                                                   created: KeyPath<T, Date>?) -> [(keep: T, copies: [T])] {
        var byID: [String: [T]] = [:]
        for m in all {
            guard let key = m[keyPath: nebula], !key.isEmpty else { continue }
            byID[key, default: []].append(m)
        }
        var out: [(keep: T, copies: [T])] = []
        for key in byID.keys.sorted() {
            guard let same = byID[key], same.count > 1 else { continue }
            let sorted = same.sorted { a, b in
                if let created {
                    let ca = a[keyPath: created], cb = b[keyPath: created]
                    if ca != cb { return ca < cb }
                }
                return a[keyPath: id].uuidString < b[keyPath: id].uuidString
            }
            out.append((sorted[0], Array(sorted.dropFirst())))
        }
        return out
    }

    // MARK: Planning

    private static func areas(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<Area> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: nil) {
            for c in copies {
                for p in c.projects ?? [] { p.area = keep }
                for e in c.entries ?? [] { e.area = keep }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    private static func projects(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<Project> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: \.createdAt) {
            for c in copies {
                for m in c.milestones ?? [] { m.project = keep }
                for e in c.entries ?? [] { e.project = keep }
                if keep.area == nil, let a = c.area { keep.area = a }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    private static func milestones(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<Milestone> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: nil) {
            for c in copies {
                for e in c.entries ?? [] { e.milestone = keep }
                if keep.project == nil, let p = c.project { keep.project = p }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    private static func people(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<Person> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: \.createdAt) {
            for c in copies {
                for e in c.entries ?? [] {
                    var on = (e.people ?? []).filter { $0.persistentModelID != c.persistentModelID }
                    if !on.contains(where: { $0.persistentModelID == keep.persistentModelID }) { on.append(keep) }
                    e.people = on
                }
                if keep.contactID == nil { keep.contactID = c.contactID }
                if keep.birthdayData == nil { keep.birthdayData = c.birthdayData }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    private static func entries(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<Entry> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: \.createdAt) {
            for c in copies {
                // One override per day: the newer of the two stays on the kept entry.
                var days: [String: Occurrence] = [:]
                for o in keep.occurrences ?? [] where days[o.dayISO] == nil { days[o.dayISO] = o }
                for o in c.occurrences ?? [] {
                    if let mine = days[o.dayISO] {
                        guard o.updatedAt > mine.updatedAt else { continue }
                        mine.entry = c
                    }
                    o.entry = keep
                    days[o.dayISO] = o
                }
                let on = keep.people ?? []
                let adding = (c.people ?? []).filter { p in !on.contains { $0.persistentModelID == p.persistentModelID } }
                if !adding.isEmpty { keep.people = on + adding }
                if keep.sourceLine == nil, let line = c.sourceLine { line.entry = keep }
                if keep.project == nil, let p = c.project { keep.project = p }
                if keep.milestone == nil, let m = c.milestone { keep.milestone = m }
                if keep.area == nil, let a = c.area { keep.area = a }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    private static func routines(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<Routine> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: nil) {
            for c in copies {
                for h in c.habits ?? [] { h.routine = keep }
                if keep.steps.isEmpty, !c.steps.isEmpty { keep.steps = c.steps }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    private static func habits(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<Habit> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: \.createdAt) {
            for c in copies {
                // Logs are summed per day, so a log the kept habit already has (both devices
                // imported it) stays with the copy; any other log moves.
                var have: [String: Int] = [:]
                for l in keep.logs ?? [] where l.deletedAt == nil { have["\(l.dayISO)|\(l.value)", default: 0] += 1 }
                for l in c.logs ?? [] where l.deletedAt == nil {
                    let key = "\(l.dayISO)|\(l.value)"
                    if let k = have[key], k > 0 { have[key] = k - 1 } else { l.habit = keep }
                }
                if keep.routine == nil, let r = c.routine { keep.routine = r }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    private static func lists(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<MasterList> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: nil) {
            for c in copies {
                let extra = c.lines.filter { !keep.lines.contains($0) }
                if !extra.isEmpty { keep.lines += extra }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    // MARK: Library

    private static func collections(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<LibraryCollection> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: nil) {
            for c in copies {
                for i in c.items ?? [] { i.collection = keep }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    private static func items(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<CollectionItem> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: \.createdAt) {
            for c in copies {
                if keep.collection == nil, let col = c.collection { keep.collection = col }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    private static func trackers(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<Tracker> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: nil) {
            for c in copies {
                var have: [String: Int] = [:]
                for l in keep.logs ?? [] where l.deletedAt == nil { have[logKey(l), default: 0] += 1 }
                for l in c.logs ?? [] where l.deletedAt == nil {
                    let key = logKey(l)
                    if let k = have[key], k > 0 { have[key] = k - 1 } else { l.tracker = keep }
                }
                if keep.itemID == nil { keep.itemID = c.itemID }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    private static func logKey(_ l: TrackerLog) -> String {
        "\(l.dayISO)|\(l.value)|\(l.label ?? "")|\(l.note ?? "")"
    }

    private static func pages(_ context: ModelContext, _ now: Date, _ map: inout [UUID: UUID]) -> Int {
        let all = fetch(context, #Predicate<Page> { $0.nebulaID != nil && $0.deletedAt == nil })
        var n = 0
        for (keep, copies) in groups(all, nebula: \.nebulaID, id: \.id, created: \.createdAt) {
            for c in copies {
                // A page's lines are its reading; both copies read the same, so they only move
                // when the kept page has none.
                if (keep.lines ?? []).isEmpty { for l in c.lines ?? [] { l.page = keep } }
                c.deletedAt = now
                map[c.id] = keep.id
                n += 1
            }
        }
        return n
    }

    // MARK: References by id

    /// Points ids held as plain UUIDs at the records that stay: a tracker's collection thing, a
    /// routine step's habit, a filing rule's project, a "Mira did" line's target.
    private static func repoint(_ context: ModelContext, _ map: [UUID: UUID]) {
        for t in (try? context.fetch(FetchDescriptor<Tracker>())) ?? [] {
            if let old = t.itemID, let new = map[old] { t.itemID = new }
        }
        for r in (try? context.fetch(FetchDescriptor<Routine>())) ?? [] {
            let steps = r.steps
            guard steps.contains(where: { $0.habitID.flatMap { map[$0] } != nil }) else { continue }
            r.steps = steps.map { s in
                var s = s
                if let old = s.habitID, let new = map[old] { s.habitID = new }
                return s
            }
        }
        for f in (try? context.fetch(FetchDescriptor<FilingRule>())) ?? [] {
            if let old = f.projectID, let new = map[old] { f.projectID = new }
        }
        for a in (try? context.fetch(FetchDescriptor<MiraAction>())) ?? [] {
            if let old = a.targetID, let new = map[old] { a.targetID = new }
        }
    }
}

extension Commands {
    /// Merges records two devices each imported from Nebula (same Nebula id). Run at launch and
    /// after iCloud brings changes in. No Undo: a double coming back would only be merged again.
    @discardableResult
    public func mergeNebulaDoubles() -> Int { NebulaDedupe.run(in: context) }
}
