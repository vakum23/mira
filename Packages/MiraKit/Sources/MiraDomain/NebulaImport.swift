import Foundation
import SwiftData
import MiraCore
import MiraModel
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Settings › Data › Import from Nebula. Files a Nebula backup straight into its places
/// (astrid: as little sorting by hand as possible). Inbox gets only what Mira has no home for.
///
/// Doubles: `map` holds each Nebula id with the Mira record it became. Importing the same
/// backup again skips every id whose record is still there. The map is kept by the app on the
/// device (no schema change), so a record deleted or undone in Mira comes back on re-import.
@MainActor
public final class NebulaImporter {
    public let backup: NebulaBackup
    public let today: LocalDay
    private let context: ModelContext
    private let commands: Commands
    /// Nebula id → Mira id (UUID string), from earlier imports.
    public private(set) var map: [String: String]

    public init(backup: NebulaBackup, commands: Commands, today: LocalDay, map: [String: String]) {
        self.backup = backup
        self.commands = commands
        self.context = commands.context
        self.today = today
        self.map = map
    }

    // MARK: Review

    /// What each group would bring in now, leaving out what's already in from an earlier import.
    public func counts() -> [NebulaGroup: Int] {
        var c = backup.counts(today: today)
        func less(_ g: NebulaGroup, _ ids: [String?]) { c[g] = max(0, (c[g] ?? 0) - ids.filter(alreadyIn).count) }
        less(.areas, (backup.areas ?? []).map(\.id))
        less(.projects, (backup.goals ?? []).map(\.id))
        less(.openTasks, (backup.tasks ?? []).filter { $0.isDone != true || !($0.recurrenceRule ?? "").isEmpty }.map(\.id))
        less(.doneTasks, (backup.tasks ?? []).filter { $0.isDone == true && ($0.recurrenceRule ?? "").isEmpty }.map(\.id))
        less(.events, (backup.events ?? []).filter { NebulaBackup.isAhead($0, today: today) }.map(\.id))
        less(.pastEvents, (backup.events ?? []).filter { NebulaBackup.isPast($0, today: today) }.map(\.id))
        less(.habits, (backup.habits ?? []).map(\.id))
        less(.routines, (backup.routines ?? []).map(\.id))
        less(.people, (backup.people ?? []).map(\.id))
        less(.lists, (backup.lists ?? []).filter { NebulaBackup.collectionMatch($0) == nil }.map(\.id))
        less(.collections, (backup.lists ?? []).filter { NebulaBackup.collectionMatch($0) != nil }.map(\.id) + (backup.books ?? []).map(\.id))
        less(.notes, (backup.notes ?? []).map(\.id) + (backup.references ?? []).map(\.id))
        less(.chats, (backup.conversations ?? []).map(\.id))
        let trackerCardsIn = (backup.cards ?? []).filter { !NebulaBackup.isInboxCard($0) && alreadyIn($0.id) }
        c[.trackers] = max(0, (c[.trackers] ?? 0) - Set(trackerCardsIn.map { Self.key($0.name ?? $0.title) }).count)
        return c
    }

    /// The Inbox leftovers not already brought in.
    public var inboxLeftovers: [String] {
        (backup.cards ?? []).filter { NebulaBackup.isInboxCard($0) && !alreadyIn($0.id) }.map { c in
            (c.title ?? "").isEmpty ? (c.name ?? "Listening") : "\(c.name ?? "Listening"): \(c.title ?? "")"
        }
    }

    // MARK: Import

    /// One step of the import; the screen runs them a few at a time to show "x of N filed".
    public struct Step {
        public let group: NebulaGroup?
        public let run: () -> Void
    }

    public struct Summary: Equatable, Sendable {
        public var filed: [NebulaGroup: Int] = [:]
        public var inbox: Int = 0
        public var total: Int { filed.values.reduce(0, +) + inbox }
        public init() {}
    }

    public private(set) var summary = Summary()
    private var created: [any PersistentModel] = []
    private var changedLines: [(MasterList, [String])] = []
    private var areaByNebula: [String: Area] = [:]
    private var projectByNebula: [String: Project] = [:]
    private var milestoneByNebula: [String: Milestone] = [:]
    private var habitByNebula: [String: Habit] = [:]

