import Foundation
import SwiftData
import CryptoKit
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
/// Doubles (spec step 6): every record made keeps its Nebula id (`nebulaID`, schema V6), and
/// syncs with it. Importing the same backup again, on this device or another, skips every id
/// already in Mira. Records are made through the commands' inserting half (`Commands.make…`),
/// so they follow the same rules as everything she adds by hand; nothing is saved until
/// `finish()`, which saves once and returns one Undo. If the import stops partway and
/// something else saves, what was filed carries its id, so the next import picks up where it
/// stopped instead of making doubles.
@MainActor
public final class NebulaImporter {
    public let backup: NebulaBackup
    public let today: LocalDay
    private let calendar: Calendar
    private let context: ModelContext
    private let commands: Commands
    /// Records already in Mira by Nebula id, read once with one fetch per type.
    private var existing: [String: any PersistentModel] = [:]
    /// Records from an older import on this device (its id map), given their Nebula id in `finish()`.
    private var stamps: [() -> Void] = []

    /// `legacyMap`: the Nebula id → Mira id map older builds kept on the device, so what they
    /// imported counts as already in.
    public init(backup: NebulaBackup, commands: Commands, today: LocalDay, calendar: Calendar = .current,
                legacyMap: [String: String] = [:]) {
        self.backup = backup
        self.commands = commands
        self.ledger = ImportLedger(commands)
        self.context = commands.context
        self.today = today
        self.calendar = calendar
        loadExisting(legacy: Dictionary(legacyMap.compactMap { k, v in UUID(uuidString: v).map { ($0, k) } }, uniquingKeysWith: { a, _ in a }))
    }

    private func loadExisting(legacy: [UUID: String]) {
        func load<T: PersistentModel>(_ t: T.Type, _ id: KeyPath<T, UUID>, _ nebula: ReferenceWritableKeyPath<T, String?>,
                                       _ deleted: KeyPath<T, Date?>) {
            for m in (try? context.fetch(FetchDescriptor<T>())) ?? [] where m[keyPath: deleted] == nil {
                if let n = m[keyPath: nebula] {
                    existing[n] = m
                } else if let n = legacy[m[keyPath: id]] {
                    existing[n] = m
                    stamps.append { m[keyPath: nebula] = n }
                }
            }
        }
        load(Area.self, \.id, \.nebulaID, \.deletedAt)
        load(Project.self, \.id, \.nebulaID, \.deletedAt)
        load(Milestone.self, \.id, \.nebulaID, \.deletedAt)
        load(Entry.self, \.id, \.nebulaID, \.deletedAt)
        load(Habit.self, \.id, \.nebulaID, \.deletedAt)
        load(Routine.self, \.id, \.nebulaID, \.deletedAt)
        load(Person.self, \.id, \.nebulaID, \.deletedAt)
        load(MasterList.self, \.id, \.nebulaID, \.deletedAt)
        load(Tracker.self, \.id, \.nebulaID, \.deletedAt)
        load(LibraryCollection.self, \.id, \.nebulaID, \.deletedAt)
        load(CollectionItem.self, \.id, \.nebulaID, \.deletedAt)
        load(Page.self, \.id, \.nebulaID, \.deletedAt)
    }

    // MARK: Review

    /// What each group would bring in now, leaving out what's already in from an earlier import.
    public func counts() -> [NebulaGroup: Int] {
        let b = backup
        func new<T>(_ items: [T], _ id: (T) -> String?) -> Int { items.filter { !alreadyIn(id($0)) }.count }
        return [
            .areas: new(b.areaList, \.id),
            .projects: new(b.goalList, \.id),
            .openTasks: new(b.openTasks, \.id),
            .doneTasks: new(b.doneTasks, \.id),
            .events: new(b.eventsAhead(today: today), \.id),
            .pastEvents: new(b.eventsPast(today: today), \.id),
            // A habit used as a routine step comes in as that step, not as a habit ("Steps only", Dec 21).
            .habits: new(b.habitList.filter { !stepOnlyHabits.contains($0.id ?? "") }, \.id),
            .routines: new(b.routineList, \.id),
            .people: new(b.personList, \.id),
            .lists: new(b.plainLists, \.id),
            .collections: new(b.thingLists, \.id) + new(b.bookList, \.id),
            .notes: new(b.noteList, \.id) + new(b.referenceList, \.id),
            .chats: new(b.chatList, \.id),
            // A name counts once; one already in (any of its cards) is in.
            .trackers: Set(b.trackerCards.map(NebulaBackup.trackerKey))
                .subtracting(b.trackerCards.filter { alreadyIn($0.id) }.map(NebulaBackup.trackerKey)).count,
        ]
    }

    /// How many things in the backup are already in Mira from an earlier import, for the
    /// summary's "already there, left as they were" line.
    public var alreadyInCount: Int {
        let all = backup.counts(today: today), fresh = counts()
        return all.reduce(0) { $0 + max(0, $1.value - (fresh[$1.key] ?? 0)) }
    }

    /// True when every group's count is 0 because it all came in before (not because the
    /// backup is empty): the review says so.
    public var everythingAlreadyIn: Bool {
        let all = backup.counts(today: today).values.reduce(0, +) + backup.inboxCards.count
        return all > 0 && counts().values.reduce(0, +) + inboxLeftovers.count == 0
    }

    /// The Inbox leftovers not already brought in. They come in whatever is switched on.
    public var inboxLeftovers: [String] {
        backup.inboxCards.filter { !alreadyIn($0.id) }.map(NebulaBackup.inboxTitle)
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
        /// Inside the groups: milestones, history days and so on, for the summary's sentences.
        public var milestones = 0
        public var habitDays = 0
        public var routineSteps = 0
        public var handwritten = 0
        public var trackerLogs = 0
        /// Tasks already in Mira from an earlier import, put back in Nebula's order.
        public var reordered = 0
        /// Routines from an earlier import given back their steps, days and order.
        public var routinesFixed = 0
        /// Days a routine step was checked in Nebula, now checked in Mira.
        public var stepDays = 0
        public var total: Int { filed.values.reduce(0, +) + inbox }
        public init() {}
    }

    public private(set) var summary = Summary()
    public typealias CoverJob = MiraDomain.CoverJob
    public private(set) var coverJobs: [CoverJob] = []

    /// Everything this import made, by id, for `Preferences.nebulaMade`.
    public private(set) var madeIDs: [UUID] = []
    private let ledger: ImportLedger
    private var areaByNebula: [String: Area] = [:]
    private var projectByNebula: [String: Project] = [:]
    private var milestoneByNebula: [String: Milestone] = [:]
    private var habitByNebula: [String: Habit] = [:]

    /// The steps for the chosen groups, in an order where links resolve (areas before projects…).
    /// Nothing is saved until `finish()`.
    public func steps(for groups: Set<NebulaGroup>) -> [Step] {
        ledger.begin()
        let b = backup
        var out: [Step] = []
        func add(_ g: NebulaGroup?, _ run: @escaping () -> Void) { out.append(Step(group: g, run: run)) }
        // Areas are needed to link projects and tasks even when the group is off: then only
        // areas that already exist in Mira (same name) are used.
        for a in b.areaList { add(groups.contains(.areas) ? .areas : nil) { [self] in area(a, make: groups.contains(.areas)) } }
        if groups.contains(.projects) {
            for g in b.goalList.sorted(by: { ($0.order ?? 0) < ($1.order ?? 0) }) { add(.projects) { [self] in project(g) } }
            for m in (b.milestones ?? []).sorted(by: { ($0.order ?? 0) < ($1.order ?? 0) }) { add(nil) { [self] in milestone(m) } }
        } else {
            for g in b.goalList { add(nil) { [self] in linkExisting(goal: g) } }
            // Milestones already in, so done tasks brought in later still land under theirs.
            for m in b.milestones ?? [] { add(nil) { [self] in if let id = m.id, let ms = found(Milestone.self, id) { milestoneByNebula[id] = ms } } }
        }
        if groups.contains(.openTasks) { for t in b.openTasks { add(.openTasks) { [self] in task(t, done: false) } } }
        if groups.contains(.doneTasks) { for t in b.doneTasks { add(.doneTasks) { [self] in task(t, done: true) } } }
        if groups.contains(.events) { for e in b.eventsAhead(today: today) { add(.events) { [self] in event(e) } } }
        if groups.contains(.pastEvents) { for e in b.eventsPast(today: today) { add(.pastEvents) { [self] in event(e, group: .pastEvents) } } }
        if groups.contains(.habits) || groups.contains(.routines) {
            for h in b.habitList { add(groups.contains(.habits) ? .habits : nil) { [self] in habit(h, make: groups.contains(.habits)) } }
        }
        if groups.contains(.routines) { for r in b.routineList { add(.routines) { [self] in routine(r) } } }
        if groups.contains(.people) { for p in b.personList { add(.people) { [self] in person(p) } } }
        if groups.contains(.lists) { for l in b.plainLists { add(.lists) { [self] in list(l) } } }
        if groups.contains(.collections) {
            for l in b.thingLists { if let match = NebulaBackup.collectionMatch(l) { add(.collections) { [self] in collection(l, match) } } }
            for book in b.bookList { add(.collections) { [self] in self.book(book) } }
        }
        // Cards: one Mira tracker per name.
        if groups.contains(.trackers) {
            var seen = Set<String>()
            for c in b.trackerCards.sorted(by: { ($0.order ?? 0) < ($1.order ?? 0) }) {
                let first = seen.insert(NebulaBackup.trackerKey(c)).inserted
                add(first ? .trackers : nil) { [self] in tracker(c, counts: first) }
            }
        }
        // What Mira has no home for (Spotify and the like) waits in Inbox, whatever is switched on.
        for c in b.inboxCards { add(nil) { [self] in inboxCard(c) } }
        if groups.contains(.notes) {
            for n in b.noteList { add(.notes) { [self] in note(n) } }
            for r in b.referenceList { add(.notes) { [self] in reference(r) } }
        }
        if groups.contains(.chats) { for c in b.chatList { add(.chats) { [self] in chat(c) } } }
        // Tasks from an earlier import keep Mira's ids and everything else; only their order
        // within a project and milestone is put back to Nebula's, whatever is switched on.
        add(nil) { [self] in reorderExisting() }
        return out
    }