    /// The steps for the chosen groups, in an order where links resolve (areas before projects…).
    public func steps(for groups: Set<NebulaGroup>) -> [Step] {
        var out: [Step] = []
        func add(_ g: NebulaGroup?, _ run: @escaping () -> Void) { out.append(Step(group: g, run: run)) }
        // Areas are needed to link projects and tasks even when the group is off: then only
        // areas that already exist in Mira (same name) are used.
        for a in backup.areas ?? [] { add(groups.contains(.areas) ? .areas : nil) { [self] in area(a, make: groups.contains(.areas)) } }
        if groups.contains(.projects) {
            for g in (backup.goals ?? []).sorted(by: { ($0.order ?? 0) < ($1.order ?? 0) }) { add(.projects) { [self] in project(g) } }
            for m in (backup.milestones ?? []).sorted(by: { ($0.order ?? 0) < ($1.order ?? 0) }) { add(nil) { [self] in milestone(m) } }
        } else {
            for g in backup.goals ?? [] { add(nil) { [self] in linkExisting(goal: g) } }
        }
        for t in backup.tasks ?? [] {
            let open = t.isDone != true || !(t.recurrenceRule ?? "").isEmpty
            if open, groups.contains(.openTasks) { add(.openTasks) { [self] in task(t, done: false) } }
            if !open, groups.contains(.doneTasks) { add(.doneTasks) { [self] in task(t, done: true) } }
        }
        if groups.contains(.events) {
            for e in (backup.events ?? []) where NebulaBackup.isAhead(e, today: today) { add(.events) { [self] in event(e) } }
        }
        if groups.contains(.pastEvents) {
            for e in (backup.events ?? []) where NebulaBackup.isPast(e, today: today) { add(.pastEvents) { [self] in event(e, group: .pastEvents) } }
        }
        if groups.contains(.habits) || groups.contains(.routines) {
            for h in backup.habits ?? [] { add(groups.contains(.habits) ? .habits : nil) { [self] in habit(h, make: groups.contains(.habits)) } }
        }
        if groups.contains(.routines) { for r in backup.routines ?? [] { add(.routines) { [self] in routine(r) } } }
        if groups.contains(.people) { for p in backup.people ?? [] { add(.people) { [self] in person(p) } } }
        for l in backup.lists ?? [] {
            if let match = NebulaBackup.collectionMatch(l) {
                if groups.contains(.collections) { add(.collections) { [self] in collection(l, match) } }
            } else if groups.contains(.lists) {
                add(.lists) { [self] in list(l) }
            }
        }
        if groups.contains(.collections) { for b in backup.books ?? [] { add(.collections) { [self] in book(b) } } }
        // Cards: one Mira tracker per name; Spotify and the like wait in Inbox.
        if groups.contains(.trackers) {
            var seen = Set<String>()
            for c in (backup.cards ?? []).sorted(by: { ($0.order ?? 0) < ($1.order ?? 0) }) {
                if NebulaBackup.isInboxCard(c) { add(nil) { [self] in inboxCard(c) }; continue }
                let first = seen.insert(Self.key(c.name ?? c.title)).inserted
                add(first ? .trackers : nil) { [self] in tracker(c, counts: first) }
            }
        }
        if groups.contains(.notes) {
            for n in backup.notes ?? [] { add(.notes) { [self] in note(n) } }
            for r in backup.references ?? [] { add(.notes) { [self] in reference(r) } }
        }
        if groups.contains(.chats) { for c in backup.conversations ?? [] { add(.chats) { [self] in chat(c) } } }
        return out
    }

    /// Saves and returns one Undo for everything this import made. Call after running the steps.
    public func finish() -> Undo {
        try? context.save()
        let made = created
        let lines = changedLines
        let filed = summary.total
        return Undo(filed == 1 ? "Imported 1 thing from Nebula" : "Imported \(filed) things from Nebula") { [context] in
            for (list, before) in lines { list.lines = before }
            for m in made.reversed() { context.delete(m) }
            try context.save()
        }
    }

    /// Runs everything at once (tests, and small backups).
    public func run(_ groups: Set<NebulaGroup>) -> Undo {
        for s in steps(for: groups) { s.run() }
        return finish()
    }