    /// Saves once and returns one Undo for everything this import made (the screen hands it to
    /// the toast, like every other command's). Throws when the save fails, so the screen never says "All in." for nothing saved.
    public func finish() throws -> Undo {
        for stamp in stamps { stamp() }
        stamps = []
        // People come in after tasks: a "Check in with …" task finds its person now.
        for case let e as Entry in ledger.created where (e.people ?? []).isEmpty { commands.linkCheckIn(e) }
        let filed = summary.total
        let message = filed == 0 && summary.reordered > 0 ? Self.reorderedWords(summary.reordered)
            : filed == 1 ? "Imported 1 thing from Nebula" : "Imported \(filed) things from Nebula"
        return try ledger.save(message)
    }

    /// Runs everything at once (tests, and small backups).
    public func run(_ groups: Set<NebulaGroup>) throws -> Undo {
        for s in steps(for: groups) { s.run() }
        return try finish()
    }

    /// Looks up covers for the collection things that came in without one, as adding a thing by
    /// hand does. `lookup` asks the thing's catalogue and returns a cover ref, or nil.
    @discardableResult
    public func fetchCovers(_ lookup: (CoverJob) async -> String?) async -> Int {
        await commands.fetchCovers(coverJobs, lookup)
    }

    // MARK: Groups

    static func key(_ s: String?) -> String { (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    private func alreadyIn(_ id: String?) -> Bool {
        guard let id else { return false }
        return existing[id] != nil
    }

    private func found<T: PersistentModel>(_ t: T.Type, _ id: String?) -> T? {
        guard let id else { return nil }
        return existing[id] as? T
    }

    /// Something Mira made: kept for Undo, filed under its Nebula id, counted in its group.
    private func made<T: PersistentModel>(_ model: T, _ nebula: ReferenceWritableKeyPath<T, String?>, from nebulaID: String?,
                                           group: NebulaGroup?) {
        ledger.made(model)
        if let id = Self.id(of: model) { madeIDs.append(id) }
        if let nebulaID {
            model[keyPath: nebula] = nebulaID
            existing[nebulaID] = model
        }
        if let group { summary.filed[group, default: 0] += 1 }
    }

    private static func id(of model: any PersistentModel) -> UUID? {
        switch model {
        case let m as Entry: m.id
        case let m as Area: m.id
        case let m as Project: m.id
        case let m as Milestone: m.id
        case let m as Habit: m.id
        case let m as Routine: m.id
        case let m as Person: m.id
        case let m as MasterList: m.id
        case let m as LibraryCollection: m.id
        case let m as CollectionItem: m.id
        case let m as Tracker: m.id
        case let m as Page: m.id
        default: nil
        }
    }

    /// Something she already had, matched by name: it gets the Nebula id if it has none, so the
    /// next import knows it, and Undo takes that back.
    private func matched<T: PersistentModel>(_ model: T, _ nebula: ReferenceWritableKeyPath<T, String?>, to nebulaID: String?) {
        guard let nebulaID else { return }
        existing[nebulaID] = model
        guard model[keyPath: nebula] == nil else { return }
        model[keyPath: nebula] = nebulaID
        ledger.revert { model[keyPath: nebula] = nil }
    }

    private func day(_ d: Date?) -> LocalDay? { d.map { LocalDay($0, calendar: calendar) } }

    private func minute(_ d: Date) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: d)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// A title, without a leading ✅ (`withoutDoneMark`).
    private func name(_ s: String?) -> String { clean(s).withoutDoneMark }
    private func clean(_ s: String?) -> String { (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }

    private func area(_ a: NebulaBackup.Area, make: Bool) {
        guard let id = a.id else { return }
        if let existing = found(Area.self, id) { areaByNebula[id] = existing; return }
        let name = clean(a.name)
        guard !name.isEmpty else { return }
        // Same name as an area she already has in Mira: use that one, nothing new.
        if let same = Queries(context).areas().first(where: { Self.key($0.name) == Self.key(name) }) {
            areaByNebula[id] = same
            matched(same, \.nebulaID, to: id)
            return
        }
        guard make, let area = commands.makeArea(name) else { return }
        made(area, \.nebulaID, from: id, group: .areas)
        areaByNebula[id] = area
    }

    private func linkExisting(goal g: NebulaBackup.Goal) {
        if let id = g.id, let p = found(Project.self, id) { projectByNebula[id] = p }
    }

    private func project(_ g: NebulaBackup.Goal) {
        guard let id = g.id else { return }
        if found(Project.self, id) != nil { linkExisting(goal: g); return }
        let title = name(g.title)
        let area = g.area.flatMap { areaByNebula[$0] }
        // A project she already has by this name in the same area is the same project.
        if let same = Queries(context).projects().first(where: { Self.key($0.title) == Self.key(title) && $0.area === area }) {
            projectByNebula[id] = same
            matched(same, \.nebulaID, to: id)
            return
        }
        let status: ProjectStatus = switch Self.key(g.status) {
        case "done", "completed", "achieved": .done
        case "paused", "onhold", "on_hold": .paused
        case "someday", "later": .someday
        default: .active
        }
        guard let p = try? commands.makeProject(title: title, why: clean(g.notes), deadline: day(g.targetDate), area: area) else { return }
        p.status = status
        p.isFocus = g.pinned == true
        p.sortOrder = Double(g.order ?? 0)
        if let created = g.createdAt { p.createdAt = created }
        if status == .done { p.finishedAt = p.updatedAt }
        made(p, \.nebulaID, from: id, group: .projects)
        projectByNebula[id] = p
    }

    private func milestone(_ m: NebulaBackup.Milestone) {
        guard let id = m.id, let goal = m.goal, let p = projectByNebula[goal] else { return }
        if let existing = found(Milestone.self, id) { milestoneByNebula[id] = existing; return }
        guard let ms = try? commands.makeMilestone(name(m.title), to: p, day: day(m.dueDate)) else { return }
        ms.isDone = m.isDone == true
        made(ms, \.nebulaID, from: id, group: nil)
        summary.milestones += 1
        milestoneByNebula[id] = ms
    }

    private func task(_ t: NebulaBackup.Task, done: Bool) {
        guard let id = t.id, !alreadyIn(id) else { return }
        let when = t.scheduledAt ?? t.dueDate
        let d = day(when) ?? (done ? day(t.completedAt) : nil)
        // A time only when one was set: midnight means "that day".
        let timed = t.scheduledAt.map { minute($0) != 0 } ?? false
        let project = t.goal.flatMap { projectByNebula[$0] }
        var draft = EntryDraft(kind: .task, title: name(t.title), body: clean(t.notes), day: d,
                               startMinute: timed ? t.scheduledAt.map(minute) : nil,
                               durationMinutes: timed && (t.durationMinutes ?? 0) > 0 ? t.durationMinutes : nil,
                               isAnytime: d == nil, project: project, milestone: t.milestone.flatMap { milestoneByNebula[$0] },
                               area: t.area.flatMap { areaByNebula[$0] } ?? project?.area)
        if done {
            draft.status = .done
            draft.doneAt = t.completedAt ?? when
        }
        guard let e = try? commands.makeEntry(draft) else { return }
        if let created = t.createdAt { e.createdAt = created }
        // Nebula's order inside its project and milestone, not the time it came in.
        e.sortOrder = nebulaOrder(t)
        made(e, \.nebulaID, from: id, group: done ? .doneTasks : .openTasks)
        // A repeating task with no day keeps its repeat and starts today.
        let repeats = !(t.recurrenceRule ?? "").trimmingCharacters(in: .whitespaces).isEmpty
        if let start = d ?? (repeats && !done ? today : nil), let rule = NebulaRecurrence.rules(t.recurrenceRule, start: start).first {
            e.dayISO = rule.start.iso
            e.repeatRule = rule.rule
            e.isAnytime = false
            occurrences(e, done: t.completedDates ?? [], skipped: t.excludedDates ?? [])
        }
    }

    /// Where a task sits in Nebula: its `order`, else its place in the file.
    private func nebulaOrder(_ t: NebulaBackup.Task) -> Double {
        if let o = t.order { return Double(o) }
        return Double(taskIndex[t.id ?? ""] ?? 0)
    }

    private lazy var taskIndex: [String: Int] = {
        var out: [String: Int] = [:]
        for (i, t) in (backup.tasks ?? []).enumerated() { if let id = t.id, out[id] == nil { out[id] = i } }
        return out
    }()

    /// Tasks from an earlier import whose order isn't Nebula's, with the order they should have.
    private func outOfOrder() -> [(Entry, Double)] {
        (backup.tasks ?? []).compactMap { t in
            guard let id = t.id, let e = existing[id] as? Entry else { return nil }
            let want = nebulaOrder(t)
            return e.sortOrder == want ? nil : (e, want)
        }
    }

    /// How many tasks a new import would put back in Nebula's order, for the review.
    public var tasksOutOfOrder: Int { outOfOrder().count }
    /// How many routines from an earlier import it would give back their steps, days and order.
    public var routinesOutOfStep: Int { routinesToFix().count }
    /// How many habits an earlier import made for what are only steps in this backup, which the
    /// repair archives: matched by Nebula id only, never by name, so a habit of her own stays.
    public var stepHabitsToArchive: Int { earlierStepHabits().count }

    /// What importing again would fix, for the review: "puts 3 tasks back in Nebula's order and
    /// gives 15 routines back their steps and days".
    public static func repairWords(tasks: Int, routines: Int, archives: Int = 0) -> String {
        var parts: [String] = []
        if tasks > 0 { parts.append("puts " + (tasks == 1 ? "1 task" : "\(tasks) tasks") + " back in Nebula’s order") }
        if routines > 0 { parts.append("gives " + (routines == 1 ? "1 routine its" : "\(routines) routines their") + " steps and days back") }
        if archives > 0 {
            parts.append(archives == 1 ? "archives 1 habit that is now a routine step, history kept" : "archives \(archives) habits that are now routine steps, history kept")
        }
        return parts.count < 3 ? parts.joined(separator: " and ")
            : parts.dropLast().joined(separator: ", ") + " and " + parts.last!
    }

    private func reorderExisting() {
        for (e, want) in outOfOrder() {
            let before = e.sortOrder
            e.sortOrder = want
            ledger.revert { e.sortOrder = before }
            summary.reordered += 1
        }
        fixRoutines()
    }

    // MARK: Routines

    /// Nebula habits used as a routine step. In Nebula every step is a habit; in Mira, under
    /// "Steps only" (astrid, Dec 21), they're steps inside each routine that uses them, with no
    /// streak, and the Habits page keeps only the habits that are no routine's step.
    private lazy var stepOnlyHabits: Set<String> = Set((backup.routineSteps ?? []).compactMap(\.habit))

    /// One routine as Nebula has it: its steps (a habit shared by several routines is a step in
    /// each), its days, its place in the day, and the days each step was checked.
    private struct RoutinePlan {
        var steps: [RoutineStep]
        var days: RoutineDays?
        var order: Double
        var checked: [(step: String, day: LocalDay)]
    }

    private func plan(_ r: NebulaBackup.Routine, at index: Int) -> RoutinePlan {
        let id = r.id ?? ""
        let rows = (backup.routineSteps ?? []).filter { $0.routine == id }.sorted { ($0.order ?? 0) < ($1.order ?? 0) }
        var steps: [RoutineStep] = []
        var checked: [(String, LocalDay)] = []
        for s in rows {
            guard let hid = s.habit else { continue }
            let title = name((backup.habits ?? []).first { $0.id == hid }?.title)
            guard !title.isEmpty else { continue }
            // The same id every import, so a second import rewrites rather than doubles, and
            // what she checked stays checked.
            let step = RoutineStep(id: Self.stableID("routine-step|" + (s.id ?? id + "|" + hid)), title: title)
            steps.append(step)
            var seen = Set<String>()
            for date in s.completedDates ?? [] {
                let d = LocalDay(date, calendar: calendar)
                if seen.insert(d.iso).inserted { checked.append((step.id.uuidString, d)) }
            }
        }
        let since = day(r.createdAt) ?? today
        let part = RoutineDays.part(of: name(r.title))
        return RoutinePlan(steps: steps, days: RoutineDays.nebula(r.recurrenceRule, since: since),
                           order: Double(part.rawValue * 1000 + index + 1), checked: checked)
    }

    /// A UUID that is always the same for the same words.
    static func stableID(_ s: String) -> UUID {
        var b = Array(SHA256.hash(data: Data(s.utf8)).prefix(16))
        b[6] = (b[6] & 0x0F) | 0x50
        b[8] = (b[8] & 0x3F) | 0x80
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }

    /// Routines from an earlier import whose steps, days or order aren't Nebula's.
    private func routinesToFix() -> [(Routine, RoutinePlan)] {
        backup.routineList.enumerated().compactMap { i, r in
            guard let id = r.id, let routine = existing[id] as? Routine, routine.deletedAt == nil, !madeHere.contains(routine.id) else { return nil }
            let p = plan(r, at: i)
            let same = routine.steps == p.steps && routine.days == p.days && routine.sortOrder == p.order
            return same && earlierStepHabits().isEmpty ? nil : (routine, p)
        }
    }

    /// Habits an earlier import made from Nebula habits that are only steps: archived, never
    /// deleted, so their history stays.
    private func earlierStepHabits() -> [Habit] {
        stepOnlyHabits.compactMap { existing[$0] as? Habit }.filter { $0.archivedAt == nil && $0.deletedAt == nil && !madeHere.contains($0.id) }
    }

    private var madeHere: Set<UUID> { Set(madeIDs) }

    private func fixRoutines() {
        let fixes = routinesToFix()
        for (routine, p) in fixes {
            let old = routine.steps
            let before = (routine.stepsData, routine.repeatData, routine.sortOrder)
            routine.steps = p.steps
            routine.days = p.days
            routine.sortOrder = p.order
            ledger.revert { routine.stepsData = before.0; routine.repeatData = before.1; routine.sortOrder = before.2 }
            // What she checked in Mira since the first import stays checked: the old step's
            // ticks move to the new step of the same name.
            let byTitle = Dictionary(p.steps.map { (Self.key($0.title), $0.id.uuidString) }, uniquingKeysWith: { a, _ in a })
            for o in old where !p.steps.contains(where: { $0.id == o.id }) {
                guard let new = byTitle[Self.key(o.title)] else { continue }
                for r in dayRecords.values where r.doneStepIDs.contains(o.id.uuidString) {
                    if let d = LocalDay(iso: r.dayISO) { tick(new, on: d) }
                }
            }
            for c in p.checked { tick(c.step, on: c.day) }
            summary.routinesFixed += 1
        }
        for h in earlierStepHabits() {
            let before = (h.archivedAt, h.routine)
            h.archivedAt = Date()
            h.routine = nil
            ledger.revert { h.archivedAt = before.0; h.routine = before.1 }
        }
    }

    private lazy var dayRecords: [String: DayRecord] = Dictionary(
        ((try? context.fetch(FetchDescriptor<DayRecord>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []).map { ($0.dayISO, $0) },
        uniquingKeysWith: { a, _ in a })

    /// Checks a step on a day, the way checking it in Mira would.
    private func tick(_ step: String, on d: LocalDay) {
        let r: DayRecord
        if let had = dayRecords[d.iso] {
            r = had
        } else {
            r = DayRecord(day: d)
            context.insert(r)
            ledger.made(r)
            dayRecords[d.iso] = r
        }
        guard !r.doneStepIDs.contains(step) else { return }
        r.doneStepIDs.append(step)
        ledger.revert { r.doneStepIDs.removeAll { $0 == step } }
        summary.stepDays += 1
    }

    /// "Gave 15 routines back their steps and days".
    public static func routinesFixedWords(_ n: Int) -> String {
        n == 1 ? "Gave 1 routine back its steps and days" : "Gave \(n) routines back their steps and days"
    }

    /// "Put 12 tasks back in Nebula's order".
    public static func reorderedWords(_ n: Int) -> String {
        n == 1 ? "Put 1 task back in Nebula’s order" : "Put \(n) tasks back in Nebula’s order"
    }

    private func occurrences(_ e: Entry, done: [Date], skipped: [Date]) {
        var seen = Set<String>()
        for (dates, isDone) in [(done, true), (skipped, false)] {
            for date in dates {
                let d = LocalDay(date, calendar: calendar)
                guard seen.insert(d.iso).inserted else { continue }
                let o = Occurrence(day: d, entry: e)
                if isDone { o.statusRaw = EntryStatus.done.rawValue; o.doneAt = date } else { o.isSkipped = true }
                context.insert(o)
                ledger.made(o)
            }
        }
    }

    private func event(_ ev: NebulaBackup.Event, group: NebulaGroup = .events) {
        guard let id = ev.id, !alreadyIn(id), let startDate = ev.startDate else { return }
        let allDay = ev.isAllDay == true || Self.key(ev.type) == "important_date"
        let start = LocalDay(startDate, calendar: calendar)
        var rules = NebulaRecurrence.rules(ev.recurrenceRule, start: start)
        let duration = ev.endDate.map { max(0, Int($0.timeIntervalSince(startDate) / 60)) }
        if rules.isEmpty { rules = [(RepeatRule.once, start)] }
        for (i, r) in rules.enumerated() {
            var draft = EntryDraft(kind: .event, title: name(ev.title), body: clean(ev.notes), day: r.start,
                                   startMinute: allDay ? nil : minute(startDate),
                                   durationMinutes: allDay ? nil : duration.flatMap { $0 > 0 ? min($0, 24 * 60) : nil },
                                   area: ev.area.flatMap { areaByNebula[$0] })
            if r.rule.repeats {
                var rule = r.rule
                rule.until = day(ev.recurrenceEndDate)
                draft.repeatRule = rule
            }
            guard let e = try? commands.makeEntry(draft) else { return }
            // Only the first one counts and carries the Nebula id; "1st and 15th" makes two.
            made(e, \.nebulaID, from: i == 0 ? id : nil, group: i == 0 ? group : nil)
            if r.rule.repeats { occurrences(e, done: [], skipped: ev.excludedDates ?? []) }
        }
    }

    private func habit(_ h: NebulaBackup.Habit, make: Bool) {
        guard let id = h.id else { return }
        // A step, not a habit: it comes in inside its routines (and an earlier import's habit
        // for it is archived when routines are fixed).
        if stepOnlyHabits.contains(id) { return }
        if let existing = found(Habit.self, id) { habitByNebula[id] = existing; return }
        let title = name(h.title)
        // A habit she already has by this name is the same habit: its history stays hers.
        if let same = Queries(context).habits(includeArchived: true).first(where: { Self.key($0.title) == Self.key(title) }) {
            habitByNebula[id] = same
            matched(same, \.nebulaID, to: id)
            return
        }
        guard make else { return }
        let start = day(h.createdAt) ?? today
        let rule = NebulaRecurrence.rules(h.recurrenceRule, start: start).first?.rule
        // Plain "weekly" names no day: once a week, any day, not the weekday it was made on.
        let rhythm: HabitRhythm = Self.key(h.recurrenceRule) == "weekly" ? .timesPerWeek(1) : HabitRhythm(repeat: rule, start: start)
        guard let habit = try? commands.makeHabit(title: title, rhythm: rhythm, startedOn: start) else { return }
        if let created = h.createdAt { habit.createdAt = created }
        made(habit, \.nebulaID, from: id, group: .habits)
        habitByNebula[id] = habit
        var seen = Set<String>()
        for date in h.completedDates ?? [] {
            let d = LocalDay(date, calendar: calendar)
            guard seen.insert(d.iso).inserted else { continue }
            let log = HabitLog(day: d, habit: habit)
            context.insert(log)
            ledger.made(log)
            summary.habitDays += 1
        }
    }

    private func routine(_ r: NebulaBackup.Routine) {
        guard let id = r.id, !alreadyIn(id) else { return }
        let title = name(r.title)
        if let same = Queries(context).routines().first(where: { Self.key($0.title) == Self.key(title) }) {
            matched(same, \.nebulaID, to: id)
            return
        }
        let index = backup.routineList.firstIndex { $0.id == id } ?? 0
        let p = plan(r, at: index)
        guard let routine = try? commands.makeRoutine(title: title, timeMinute: r.scheduledTime.map(minute), steps: p.steps) else { return }
        routine.days = p.days
        routine.sortOrder = p.order
        made(routine, \.nebulaID, from: id, group: .routines)
        summary.routineSteps += p.steps.count
        for c in p.checked { tick(c.step, on: c.day) }
    }

    private func person(_ p: NebulaBackup.Person) {
        guard let id = p.id, !alreadyIn(id) else { return }
        let name = clean(p.name)
        // Someone she already has (the same name) is the same person: no second Zoya.
        if let same = ((try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? [])
            .first(where: { Self.key($0.name) == Self.key(name) }) {
            matched(same, \.nebulaID, to: id)
            return
        }
        var about: [String] = []
        if !clean(p.relationship).isEmpty { about.append(clean(p.relationship)) }
        if !clean(p.notes).isEmpty { about.append(clean(p.notes)) }
        if let n = p.checkInCadenceDays, n > 0 { about.append(n == 7 ? "Check in every week." : "Check in every \(n) days.") }
        let birthday = p.birthday.map { b -> MonthDay in
            let c = calendar.dateComponents([.year, .month, .day], from: b)
            return MonthDay(month: c.month ?? 1, day: c.day ?? 1, year: (c.year ?? 1) > 1900 ? c.year : nil)
        }
        guard let person = try? commands.makePerson(name: name, birthday: birthday, about: about.joined(separator: "\n")) else { return }
        made(person, \.nebulaID, from: id, group: .people)
    }

    private func list(_ l: NebulaBackup.List) {
        guard let id = l.id, !alreadyIn(id) else { return }
        let title = clean(l.title)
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
            let before = same.lines
            same.lines += (open + done).filter { !same.lines.contains($0) }
            ledger.revert { same.lines = before }
            matched(same, \.nebulaID, to: id)
            summary.filed[.lists, default: 0] += 1
            return
        }
        guard let list = try? commands.makeList(title, lines: open + done) else { return }
        made(list, \.nebulaID, from: id, group: .lists)
    }

    private var collectionByKey: [String: LibraryCollection] = [:]

    /// A list of things as a collection: books, anime, films and shows with their catalogue,
    /// anything else a photo list. One she already has by that name gets the items it lacks.
    /// Things are tagged with the collection's own tags, never the old status field: done ones
    /// get its finish tag (library-architect 1).
    private func collection(_ l: NebulaBackup.List, _ match: SourceMatch) {
        guard let id = l.id, !alreadyIn(id) else { return }
        let title = clean(l.title)
        let key = Self.key(title)
        let shelf: LibraryCollection
        if let s = collectionByKey[key] ?? Queries(context).collections().first(where: { Self.key($0.title) == key }) {
            shelf = s
            matched(s, \.nebulaID, to: id)
        } else if let s = try? commands.makeCollection(title: title, source: match.source, type: match.type) {
            made(s, \.nebulaID, from: id, group: nil)
            shelf = s
        } else { return }
        collectionByKey[key] = shelf
        summary.filed[.collections, default: 0] += 1
        // Matched on the words alone: "🎓 A Novel" is the same thing as "A Novel".
        var have = Set((shelf.items ?? []).filter { $0.deletedAt == nil }.map { Self.key(ThingTitle.lookup($0.title)) })
        let items = (backup.listItems ?? []).filter { $0.list == id }.sorted { ($0.order ?? 0) < ($1.order ?? 0) }
        for i in items {
            let (name, creator) = ThingTitle.split(clean(i.title), type: match.type)
            guard !name.isEmpty, have.insert(Self.key(ThingTitle.lookup(name))).inserted else { continue }
            let done = i.isDone == true
            let tags = done ? (ThingRules.tagsOnFinish([], start: shelf.startTag, finish: shelf.finishTag) ?? []) : []
            guard let item = try? commands.makeItem(name, creator: creator, to: shelf, tags: tags) else { continue }
            item.itemTypeRaw = match.type.rawValue
            item.note = clean(i.noteText)
            item.link = clean(i.linkURL).isEmpty ? nil : clean(i.linkURL)
            if done { item.finishedAt = Date() }
            made(item, \.nebulaID, from: i.id, group: nil)
            wantsCover(item, source: shelf.source, type: match.type)
        }
    }

    private var readingShelf: LibraryCollection?

    private func book(_ b: NebulaBackup.Book) {
        guard let id = b.id, !alreadyIn(id) else { return }
        let title = clean(b.title)
        let shelf: LibraryCollection
        if let s = readingShelf {
            shelf = s
        } else if let s = Queries(context).collections().first(where: { c in
            // Her Nebula books go on her reading shelf, not into a "Books to read" list just made.
            !collectionByKey.values.contains { $0 === c }
                && (c.itemType == .book || Self.key(c.title) == "reading" || Self.key(c.title) == "books") }) {
            shelf = s
        } else if let s = try? commands.makeCollection(title: "Reading", source: .openLibrary, type: .book) {
            made(s, \.nebulaID, from: nil, group: nil)
            shelf = s
        } else { return }
        readingShelf = shelf
        // Reading takes the collection's start tag, finished its finish tag (library-architect 1).
        var tags: [String] = []
        var started: Date?
        var finished: Date?
        switch Self.key(b.statusRaw) {
        case "finished", "done", "read":
            tags = ThingRules.tagsOnFinish([], start: shelf.startTag, finish: shelf.finishTag) ?? []
            finished = Date()
        case "reading", "current", "inprogress", "in_progress":
            tags = ThingRules.tagsOnStart([], start: shelf.startTag, finish: shelf.finishTag) ?? []
            started = Date()
        default: break
        }
        let cover = Self.coverRef(clean(b.coverURL))
        guard let item = try? commands.makeItem(title, creator: clean(b.author).isEmpty ? nil : clean(b.author), to: shelf,
                                                tags: tags, coverRef: cover) else { return }
        item.itemTypeRaw = ItemType.book.rawValue
        item.startedAt = started
        item.finishedAt = finished
        if let pages = b.pageCount, pages > 0 { item.total = Double(pages) }
        made(item, \.nebulaID, from: id, group: .collections)
        if cover == nil { wantsCover(item, source: .openLibrary, type: .book) }
    }

    /// A cover URL from the backup, in the form the Library reads ("url:https://…").
    static func coverRef(_ url: String) -> String? {
        guard url.lowercased().hasPrefix("https://") else { return nil }
        return "url:" + url
    }

    private func wantsCover(_ item: CollectionItem, source: CollectionSource, type: ItemType) {
        guard item.coverRef == nil, source != .photoList else { return }
        coverJobs.append(CoverJob(itemID: item.id, title: ThingTitle.lookup(item.title), creator: item.creator, source: source, type: type))
    }

    private var trackerByName: [String: Tracker] = [:]

    private func tracker(_ c: NebulaBackup.Card, counts: Bool) {
        guard let id = c.id, !alreadyIn(id) else { return }
        let name = clean(c.name).isEmpty ? clean(c.title) : clean(c.name)
        let key = NebulaBackup.trackerKey(c)
        let setup = Self.trackerSetup(c)
        let t: Tracker
        // Two cards with one name ("Reading" twice) become one tracker with both histories; one
        // she already has by that name too, but only when it's set up the same way (a yes/no
        // "Mood" never takes faces).
        if let same = trackerByName[key] ?? Queries(context).trackers().first(where: {
            Self.key($0.name) == key && $0.config.resolvedMode == setup.config.resolvedMode && $0.config.check == setup.config.check }) {
            t = same
            matched(same, \.nebulaID, to: id)
            if counts { summary.filed[.trackers, default: 0] += 1 }
        } else {
            guard let made = try? commands.makeTracker(name: name, config: setup.config, unit: setup.unit, goal: setup.goal,
                                                       kind: setup.kind) else { return }
            t = made
            self.made(made, \.nebulaID, from: id, group: counts ? .trackers : nil)
        }
        trackerByName[key] = t
        // A day the tracker already has a log for keeps hers.
        var days = Set((t.logs ?? []).filter { $0.deletedAt == nil }.map(\.dayISO))
        for entry in (backup.cardEntries ?? []).filter({ $0.card == id }) {
            guard let date = entry.date else { continue }
            let d = LocalDay(date, calendar: calendar)
            guard days.insert(d.iso).inserted else { continue }
            let label = [entry.title, entry.text].map(clean).first { !$0.isEmpty }
            let log = TrackerLog(day: d, value: entry.number ?? 0, label: label, tracker: t)
            log.note = clean(entry.note).isEmpty ? nil : clean(entry.note)
            log.createdAt = date
            context.insert(log)
            ledger.made(log)
            summary.trackerLogs += 1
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
        let body = [c.subtitle, c.note].map(clean).filter { !$0.isEmpty }.joined(separator: "\n")
        guard let e = try? commands.makeEntry(EntryDraft(kind: .task, title: NebulaBackup.inboxTitle(c), body: body, state: .inbox)) else { return }
        made(e, \.nebulaID, from: id, group: nil)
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
            let page = commands.makePage(on: d, paper: "lined")
            page.drawing = drawing
            // Its words come too, so they show and can be searched: typed boxes as the page's
            // text, the handwriting Nebula read as its lines.
            if !blocks.boxText.isEmpty { page.typedText = blocks.boxText }
            if let created = n.createdAt { page.createdAt = created; page.updatedAt = created }
            made(page, \.nebulaID, from: id, group: .notes)
            summary.handwritten += 1
            for (i, words) in blocks.inkLines.enumerated() {
                let line = CaptureLine(text: words, order: i, page: page)
                context.insert(line)
                ledger.made(line)
            }
            return
        }
        guard let e = try? commands.makeEntry(EntryDraft(kind: .note, title: title.isEmpty ? String(text.prefix(60)) : title,
                                                         body: text, area: n.area.flatMap { areaByNebula[$0] })) else { return }
        if let created = n.createdAt { e.createdAt = created }
        made(e, \.nebulaID, from: id, group: .notes)
    }

    private func reference(_ r: NebulaBackup.Reference) {
        guard let id = r.id, !alreadyIn(id) else { return }
        let title = clean(r.title).isEmpty ? clean(r.url) : clean(r.title)
        let body = [clean(r.url), clean(r.notes)].filter { !$0.isEmpty }.joined(separator: "\n")
        guard let e = try? commands.makeEntry(EntryDraft(kind: .note, title: title, body: body)) else { return }
        made(e, \.nebulaID, from: id, group: .notes)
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
        guard let e = try? commands.makeEntry(EntryDraft(kind: .note, title: clean(c.title).isEmpty ? "Chat from Nebula" : clean(c.title),
                                                         body: lines.joined(separator: "\n\n"), topic: "Nebula chats")) else { return }
        if let created = c.createdAt { e.createdAt = created }
        made(e, \.nebulaID, from: id, group: .chats)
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

extension Queries {
    /// Something in Mira came from Nebula (Settings › Data says "Nebula imported").
    public func hasNebulaImport() -> Bool {
        func any<T: PersistentModel>(_ p: Predicate<T>) -> Bool {
            var d = FetchDescriptor<T>(predicate: p)
            d.fetchLimit = 1
            return ((try? context.fetchCount(d)) ?? 0) > 0
        }
        if any(#Predicate<Area> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        if any(#Predicate<Entry> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        if any(#Predicate<Project> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        if any(#Predicate<Habit> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        if any(#Predicate<Person> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        if any(#Predicate<CollectionItem> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        if any(#Predicate<Page> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        if any(#Predicate<Routine> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        if any(#Predicate<MasterList> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        if any(#Predicate<LibraryCollection> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        if any(#Predicate<Tracker> { $0.nebulaID != nil && $0.deletedAt == nil }) { return true }
        return false
    }
}