    // MARK: Groups

    static func key(_ s: String?) -> String { (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    private func alreadyIn(_ id: String?) -> Bool {
        guard let id, let mira = map[id], let uuid = UUID(uuidString: mira) else { return false }
        return exists(uuid)
    }

    private func exists(_ uuid: UUID) -> Bool {
        func has<T: PersistentModel>(_ t: T.Type, _ p: Predicate<T>) -> Bool { ((try? context.fetchCount(FetchDescriptor<T>(predicate: p))) ?? 0) > 0 }
        return has(Entry.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(Project.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(Area.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(Milestone.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(Habit.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(Routine.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(Person.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(MasterList.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(Tracker.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(CollectionItem.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(LibraryCollection.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
            || has(Page.self, #Predicate { $0.id == uuid && $0.deletedAt == nil })
    }

    private func fetch<T: PersistentModel>(_ t: T.Type, _ id: String?) -> T? where T: Identifiable, T.ID == UUID {
        guard let id, let mira = map[id], let uuid = UUID(uuidString: mira) else { return nil }
        return ((try? context.fetch(FetchDescriptor<T>())) ?? []).first { $0.id == uuid }
    }

    private func insert<T: PersistentModel>(_ model: T, from nebulaID: String?, id: UUID, group: NebulaGroup?) {
        context.insert(model)
        created.append(model)
        if let nebulaID { map[nebulaID] = id.uuidString }
        if let group { summary.filed[group, default: 0] += 1 }
    }

    private func day(_ d: Date?) -> LocalDay? { d.map { LocalDay($0) } }

    private func minute(_ d: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    private func clean(_ s: String?) -> String { (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }

    private func area(_ a: NebulaBackup.Area, make: Bool) {
        guard let id = a.id else { return }
        if alreadyIn(id), let existing: Area = fetch(Area.self, id) { areaByNebula[id] = existing; return }
        let name = clean(a.name)
        guard !name.isEmpty else { return }
        // Same name as an area she already has in Mira: use that one, nothing new.
        if let same = Queries(context).areas().first(where: { Self.key($0.name) == Self.key(name) }) {
            areaByNebula[id] = same
            map[id] = same.id.uuidString
            return
        }
        guard make else { return }
        let area = Area(name: name, sortOrder: Double(a.order ?? 0) + 100)
        insert(area, from: id, id: area.id, group: .areas)
        areaByNebula[id] = area
    }

    private func linkExisting(goal g: NebulaBackup.Goal) {
        if let id = g.id, let p: Project = fetch(Project.self, id) { projectByNebula[id] = p }
    }

    private func project(_ g: NebulaBackup.Goal) {
        guard let id = g.id else { return }
        if alreadyIn(id) { linkExisting(goal: g); return }
        let title = clean(g.title)
        guard !title.isEmpty else { return }
        let status: ProjectStatus = switch Self.key(g.status) {
        case "done", "completed", "achieved": .done
        case "paused", "onhold", "on_hold": .paused
        case "someday", "later": .someday
        default: .active
        }
        let p = Project(title: title, why: clean(g.notes), status: status, isFocus: g.pinned == true)
        p.area = g.area.flatMap { areaByNebula[$0] }
        p.deadlineISO = day(g.targetDate)?.iso
        p.sortOrder = Double(g.order ?? 0)
        if let created = g.createdAt { p.createdAt = created }
        if status == .done { p.finishedAt = p.updatedAt }
        insert(p, from: id, id: p.id, group: .projects)
        projectByNebula[id] = p
    }

    private func milestone(_ m: NebulaBackup.Milestone) {
        guard let id = m.id, let goal = m.goal, let p = projectByNebula[goal] else { return }
        if alreadyIn(id) { if let existing: Milestone = fetch(Milestone.self, id) { milestoneByNebula[id] = existing }; return }
        let title = clean(m.title)
        guard !title.isEmpty else { return }
        let ms = Milestone(title: title, order: m.order ?? 0, day: day(m.dueDate))
        ms.isDone = m.isDone == true
        ms.project = p
        insert(ms, from: id, id: ms.id, group: nil)
        milestoneByNebula[id] = ms
    }

    private func task(_ t: NebulaBackup.Task, done: Bool) {
        guard let id = t.id, !alreadyIn(id) else { return }
        let title = clean(t.title)
        guard !title.isEmpty else { return }
        let when = t.scheduledAt ?? t.dueDate
        let d = day(when) ?? (done ? day(t.completedAt) : nil)
        // A time only when one was set: midnight means "that day".
        let timed = t.scheduledAt.map { minute($0) != 0 } ?? false
        let e = Entry(kind: .task, title: title, day: d, startMinute: timed ? t.scheduledAt.map(minute) : nil,
                      durationMinutes: timed && (t.durationMinutes ?? 0) > 0 ? t.durationMinutes : nil,
                      isAnytime: d == nil)
        e.body = clean(t.notes)
        e.project = t.goal.flatMap { projectByNebula[$0] }
        e.milestone = t.milestone.flatMap { milestoneByNebula[$0] }
        e.area = t.area.flatMap { areaByNebula[$0] } ?? e.project?.area
        if let created = t.createdAt { e.createdAt = created }
        if done {
            e.statusRaw = EntryStatus.done.rawValue
            e.doneAt = t.completedAt ?? when
        }
        insert(e, from: id, id: e.id, group: done ? .doneTasks : .openTasks)
        // A repeating task with no day keeps its repeat and starts today.
        let repeats = !(t.recurrenceRule ?? "").trimmingCharacters(in: .whitespaces).isEmpty
        if let start = d ?? (repeats && !done ? today : nil), let rule = NebulaRecurrence.rules(t.recurrenceRule, start: start).first {
            e.dayISO = rule.start.iso
            e.repeatRule = rule.rule
            e.isAnytime = false
            occurrences(e, done: t.completedDates ?? [], skipped: t.excludedDates ?? [])
        }
    }

    private func occurrences(_ e: Entry, done: [Date], skipped: [Date]) {
        var seen = Set<String>()
        for (dates, isDone) in [(done, true), (skipped, false)] {
            for date in dates {
                let d = LocalDay(date)
                guard seen.insert(d.iso).inserted else { continue }
                let o = Occurrence(day: d, entry: e)
                if isDone { o.statusRaw = EntryStatus.done.rawValue; o.doneAt = date } else { o.isSkipped = true }
                context.insert(o)
                created.append(o)
            }
        }
    }

    private func event(_ ev: NebulaBackup.Event, group: NebulaGroup = .events) {
        guard let id = ev.id, !alreadyIn(id), let startDate = ev.startDate else { return }
        let title = clean(ev.title)
        guard !title.isEmpty else { return }
        let allDay = ev.isAllDay == true || Self.key(ev.type) == "important_date"
        let start = LocalDay(startDate)
        var rules = NebulaRecurrence.rules(ev.recurrenceRule, start: start)
        let duration = ev.endDate.map { max(0, Int($0.timeIntervalSince(startDate) / 60)) }
        if rules.isEmpty { rules = [(RepeatRule.once, start)] }
        for (i, r) in rules.enumerated() {
            let e = Entry(kind: .event, title: title, day: r.start, startMinute: allDay ? nil : minute(startDate),
                          durationMinutes: allDay ? nil : duration.flatMap { $0 > 0 ? min($0, 24 * 60) : nil })
            e.body = clean(ev.notes)
            if r.rule.repeats {
                var rule = r.rule
                rule.until = day(ev.recurrenceEndDate)
                e.repeatRule = rule
            }
            e.area = ev.area.flatMap { areaByNebula[$0] }
            // Only the first one counts and carries the Nebula id; "1st and 15th" makes two.
            insert(e, from: i == 0 ? id : nil, id: e.id, group: i == 0 ? group : nil)
            if r.rule.repeats { occurrences(e, done: [], skipped: ev.excludedDates ?? []) }
        }
    }

    private func habit(_ h: NebulaBackup.Habit, make: Bool) {
        guard let id = h.id else { return }
        if alreadyIn(id) { if let existing: Habit = fetch(Habit.self, id) { habitByNebula[id] = existing }; return }
        guard make else { return }
        let title = clean(h.title)
        guard !title.isEmpty else { return }
        let start = day(h.createdAt) ?? today
        let rule = NebulaRecurrence.rules(h.recurrenceRule, start: start).first?.rule
        // Plain "weekly" names no day: once a week, any day, not the weekday it was made on.
        let rhythm: HabitRhythm = Self.key(h.recurrenceRule) == "weekly" ? .timesPerWeek(1) : HabitRhythm(repeat: rule, start: start)
        let habit = Habit(title: title, rhythm: rhythm)
        habit.startedOnISO = start.iso
        if let created = h.createdAt { habit.createdAt = created }
        insert(habit, from: id, id: habit.id, group: .habits)
        habitByNebula[id] = habit
        var seen = Set<String>()
        for date in h.completedDates ?? [] {
            let d = LocalDay(date)
            guard seen.insert(d.iso).inserted else { continue }
            let log = HabitLog(day: d, habit: habit)
            context.insert(log)
            created.append(log)
        }
    }

    private func routine(_ r: NebulaBackup.Routine) {
        guard let id = r.id, !alreadyIn(id) else { return }
        let title = clean(r.title)
        guard !title.isEmpty else { return }
        let steps = (backup.routineSteps ?? []).filter { $0.routine == id }.sorted { ($0.order ?? 0) < ($1.order ?? 0) }
        let routineSteps: [RoutineStep] = steps.compactMap { s in
            guard let hid = s.habit else { return nil }
            let habit = habitByNebula[hid]
            let name = habit?.title ?? clean((backup.habits ?? []).first { $0.id == hid }?.title)
            return name.isEmpty ? nil : RoutineStep(title: name, habitID: habit?.id)
        }
        let routine = Routine(title: title, timeMinute: r.scheduledTime.map(minute), steps: routineSteps)
        insert(routine, from: id, id: routine.id, group: .routines)
        for s in steps { if let hid = s.habit, let habit = habitByNebula[hid] { habit.routine = routine } }
    }

    private func person(_ p: NebulaBackup.Person) {
        guard let id = p.id, !alreadyIn(id) else { return }
        let name = clean(p.name)
        guard !name.isEmpty else { return }
        var about: [String] = []
        if !clean(p.relationship).isEmpty { about.append(clean(p.relationship)) }
        if !clean(p.notes).isEmpty { about.append(clean(p.notes)) }
        if let n = p.checkInCadenceDays, n > 0 { about.append(n == 7 ? "Check in every week." : "Check in every \(n) days.") }
        let birthday = p.birthday.map { b -> MonthDay in
            let c = Calendar.current.dateComponents([.year, .month, .day], from: b)
            return MonthDay(month: c.month ?? 1, day: c.day ?? 1, year: (c.year ?? 1) > 1900 ? c.year : nil)
        }
        let person = Person(name: name, about: about.joined(separator: "\n"), birthday: birthday)
        insert(person, from: id, id: person.id, group: .people)
    }

    private func list(_ l: NebulaBackup.List) {
        guard let id = l.id, !alreadyIn(id) else { return }
        let title = clean(l.title)
        guard !title.isEmpty else { return }
        let items = (backup.listItems ?? []).filter { $0.list == id }.sorted { ($0.order ?? 0) < ($1.order ?? 0) }
        func line(_ i: NebulaBackup.ListItem) -> String {
            var s = clean(i.title)
            if !clean(i.linkURL).isEmpty { s += " " + clean(i.linkURL) }
            return s
        }
        let open = items.filter { $0.isDone != true }.map(line).filter { !$0.isEmpty }
        let done = items.filter { $0.isDone == true }.map(line).filter { !$0.isEmpty }.map { "✓ " + $0 }
        // A list she already has in Mira by this name gets the lines it's missing.
        if let same = Queries(context).masterLists().first(where: { Self.key($0.title) == Self.key(title) }) {
            changedLines.append((same, same.lines))
            same.lines += (open + done).filter { !same.lines.contains($0) }
            map[id] = same.id.uuidString
            summary.filed[.lists, default: 0] += 1
            return
        }
        let list = MasterList(title: title, lines: open + done)
        list.sortOrder = (Queries(context).masterLists().map(\.sortOrder).max() ?? 0) + 1
        insert(list, from: id, id: list.id, group: .lists)
    }

    private var collectionByKey: [String: LibraryCollection] = [:]

    /// A list of things as a collection: books, anime, films and shows with their catalogue,
    /// anything else a photo list. One she already has by that name gets the items it lacks.
    private func collection(_ l: NebulaBackup.List, _ match: SourceMatch) {
        guard let id = l.id, !alreadyIn(id) else { return }
        let title = clean(l.title)
        guard !title.isEmpty else { return }
        let key = Self.key(title)
        let shelf: LibraryCollection
        if let s = collectionByKey[key] ?? Queries(context).collections().first(where: { Self.key($0.title) == key }) {
            shelf = s
        } else if let (s, _) = try? commands.addCollection(title: title, source: match.source, type: match.type) {
            created.append(s)
            shelf = s
        } else { return }
        collectionByKey[key] = shelf
        map[id] = shelf.id.uuidString
        summary.filed[.collections, default: 0] += 1
        // Matched on the words alone: "🎓 A Novel" is the same thing as "A Novel".
        let have = Set((shelf.items ?? []).filter { $0.deletedAt == nil }.map { Self.key(ThingTitle.lookup($0.title)) })
        let items = (backup.listItems ?? []).filter { $0.list == id }.sorted { ($0.order ?? 0) < ($1.order ?? 0) }
        let statuses = shelf.statuses
        for i in items {
            let (name, creator) = ThingTitle.split(clean(i.title), type: match.type)
            guard !name.isEmpty, !have.contains(Self.key(ThingTitle.lookup(name))) else { continue }
            let item = CollectionItem(title: name, creator: creator,
                                      status: i.isDone == true ? (statuses.last ?? "") : (statuses.first ?? ""), collection: shelf)
            item.itemTypeRaw = match.type.rawValue
            item.note = clean(i.noteText)
            item.link = clean(i.linkURL).isEmpty ? nil : clean(i.linkURL)
            if i.isDone == true { item.finishedAt = Date() }
            context.insert(item)
            created.append(item)
        }
    }

    private var readingShelf: LibraryCollection?

    private func book(_ b: NebulaBackup.Book) {
        guard let id = b.id, !alreadyIn(id) else { return }
        let title = clean(b.title)
        guard !title.isEmpty else { return }
        let shelf: LibraryCollection
        if let s = readingShelf {
            shelf = s
        } else if let s = Queries(context).collections().first(where: { c in
            // Her Nebula books go on her reading shelf, not into a "Books to read" list just made.
            !collectionByKey.values.contains { $0 === c }
                && (c.itemType == .book || Self.key(c.title) == "reading" || Self.key(c.title) == "books") }) {
            shelf = s
        } else {
            let s = LibraryCollection(title: "Reading", style: .shelf)
            s.itemTypeRaw = ItemType.book.rawValue
            s.sourceRaw = CollectionSource.openLibrary.rawValue
            insert(s, from: nil, id: s.id, group: nil)
            shelf = s
        }
        readingShelf = shelf
        let statuses = shelf.statuses
        let status: String = switch Self.key(b.statusRaw) {
        case "finished", "done", "read": statuses.last ?? "finished"
        case "reading", "current", "inprogress", "in_progress": statuses.count > 1 ? statuses[1] : statuses.first ?? ""
        default: statuses.first ?? ""
        }
        let item = CollectionItem(title: title, creator: clean(b.author).isEmpty ? nil : clean(b.author), status: status, collection: shelf)
        item.coverRef = clean(b.coverURL).isEmpty ? nil : clean(b.coverURL)
        item.itemTypeRaw = ItemType.book.rawValue
        if let pages = b.pageCount, pages > 0 { item.total = Double(pages) }
        insert(item, from: id, id: item.id, group: .collections)
    }

    private var trackerByName: [String: Tracker] = [:]

    private func tracker(_ c: NebulaBackup.Card, counts: Bool) {
        guard let id = c.id, !alreadyIn(id) else { return }
        let name = clean(c.name).isEmpty ? clean(c.title) : clean(c.name)
        guard !name.isEmpty else { return }
        let key = Self.key(name)
        let t: Tracker
        if let same = trackerByName[key] ?? Queries(context).trackers().first(where: { Self.key($0.name) == key }) {
            // Two cards with one name ("Reading" twice) become one tracker with both histories.
            t = same
            map[id] = t.id.uuidString
            if counts { summary.filed[.trackers, default: 0] += 1 }
        } else {
            let made = Self.trackerSetup(c)
            t = Tracker(kind: made.kind, name: name, style: Commands.style(for: made.config), unit: made.unit, goal: made.goal)
            t.config = made.config
            t.readsHealth = made.config.check == .health || made.config.from == .health
            t.targetDayISO = made.config.number == .until ? made.config.dayISO : nil
            t.sortOrder = (Queries(context).trackers().map(\.sortOrder).max() ?? 0) + 1
            insert(t, from: id, id: t.id, group: counts ? .trackers : nil)
        }
        trackerByName[key] = t
        for entry in (backup.cardEntries ?? []).filter({ $0.card == id }) {
            guard let date = entry.date else { continue }
            let label = [entry.title, entry.text].map(clean).first { !$0.isEmpty }
            let log = TrackerLog(day: LocalDay(date), value: entry.number ?? 0, label: label, tracker: t)
            log.note = clean(entry.note).isEmpty ? nil : clean(entry.note)
            log.createdAt = date
            context.insert(log)
            created.append(log)
        }
    }

    /// A Nebula card as a Mira tracker's setup. Nebula's cards and Mira's trackers share their
    /// shape: thing, check, number, words, place.
    static func trackerSetup(_ c: NebulaBackup.Card) -> (kind: TrackerKind, config: TrackerConfig, unit: String?, goal: Double?) {
        let source = key(c.sourceRaw)
        let nc = NebulaBackup.config(c)
        let unit = (nc.unit ?? "").isEmpty ? nil : nc.unit
        var config = TrackerConfig()
        var kind = TrackerKind.custom
        switch key(c.kindRaw) {
        case "thing":
            config.mode = .thing
            let type: ItemType = switch source {
            case "books": .book
            case "shows": .show
            case "anime": .anime
            case "games", "boardgames": .game
            case "recipes": .recipe
            case "art": .art
            default: .other
            }
            config.itemType = type
            kind = type == .book ? .reading : (type == .show || type == .anime ? .watching : .custom)
            if !(c.title ?? "").isEmpty {
                config.copy = ThingCopy(title: c.title ?? "", creator: (c.subtitle ?? "").isEmpty ? nil : c.subtitle,
                                        coverRef: (c.imageURL ?? "").isEmpty ? nil : c.imageURL, type: type)
                config.itemSince = c.startedAt
            }
        case "number":
            config.mode = .number
            switch source {
            case "until":
                config.number = .until; kind = .countdown
                config.dayISO = (c.dateValue ?? nc.goalDate).map { LocalDay($0).iso }
            case "since":
                config.number = .since
                config.dayISO = (c.dateValue ?? c.startedAt).map { LocalDay($0).iso }
            case "total": config.number = .total
            case "health": config.number = .total; config.from = .health; config.healthMetric = nc.healthMetric
            case "calendar": config.number = .total; config.from = .calendar; config.phrase = nc.calendarMatch; config.period = .week
            default: config.number = .goal; config.start = nc.startValue
            }
        case "words":
            config.mode = .words
            config.words = [c.title, c.subtitle].map { ($0 ?? "").trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }
        case "place":
            config.mode = .place
            config.place = (c.title ?? "").isEmpty ? nil : c.title
        default:
            config.mode = .check
            switch source {
            case "faces": config.check = .faces; kind = .mood
            case "scale": config.check = .scale; config.scaleLow = nc.scaleLow; config.scaleHigh = nc.scaleHigh
            case "count": config.check = .count
            case "health":
                config.check = .health; config.healthMetric = nc.healthMetric
                kind = switch key(nc.healthMetric) {
                case "steps", "stepcount": .steps
                case "sleep", "sleepminutes": .sleep
                case "mindful", "mindfulminutes": .mindful
                case "water": .water
                default: .custom
                }
            default: config.check = .yesNo
            }
        }
        return (kind, config, unit, nc.goal)
    }

    private func inboxCard(_ c: NebulaBackup.Card) {
        guard let id = c.id, !alreadyIn(id) else { return }
        let what = (c.title ?? "").isEmpty ? clean(c.name) : "\(clean(c.name).isEmpty ? "Listening" : clean(c.name)): \(clean(c.title))"
        let e = Entry(kind: .task, title: what.isEmpty ? "From Nebula" : what, state: .inbox)
        e.body = [c.subtitle, c.note].map(clean).filter { !$0.isEmpty }.joined(separator: "\n")
        insert(e, from: id, id: e.id, group: nil)
        summary.inbox += 1
    }

    private func note(_ n: NebulaBackup.Note) {
        guard let id = n.id, !alreadyIn(id) else { return }
        let title = clean(n.title)
        let blocks = n.blocksJSON ?? NebulaBlocks()
        var text = Self.plainText(rtf: n.bodyRTF)
        // No rich text: the words are in its text boxes (or, failing those, read from the ink).
        if text.isEmpty { text = blocks.boxText.isEmpty ? blocks.inkLines.joined(separator: "\n") : blocks.boxText }
        if let drawing = n.drawingData, !drawing.isEmpty {
            // Handwritten: a notebook page on its day, as she wrote it.
            let d = n.journalDay.flatMap { LocalDay(iso: String($0.prefix(10))) } ?? day(n.createdAt) ?? today
            let page = Page(day: d)
            page.drawing = drawing
            page.paper = "lined"
            // Its words come too, so they show and can be searched: typed boxes as the page's
            // text, the handwriting Nebula read as its lines.
            if !blocks.boxText.isEmpty { page.typedText = blocks.boxText }
            if let created = n.createdAt { page.createdAt = created; page.updatedAt = created }
            insert(page, from: id, id: page.id, group: .notes)
            for (i, words) in blocks.inkLines.enumerated() {
                let line = CaptureLine(text: words, order: i, page: page)
                context.insert(line)
                created.append(line)
            }
            return
        }
        guard !title.isEmpty || !text.isEmpty else { return }
        let e = Entry(kind: .note, title: title.isEmpty ? String(text.prefix(60)) : title)
        e.body = text
        e.area = n.area.flatMap { areaByNebula[$0] }
        if let created = n.createdAt { e.createdAt = created }
        insert(e, from: id, id: e.id, group: .notes)
    }

    private func reference(_ r: NebulaBackup.Reference) {
        guard let id = r.id, !alreadyIn(id) else { return }
        let title = clean(r.title).isEmpty ? clean(r.url) : clean(r.title)
        guard !title.isEmpty else { return }
        let e = Entry(kind: .note, title: title)
        e.body = [clean(r.url), clean(r.notes)].filter { !$0.isEmpty }.joined(separator: "\n")
        insert(e, from: id, id: e.id, group: .notes)
    }

    private func chat(_ c: NebulaBackup.Conversation) {
        guard let id = c.id, !alreadyIn(id) else { return }
        let lines = (backup.messages ?? []).filter { $0.conversation == id }
            .sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
            .compactMap { m -> String? in
                let text = clean(m.content)
                guard !text.isEmpty else { return nil }
                return (Self.key(m.role) == "user" ? "You: " : "Nebula: ") + text
            }
        guard !lines.isEmpty else { return }
        let e = Entry(kind: .note, title: clean(c.title).isEmpty ? "Chat from Nebula" : clean(c.title))
        e.body = lines.joined(separator: "\n\n")
        e.topic = "Nebula chats"
        if let created = c.createdAt { e.createdAt = created }
        insert(e, from: id, id: e.id, group: .chats)
    }

    /// The words of an RTF body.
    static func plainText(rtf: Data?) -> String {
        guard let rtf, !rtf.isEmpty else { return "" }
        #if canImport(UIKit) || canImport(AppKit)
        if let s = try? NSAttributedString(data: rtf, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) {
            return s.string.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        #endif
        return String(decoding: rtf, as: UTF8.self).hasPrefix("{\\rtf") ? "" : String(decoding: rtf, as: UTF8.self)
    }
}
