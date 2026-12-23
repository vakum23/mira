import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

/// The groups the review shows, in its order. Everything is on to start: it's her own file.
public enum MiraGroup: String, CaseIterable, Sendable, Hashable {
    case areas, projects, tasks, events, habits, routines, people, lists, collections, trackers, inbox, notes, pages, days, calendars, learned
}

/// Settings › Data › Import a Mira file: a backup Mira wrote, or a file written by hand or with
/// Claude (Design/import/mira-format.md).
///
/// It only ever adds. Something already in Mira (by id, then by name) is left exactly as it is; a
/// project, list, collection, habit or tracker she already has gets only the milestones, lines,
/// things and logged days it lacks. Something in Trash with the same id comes back out. Records are
/// made through the commands' inserting half, as the Nebula import does, and saved once.
///
/// In a backup a missing field means empty, so what comes back is exactly what was written. In a
/// file written by hand it means "the usual": no date is Anytime, a habit starts today.
@MainActor
public final class MiraFileImporter {
    typealias File = MiraFile

    public let file: MiraFile
    private let commands: Commands
    private let context: ModelContext
    private let today: LocalDay
    private let now = Date()
    private let ledger: ImportLedger

    /// Things that couldn't be read or can't come in, with why.
    public private(set) var unreadable: [MiraNote]
    /// Keys Mira doesn't know.
    public let unknown: [MiraNote]
    /// Names that match nothing, and other small things that come in changed.
    public private(set) var changed: [MiraNote] = []

    /// One task, event, note or Inbox line, with its section. `words` when it was only words.
    private struct Row {
        let group: MiraGroup
        var item: File.Item
        var words: (line: String, read: ParsedLine)?
    }
    private var rows: [Row] = []

    private let areas: MiraMatches<Area>
    private let people: MiraMatches<Person>
    private let projects: MiraMatches<Project>
    private let habits: MiraMatches<Habit>
    private let routines: MiraMatches<Routine>
    private let lists: MiraMatches<MasterList>
    private let shelves: MiraMatches<LibraryCollection>
    private let trackers: MiraMatches<Tracker>
    private let entries: MiraMatches<Entry>
    private let pages: MiraMatches<Page>
    private let days: MiraMatches<DayRecord>
    private let calendars: MiraMatches<CalendarLink>
    private let rules: MiraMatches<FilingRule>
    private let actions: MiraMatches<MiraAction>

    /// Milestones and collection things by the id the file gives them, once they're in Mira.
    private var milestoneByID: [String: Milestone] = [:]
    private var thingByID: [String: CollectionItem] = [:]
    /// Ids in the file that became another id, because the thing was in Mira already.
    private var renamed: [UUID: UUID] = [:]

    public init(_ reading: MiraReading, commands: Commands, today: LocalDay) {
        file = reading.file
        unreadable = reading.unreadable
        unknown = reading.unknown
        self.commands = commands
        context = commands.context
        self.today = today
        ledger = ImportLedger(commands)

        let context = commands.context
        func store<T: PersistentModel>(_ t: T.Type) -> [T] { (try? context.fetch(FetchDescriptor<T>())) ?? [] }
        let f = reading.file

        areas = MiraMatches(f.areas.map { ($0.id, $0.name) }, section: "areas", store: store(Area.self),
                            id: \.id, name: \.name, isLive: { $0.deletedAt == nil }, rank: { _, a in a.archivedAt == nil ? 0 : 1 })
        people = MiraMatches(f.people.map { ($0.id, $0.name) }, section: "people", store: store(Person.self),
                             id: \.id, name: \.name, isLive: { $0.deletedAt == nil })
        let areas = areas
        projects = MiraMatches(f.projects.map { ($0.id, $0.title) }, section: "projects", store: store(Project.self),
                               id: \.id, name: \.title, isLive: { $0.deletedAt == nil },
                               rank: { i, p in p.area === areas.already(f.projects[i].area) ? 0 : 1 })
        habits = MiraMatches(f.habits.map { ($0.id, $0.title) }, section: "habits", store: store(Habit.self),
                             id: \.id, name: \.title, isLive: { $0.deletedAt == nil }, rank: { _, h in h.archivedAt == nil ? 0 : 1 })
        routines = MiraMatches(f.routines.map { ($0.id, $0.title) }, section: "routines", store: store(Routine.self),
                               id: \.id, name: \.title, isLive: { $0.deletedAt == nil })
        lists = MiraMatches(f.lists.map { ($0.id, $0.title) }, section: "lists", store: store(MasterList.self),
                            id: \.id, name: \.title, isLive: { $0.deletedAt == nil })
        shelves = MiraMatches(f.collections.map { ($0.id, $0.title) }, section: "collections", store: store(LibraryCollection.self),
                              id: \.id, name: \.title, isLive: { $0.deletedAt == nil })
        trackers = MiraMatches(f.trackers.map { ($0.id, $0.name) }, section: "trackers", store: store(Tracker.self),
                               id: \.id, name: \.name, isLive: { $0.deletedAt == nil })

        var rows: [Row] = []
        rows += f.tasks.map { Row(group: .tasks, item: $0) }
        rows += f.events.map { Row(group: .events, item: $0) }
        rows += f.notes.map { Row(group: .notes, item: $0) }
        let q = Queries(context)
        let reader = ParseContext(pageDay: today, projects: q.projects().map(\.title), habits: q.habits().map(\.title))
        for line in f.inbox {
            switch line {
            case .full(let item): rows.append(Row(group: .inbox, item: item))
            case .words(let s):
                let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty else { continue }
                let read = RuleParser.parse(t, context: reader)
                var item = File.Item()
                item.title = read.title.isEmpty ? t : read.title
                item.date = read.day.map(MiraDate.init)
                rows.append(Row(group: .inbox, item: item, words: (t, read)))
            }
        }
        self.rows = rows
        // An event has to be on a day.
        let dateless = Set(rows.indices.filter { rows[$0].group == .events && rows[$0].item.date == nil && !(f.isBackup && rows[$0].item.id != nil) })
        let projects = projects
        entries = MiraMatches(rows.map { ($0.item.id, $0.item.name) }, section: "entries", store: store(Entry.self),
                              id: \.id, name: \.title, isLive: { $0.deletedAt == nil }, merges: false, left: dateless) { i, e in
            let r = rows[i]
            if r.words != nil { return e.state == .inbox ? 0 : e.day == r.item.date?.day ? 1 : nil }
            // The same title on the same day in the same project. A repeat with no day started on the
            // day it was brought in, so its day says nothing.
            guard e.day == r.item.date?.day || (r.item.date == nil && r.item.repeat != nil && e.isRepeating) else { return nil }
            let its = e.project.flatMap { $0.deletedAt == nil ? $0 : nil }
            guard its === projects.already(r.item.project) else { return nil }
            let kind = r.item.kind?.value ?? Self.kind(r.group)
            return (e.kind == kind ? 0 : 2) + (e.startMinute == (r.item.time?.minute ?? r.item.date?.minute) ? 0 : 1)
        }
        pages = MiraMatches(f.pages.map { ($0.id, $0.date?.day.iso ?? "") }, section: "pages", store: store(Page.self),
                            id: \.id, name: \.dayISO, isLive: { $0.deletedAt == nil }, merges: false) { i, p in
            (p.typedText ?? "") == (f.pages[i].text ?? "") && (p.drawing ?? Data()) == (f.pages[i].drawing ?? Data()) ? 0 : nil
        }
        days = MiraMatches(f.days.map { ($0.id, $0.date?.day.iso ?? "") }, section: "days", store: store(DayRecord.self),
                           id: \.id, name: \.dayISO, isLive: { $0.deletedAt == nil })
        calendars = MiraMatches(f.calendars.map { ($0.id, $0.calendar ?? $0.name) }, section: "calendars", store: store(CalendarLink.self),
                                id: \.id, name: \.ekIdentifier, isLive: { _ in true })
        rules = MiraMatches(f.learned.map { ($0.id, $0.words) }, section: "learned", store: store(FilingRule.self),
                            id: \.id, name: \.words, isLive: { $0.deletedAt == nil })
        actions = MiraMatches(f.miraDid.map { ($0.id, $0.what ?? "") }, section: "miraDid", store: store(MiraAction.self),
                              id: \.id, name: \.what, isLive: { _ in true }, merges: false) { i, a in
            f.miraDid[i].at.map { MiraMoment($0.date).text == MiraMoment(a.at).text } == true ? 0 : nil
        }

        for i in dateless.sorted() { unreadable.append(MiraNote("Event “\(rows[i].item.name)”", "it has no date")) }
        for i in entries.all.indices {
            if case .same = entries.all[i] {
                unreadable.append(MiraNote(Self.place(rows[i]), "another one in the file has the same id, and only the first comes in"))
            }
        }
        checkLinks()
    }

    private static func kind(_ g: MiraGroup) -> EntryKind { g == .events ? .event : g == .notes ? .note : .task }

    private static func place(_ r: Row) -> String {
        let what = switch r.group { case .events: "Event"; case .notes: "Note"; case .inbox: "Inbox line"; default: "Task" }
        return "\(what) “\(r.item.name)”"
    }

    /// Written by Mira's backup, so a missing field means empty.
    private func literal(_ id: String?) -> Bool { file.isBackup && id != nil }

    // MARK: What the review says

    /// Every name that matches nothing, in the file or in Mira. The thing still comes in.
    private func checkLinks() {
        func check<T>(_ place: String, _ ref: String?, _ what: String, _ all: MiraMatches<T>) {
            guard let ref, all.find(ref) == nil else { return }
            changed.append(Self.missing(place, ref, what))
        }
        for p in file.projects { check("Project “\(p.title)”", p.area, "area", areas) }
        for h in file.habits { check("Habit “\(h.title)”", h.routine, "routine", routines) }
        for r in file.routines {
            for h in r.habits ?? [] where habits.find(h) == nil {
                changed.append(MiraNote("Routine “\(r.title)”", "there's no habit called “\(h)” in the file or in Mira, so it comes in as a plain step"))
            }
            for case .full(let s) in r.steps { check("Routine “\(r.title)”", s.habit, "habit", habits) }
        }
        let milestones = Set(file.projects.flatMap(\.milestones).flatMap { [$0.id, $0.title] }.compactMap { $0.map(MiraMatches<Area>.key) })
        for (i, r) in rows.enumerated() {
            if case .left = entries.all[i] { continue }
            let place = Self.place(r)
            check(place, r.item.project, "project", projects)
            check(place, r.item.area, "area", areas)
            for p in r.item.people ?? [] { check(place, p, "person", people) }
            if let m = r.item.milestone, !milestones.contains(MiraMatches<Area>.key(m)), storeMilestone(m, in: projects.already(r.item.project)) == nil {
                changed.append(Self.missing(place, m, "milestone"))
            }
            if r.group == .tasks, !literal(r.item.id), r.item.time != nil, r.item.date == nil, r.item.repeat == nil {
                changed.append(MiraNote(place, "it has a time but no date, so it goes to Anytime without the time"))
            }
        }
        let things = Set(file.collections.flatMap(\.items).flatMap { i -> [String?] in
            switch i { case .words(let s): [s]; case .full(let t): [t.id, t.title] }
        }.compactMap { $0.map(MiraMatches<Area>.key) })
        for t in file.trackers {
            if let ref = t.item, !things.contains(MiraMatches<Area>.key(ref)), storeThing(ref) == nil {
                changed.append(Self.missing("Tracker “\(t.name)”", ref, "collection thing"))
            }
            if t.show?.value == .library { changed.append(MiraNote("Tracker “\(t.name)”", "it goes on Today, where Mira shows every tracker")) }
        }
        for p in file.pages { for l in p.lines { check("A line on the page for \(p.date?.day.iso ?? "")", l.became, "task", entries) } }
        for r in file.learned { check("What Mira learned from “\(r.example ?? r.words)”", r.project, "project", projects) }
    }

    private static func missing(_ place: String, _ ref: String, _ what: String) -> MiraNote {
        let named = UUID(uuidString: ref) == nil ? "there's no \(what) called “\(ref)” in the file or in Mira" : "the \(what) it belongs to isn't in the file or in Mira"
        return MiraNote(place, named + ", so it comes in without it")
    }

    /// What each group would bring in now. Something already in Mira counts only when it gains
    /// something, so a second import counts nothing.
    public func counts() -> [MiraGroup: Int] {
        func n<T>(_ all: MiraMatches<T>, _ isLive: (T) -> Bool, gains: (Int, T) -> Bool = { _, _ in false }) -> Int {
            all.all.enumerated().filter { i, m in
                switch m {
                case .new: true
                case .mira(let t): !isLive(t) || gains(i, t)
                case .same, .left: false
                }
            }.count
        }
        func rowCount(_ g: MiraGroup) -> Int {
            entries.all.enumerated().filter { i, m in
                guard rows[i].group == g else { return false }
                switch m {
                case .new: return true
                case .mira(let e): return e.deletedAt != nil
                case .same, .left: return false
                }
            }.count
        }
        return [
            .areas: n(areas, { $0.deletedAt == nil }) { i, a in visionToAdd(file.areas[i], a) != nil },
            .projects: n(projects, { $0.deletedAt == nil }) { i, p in milestones(file.projects[i], p).contains(where: \.adds) },
            .tasks: rowCount(.tasks), .events: rowCount(.events), .notes: rowCount(.notes), .inbox: rowCount(.inbox),
            .habits: n(habits, { $0.deletedAt == nil }) { i, h in !newLogs(file.habits[i], h).isEmpty },
            .routines: n(routines, { $0.deletedAt == nil }),
            .people: n(people, { $0.deletedAt == nil }),
            .lists: n(lists, { $0.deletedAt == nil }) { i, l in !newLines(file.lists[i], l).isEmpty },
            .collections: n(shelves, { $0.deletedAt == nil }) { i, c in things(file.collections[i], c).contains(where: \.adds) },
            .trackers: n(trackers, { $0.deletedAt == nil }) { i, t in !newLogs(file.trackers[i], t).isEmpty },
            .pages: n(pages, { $0.deletedAt == nil }),
            .days: n(days, { $0.deletedAt == nil }),
            .calendars: n(calendars, { _ in true }),
            .learned: n(rules, { $0.deletedAt == nil }) + n(actions, { _ in true }),
        ]
    }

    /// Everything in the file is already in Mira.
    public var everythingAlreadyIn: Bool {
        let any = !rows.isEmpty || [areas.all.count, projects.all.count, habits.all.count, routines.all.count, people.all.count,
                                    lists.all.count, shelves.all.count, trackers.all.count, pages.all.count, days.all.count,
                                    calendars.all.count, rules.all.count, actions.all.count].contains { $0 > 0 }
        return any && counts().values.allSatisfy { $0 == 0 }
    }

    // MARK: Import

    public struct Summary: Equatable, Sendable {
        public var filed: [MiraGroup: Int] = [:]
        public var milestones = 0, doneTasks = 0, habitDays = 0, things = 0, trackerLogs = 0, handwritten = 0
        public var total: Int { filed.values.reduce(0, +) }
        public init() {}
    }
    public private(set) var summary = Summary()
    public private(set) var coverJobs: [CoverJob] = []

    /// The steps for the chosen groups, in an order where links resolve. Nothing is saved until
    /// `finish()`.
    public func steps(for on: Set<MiraGroup>) -> [ImportStep] {
        ledger.begin()
        var out: [ImportStep] = []
        func add(_ g: MiraGroup, _ n: Int, _ run: @escaping (Int) -> Void) {
            guard on.contains(g) else { return }
            for i in 0..<n { out.append(ImportStep { run(i) }) }
        }
        add(.areas, areas.all.count) { [self] in area($0) }
        add(.people, people.all.count) { [self] in person($0) }
        add(.projects, projects.all.count) { [self] in project($0) }
        add(.habits, habits.all.count) { [self] in habit($0) }
        add(.routines, routines.all.count) { [self] in routine($0) }
        if on.contains(.habits) { add(.habits, habits.all.count) { [self] in joinRoutine($0) } }
        add(.lists, lists.all.count) { [self] in list($0) }
        add(.collections, shelves.all.count) { [self] in shelf($0) }
        add(.trackers, trackers.all.count) { [self] in tracker($0) }
        for i in rows.indices where on.contains(rows[i].group) { out.append(ImportStep { [self] in entry(i) }) }
        add(.pages, pages.all.count) { [self] in page($0) }
        add(.days, days.all.count) { [self] in day($0) }
        add(.calendars, calendars.all.count) { [self] in deviceCalendar($0) }
        add(.learned, rules.all.count) { [self] in rule($0) }
        add(.learned, actions.all.count) { [self] in action($0) }
        return out
    }

    /// Saves once and returns one Undo for all of it. Throws when the save fails, with nothing changed.
    public func finish() throws -> Undo {
        let n = summary.total
        return try ledger.save(n == 1 ? "Imported 1 thing" : "Imported \(n) things")
    }

    /// Runs everything at once (tests, and small files).
    public func run(_ groups: Set<MiraGroup> = Set(MiraGroup.allCases)) throws -> Undo {
        for s in steps(for: groups) { s.run() }
        return try finish()
    }

    // MARK: Making things

    private func clean(_ s: String?) -> String { (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
    /// A command won't make something with no name; a backup may hold one, and its name is put right after.
    private func named(_ s: String?) -> String { clean(s).isEmpty ? "Untitled" : clean(s) }
    private func count(_ g: MiraGroup) { summary.filed[g, default: 0] += 1 }

    private func made(_ m: any PersistentModel) { ledger.made(m) }

    /// Something matched: out of Trash if that's where it was. Says whether it was.
    private func untrash<T: PersistentModel>(_ m: T, _ deleted: ReferenceWritableKeyPath<T, Date?>) -> Bool {
        guard let was = m[keyPath: deleted] else { return false }
        m[keyPath: deleted] = nil
        ledger.revert { m[keyPath: deleted] = was }
        return true
    }

    private func remember(_ i: Int, _ ids: [UUID?], is id: UUID) {
        if let from = ids[i], from != id { renamed[from] = id }
    }

    // Areas and people

    /// Her words for an area that aren't a note in it yet.
    private func visionToAdd(_ a: File.Area, _ area: Area?) -> String? {
        let words = clean(a.vision)
        guard !words.isEmpty else { return nil }
        let has = (area?.entries ?? []).contains { $0.deletedAt == nil && $0.kind == .note && clean($0.body) == words }
        return has ? nil : words
    }

    private func area(_ i: Int) {
        let a = file.areas[i]
        let area: Area
        var adds = false
        if let have = areas.model(i) {
            area = have
            adds = untrash(have, \.deletedAt)
        } else {
            guard case .new = areas.all[i], let new = commands.makeArea(named(a.name)) else { return }
            area = new
            made(new)
            areas.made(i, new)
            if let id = areas.ids[i] { new.id = id }
            if literal(a.id) { new.name = a.name }
            if let o = a.order { new.sortOrder = o }
            new.archivedAt = a.archived?.date
            new.nebulaID = a.nebula
            adds = true
        }
        remember(i, areas.ids, is: area.id)
        if let words = visionToAdd(a, area),
           let note = try? commands.makeEntry(EntryDraft(kind: .note, title: "\(area.name) vision", body: words, area: area)) {
            made(note)
            adds = true
        }
        if adds, !isRepeat(areas, i) { count(.areas) }
    }

    /// The same thing written twice in the file: it counts once.
    private func isRepeat<T>(_ all: MiraMatches<T>, _ i: Int) -> Bool { if case .same = all.all[i] { true } else { false } }

    private func person(_ i: Int) {
        let p = file.people[i]
        if let have = people.model(i) {
            if untrash(have, \.deletedAt) { count(.people) }
            remember(i, people.ids, is: have.id)
            return
        }
        guard case .new = people.all[i] else { return }
        var about = p.about ?? ""
        if !literal(p.id) {
            var parts = [clean(p.role), clean(p.about)].filter { !$0.isEmpty }
            if let n = p.checkInEvery, n > 0, about.range(of: "check in every", options: .caseInsensitive) == nil {
                parts.append(n == 1 ? "Check in every day." : n == 7 ? "Check in every week." : "Check in every \(n) days.")
            }
            about = parts.joined(separator: "\n")
        }
        guard let person = try? commands.makePerson(name: named(p.name), birthday: p.birthday?.day, about: about) else { return }
        made(person)
        people.made(i, person)
        if let id = people.ids[i] { person.id = id }
        if literal(p.id) { person.name = p.name }
        person.contactID = p.contact
        if let c = p.created { person.createdAt = c.date }
        if let o = p.order { person.sortOrder = o }
        person.nebulaID = p.nebula
        count(.people)
    }

    // Projects

    private func milestones(_ p: File.Project, _ project: Project?) -> [MiraKid<Milestone>] {
        matchKids(p.milestones.map { (MiraFileID.uuid($0.id, section: "milestones|" + p.title, name: $0.title), MiraMatches<Area>.key($0.title)) },
                  have: project?.milestones ?? [], id: \.id, name: { MiraMatches<Area>.key($0.title) }, isLive: { $0.deletedAt == nil })
    }

    private func project(_ i: Int) {
        let p = file.projects[i]
        let project: Project
        var adds = false
        let kids: [MiraKid<Milestone>]
        if let have = projects.model(i) {
            project = have
            adds = untrash(have, \.deletedAt)
            kids = milestones(p, have)
        } else {
            guard case .new = projects.all[i],
                  let new = try? commands.makeProject(title: named(p.title), why: p.why ?? "", deadline: p.deadline?.day,
                                                      deadlineKind: p.deadlineKind?.value, area: areas.model(for: p.area)) else { return }
            project = new
            made(new)
            projects.made(i, new)
            if let id = projects.ids[i] { new.id = id }
            new.doneMeans = p.doneMeans ?? ""
            new.status = p.status?.value ?? .active
            new.isFocus = p.focus ?? false
            new.links = p.links ?? []
            // After the others, unless the file says where.
            new.sortOrder = p.order ?? ((Queries(context).projects().filter { $0 !== new }.map(\.sortOrder).max() ?? 0) + 1)
            if let c = p.created { new.createdAt = c.date }
            if let u = p.updated { new.updatedAt = u.date }
            new.finishedAt = p.finished?.date
            new.nebulaID = p.nebula
            if literal(p.id) {
                new.title = p.title
                new.deadlineKind = p.deadlineKind?.value
            } else if new.status == .done, new.finishedAt == nil {
                new.finishedAt = now
            }
            adds = true
            kids = p.milestones.map { _ in .new }
        }
        remember(i, projects.ids, is: project.id)
        for (m, kid) in zip(p.milestones, kids) {
            let ms: Milestone
            switch kid {
            case .have(let have): ms = have
            case .trashed(let have):
                ms = have
                adds = untrash(have, \.deletedAt) || adds
            case .new:
                guard let new = try? commands.makeMilestone(named(m.title), to: project, day: m.date?.day) else { continue }
                ms = new
                made(new)
                if let id = MiraFileID.uuid(m.id, section: "milestones|" + p.title, name: m.title) { new.id = id }
                new.isDone = m.done ?? false
                if literal(m.id) {
                    new.title = m.title
                    if let o = m.order { new.order = o }
                }
                new.nebulaID = m.nebula
                summary.milestones += 1
                adds = true
            }
            if let raw = m.id { milestoneByID[MiraMatches<Area>.key(raw)] = ms }
        }
        if adds, !isRepeat(projects, i) { count(.projects) }
    }

    private lazy var allMilestones: [Milestone] = ((try? context.fetch(FetchDescriptor<Milestone>())) ?? []).filter { $0.deletedAt == nil && $0.project?.deletedAt == nil }

    /// A milestone already in Mira, by id or by name inside its project (any project when none is given).
    private func storeMilestone(_ ref: String, in project: Project?) -> Milestone? {
        if let u = UUID(uuidString: ref), let m = allMilestones.first(where: { $0.id == u }) { return m }
        let k = MiraMatches<Area>.key(ref)
        return (project.map { $0.orderedMilestones } ?? allMilestones).first { MiraMatches<Area>.key($0.title) == k }
    }

    // Habits and routines

    private func newLogs(_ h: File.Habit, _ habit: Habit?) -> [File.HabitDay] {
        let all = h.log.compactMap { l -> File.HabitDay? in
            switch l {
            case .full(let d): return d
            case .words(let s):
                guard let date = try? MiraDate(text: s) else { return nil }
                var d = File.HabitDay()
                d.date = date
                return d
            }
        }
        guard let habit else { return all }
        // A day she already has a log for keeps hers.
        let have = Set((habit.logs ?? []).filter { $0.deletedAt == nil }.map(\.dayISO))
        return all.filter { !have.contains($0.date?.day.iso ?? "") }
    }

    private func habit(_ i: Int) {
        let h = file.habits[i]
        let habit: Habit
        var adds = false
        let logs: [File.HabitDay]
        if let have = habits.model(i) {
            habit = have
            adds = untrash(have, \.deletedAt)
            logs = newLogs(h, have)
        } else {
            guard case .new = habits.all[i],
                  let new = try? commands.makeHabit(title: named(h.title), rhythm: h.rhythm?.rhythm ?? .daily, unit: h.rhythm?.unit,
                                                    startedOn: h.start?.day) else { return }
            habit = new
            made(new)
            habits.made(i, new)
            if let id = habits.ids[i] { new.id = id }
            new.isPaused = h.paused ?? false
            new.archivedAt = h.archived?.date
            new.source = h.source?.value ?? .manual
            new.healthType = h.healthType
            if let o = h.order { new.sortOrder = o }
            if let c = h.created { new.createdAt = c.date }
            new.nebulaID = h.nebula
            if literal(h.id) {
                new.title = h.title
                new.startedOn = h.start?.day
            }
            logs = newLogs(h, nil)
            adds = true
        }
        remember(i, habits.ids, is: habit.id)
        for l in logs {
            guard let day = l.date?.day else { continue }
            let log = HabitLog(day: day, value: l.value ?? 1, habit: habit)
            context.insert(log)
            made(log)
            if let id = MiraFileID.uuid(l.id, section: "log|" + h.title, name: day.iso) { log.id = id }
            if let c = l.created { log.createdAt = c.date }
            summary.habitDays += 1
            adds = true
        }
        if adds, !isRepeat(habits, i) { count(.habits) }
    }

    private func routine(_ i: Int) {
        let r = file.routines[i]
        if let have = routines.model(i) {
            if untrash(have, \.deletedAt) { count(.routines) }
            remember(i, routines.ids, is: have.id)
            return
        }
        guard case .new = routines.all[i] else { return }
        var steps: [RoutineStep] = r.steps.map { s in
            switch s {
            case .words(let t): return RoutineStep(title: t, habitID: habits.model(for: t)?.id)
            case .full(let k):
                let habit = habits.model(for: k.habit)
                return RoutineStep(id: k.id.flatMap(UUID.init(uuidString:)) ?? UUID(), title: k.title, habitID: habit?.id)
            }
        }
        for name in r.habits ?? [] where !clean(name).isEmpty {
            let habit = habits.model(for: name)
            steps.append(RoutineStep(title: habit?.title ?? clean(name), habitID: habit?.id))
        }
        guard let routine = try? commands.makeRoutine(title: named(r.title), timeMinute: r.time?.minute, steps: steps) else { return }
        made(routine)
        routines.made(i, routine)
        if let id = routines.ids[i] { routine.id = id }
        if let o = r.order { routine.sortOrder = o }
        routine.days = r.days
        routine.nebulaID = r.nebula
        if literal(r.id) {
            routine.title = r.title
        } else {
            for s in steps { if let id = s.habitID, let h = habitByID(id) { join(h, routine) } }
        }
        count(.routines)
    }

    private func habitByID(_ id: UUID) -> Habit? { (try? context.fetch(FetchDescriptor<Habit>(predicate: #Predicate { $0.id == id })))?.first }

    /// Puts a habit in a routine, unless it's in one.
    private func join(_ habit: Habit, _ routine: Routine) {
        guard habit.routine == nil || habit.routine?.deletedAt != nil else { return }
        let before = habit.routine
        habit.routine = routine
        ledger.revert { habit.routine = before }
    }

    /// A habit whose own line names its routine. Written by hand, it becomes a step there too.
    private func joinRoutine(_ i: Int) {
        let h = file.habits[i]
        guard case .new = habits.all[i], let habit = habits.model(i), let routine = routines.model(for: h.routine) else { return }
        join(habit, routine)
        guard !literal(h.id), habit.routine === routine, !routine.steps.contains(where: { $0.habitID == habit.id }) else { return }
        let before = routine.steps
        routine.steps.append(RoutineStep(title: habit.title, habitID: habit.id))
        ledger.revert { routine.steps = before }
    }

    // Lists

    /// The lines it lacks, each with its tick. A line ticked in the file (`"done": true`) comes in
    /// ticked; a line written as just its words, as every file before build 13 has them, comes in
    /// unticked. A line she already has, ticked or not, is the same line.
    private func newLines(_ l: File.List, _ list: MasterList?) -> [(line: String, done: Bool)] {
        let exact = literal(l.id) && list == nil
        let lines: [(line: String, done: Bool)] = l.items.map { i in
            switch i {
            case .words(let s): return (exact ? s : clean(s), false)
            case .full(var f):
                let done = f.done == true
                f.done = nil
                return (f.words, done)
            }
        }
        if exact { return lines }
        func key(_ s: String) -> String { MiraMatches<Area>.key(s.hasPrefix("✓ ") ? String(s.dropFirst(2)) : s) }
        var have: [String: Int] = [:]
        for s in list?.lines ?? [] { have[key(s), default: 0] += 1 }
        return lines.filter { s in
            guard !key(s.line).isEmpty else { return false }
            if let n = have[key(s.line)], n > 0 { have[key(s.line)] = n - 1; return false }
            return true
        }
    }

    private func list(_ i: Int) {
        let l = file.lists[i]
        if let have = lists.model(i) {
            let back = untrash(have, \.deletedAt)
            let more = newLines(l, have)
            if !more.isEmpty {
                let before = (have.lines, have.lineDone)
                let ticks = have.ticks
                have.lines += more.map(\.line)
                have.lineDone = ticks + more.map(\.done)
                ledger.revert { have.lines = before.0; have.lineDone = before.1 }
            }
            if back || !more.isEmpty, !isRepeat(lists, i) { count(.lists) }
            return
        }
        let lines = newLines(l, nil)
        guard case .new = lists.all[i], let list = try? commands.makeList(named(l.title), lines: lines.map(\.line)) else { return }
        if lines.contains(where: \.done) { list.lineDone = lines.map(\.done) }
        made(list)
        lists.made(i, list)
        if let id = lists.ids[i] { list.id = id }
        if literal(l.id) { list.title = l.title }
        if let o = l.order { list.sortOrder = o }
        list.nebulaID = l.nebula
        count(.lists)
    }

    // Collections

    private func full(_ t: MiraWritten<File.Thing>, type: ItemType) -> File.Thing {
        switch t {
        case .full(let f): return f
        case .words(let s):
            let (title, creator) = ThingTitle.split(s, type: type)
            var f = File.Thing()
            f.title = title
            f.creator = creator
            return f
        }
    }

    private func type(_ c: File.Shelf) -> ItemType { c.type?.value ?? SourceMatcher.source(for: c.title).type }

    private func things(_ c: File.Shelf, _ shelf: LibraryCollection?) -> [MiraKid<CollectionItem>] {
        let type = type(c)
        return matchKids(c.items.map { i in
            let t = full(i, type: type)
            return (MiraFileID.uuid(t.id, section: "things|" + c.title, name: t.title), MiraMatches<Area>.key(ThingTitle.lookup(t.title)))
        }, have: shelf?.items ?? [], id: \.id, name: { MiraMatches<Area>.key(ThingTitle.lookup($0.title)) }, isLive: { $0.deletedAt == nil })
    }

    private func shelf(_ i: Int) {
        let c = file.collections[i]
        let type = type(c)
        let shelf: LibraryCollection
        var adds = false
        let kids: [MiraKid<CollectionItem>]
        var isNew = false
        if let have = shelves.model(i) {
            shelf = have
            adds = untrash(have, \.deletedAt)
            kids = things(c, have)
        } else {
            guard case .new = shelves.all[i] else { return }
            // Its catalogue, from what it holds: books from Open Library, places from her photos.
            let source = c.source?.value ?? (c.type == nil ? SourceMatcher.source(for: c.title).source : SourceMatcher.match(type.plural)?.source ?? .photoList)
            guard let new = try? commands.makeCollection(title: named(c.title), source: source, type: type, style: c.style?.value, tags: c.tags) else { return }
            shelf = new
            isNew = true
            made(new)
            shelves.made(i, new)
            if let id = shelves.ids[i] { new.id = id }
            if let o = c.order { new.sortOrder = o }
            new.nebulaID = c.nebula
            if literal(c.id) {
                new.title = c.title
                new.tags = c.tags ?? []
                new.startTag = c.startTag
                new.finishTag = c.finishTag
                new.sourceRaw = c.source?.value.rawValue
                new.itemTypeRaw = c.type?.value.rawValue
            } else {
                if let t = c.startTag { new.startTag = t }
                if let t = c.finishTag { new.finishTag = t }
            }
            kids = c.items.map { _ in .new }
            adds = true
        }
        remember(i, shelves.ids, is: shelf.id)
        for (n, (written, kid)) in zip(c.items, kids).enumerated() {
            let t = full(written, type: type)
            let item: CollectionItem
            switch kid {
            case .have(let have): item = have
            case .trashed(let have):
                item = have
                adds = untrash(have, \.deletedAt) || adds
            case .new:
                guard let new = thing(t, in: shelf, number: n) else { continue }
                item = new
                adds = true
            }
            if let raw = t.id {
                thingByID[MiraMatches<Area>.key(raw)] = item
                if let from = MiraFileID.uuid(t.id, section: "things|" + c.title, name: t.title), from != item.id { renamed[from] = item.id }
            }
        }
        // Every tag on its things is one of the collection's own, so it can be found by it.
        if !literal(c.id) {
            var tags = shelf.tags
            for t in (shelf.items ?? []).filter({ $0.deletedAt == nil }).flatMap(\.tags) where !tags.contains(t) { tags.append(t) }
            if tags != shelf.tags {
                let before = shelf.tags
                shelf.tags = tags
                if !isNew { ledger.revert { shelf.tags = before } }
            }
        }
        if adds, !isRepeat(shelves, i) { count(.collections) }
    }

    private func thing(_ t: File.Thing, in shelf: LibraryCollection, number: Int) -> CollectionItem? {
        let exact = literal(t.id)
        var tags = t.tags ?? []
        // Finished, by its date: it wears the collection's finish tag.
        if !exact, t.tags == nil, t.finished != nil { tags = ThingRules.tagsOnFinish([], start: shelf.startTag, finish: shelf.finishTag) ?? [] }
        guard let item = try? commands.makeItem(named(t.title), creator: clean(t.creator).isEmpty ? nil : t.creator, to: shelf,
                                                tags: tags, coverRef: t.cover) else { return nil }
        made(item)
        if let id = MiraFileID.uuid(t.id, section: "things|" + shelf.title, name: t.title) { item.id = id }
        item.note = t.note ?? ""
        if let o = t.order { item.sortOrder = o }
        item.rating = t.rating
        item.startedAt = t.started?.date
        item.finishedAt = t.finished?.date
        item.year = t.year
        item.link = t.link
        item.itemTypeRaw = t.type?.value.rawValue ?? (exact ? nil : shelf.itemType.rawValue)
        item.total = t.length
        item.runtime = t.minutes
        item.sourceID = t.catalogueID
        item.photo = t.photo
        // The Library shows the newest first, so a hand-written list keeps its order.
        item.createdAt = t.created?.date ?? now.addingTimeInterval(-Double(number) / 1000)
        item.nebulaID = t.nebula
        if exact {
            item.title = t.title
            item.creator = t.creator
            item.tags = tags
        } else if item.coverRef == nil, item.photo == nil, shelf.source != .photoList {
            coverJobs.append(CoverJob(itemID: item.id, title: ThingTitle.lookup(item.title), creator: item.creator, source: shelf.source, type: item.itemType))
        }
        summary.things += 1
        return item
    }

    private lazy var allThings: [CollectionItem] = ((try? context.fetch(FetchDescriptor<CollectionItem>())) ?? []).filter { $0.deletedAt == nil && $0.collection?.deletedAt == nil }

    private func storeThing(_ ref: String) -> CollectionItem? {
        if let u = UUID(uuidString: ref), let m = allThings.first(where: { $0.id == u }) { return m }
        let k = MiraMatches<Area>.key(ThingTitle.lookup(ref))
        return allThings.first { MiraMatches<Area>.key(ThingTitle.lookup($0.title)) == k }
    }

    /// A collection thing by id or name, among this import's and hers.
    private func findThing(_ ref: String?) -> CollectionItem? {
        guard let ref else { return nil }
        if let t = thingByID[MiraMatches<Area>.key(ref)] { return t }
        let k = MiraMatches<Area>.key(ThingTitle.lookup(ref))
        for i in file.collections.indices {
            if let t = (shelves.model(i)?.items ?? []).first(where: { $0.deletedAt == nil && MiraMatches<Area>.key(ThingTitle.lookup($0.title)) == k }) { return t }
        }
        return storeThing(ref)
    }

    // Trackers

    private func newLogs(_ t: File.Tracker, _ tracker: Tracker?) -> [File.TrackerDay] {
        guard let tracker else { return t.log }
        let have = Set((tracker.logs ?? []).filter { $0.deletedAt == nil }.map(\.dayISO))
        return t.log.filter { !have.contains($0.date?.day.iso ?? "") }
    }

    /// A tracker written by hand, set up as the New tracker sheet would.
    private func setup(_ t: File.Tracker, _ item: CollectionItem?) -> (config: TrackerConfig, kind: TrackerKind) {
        let preset = t.preset?.value
        if let s = t.settings { return (s, preset ?? .custom) }
        let mode = t.kind?.value ?? (t.target != nil ? .number : t.item != nil ? .thing : t.goal != nil || t.unit != nil ? .number : .check)
        var c = TrackerConfig(mode: mode)
        switch mode {
        case .check:
            let mood = preset == .mood || MiraMatches<Area>.key(t.name.withoutLeadingEmoji) == "mood"
            c.check = switch t.style?.value {
            case .faces: .faces
            case .scale: .scale
            case .yesNo: .yesNo
            case .count, .number: .count
            case nil: mood ? .faces : t.goal != nil || t.unit != nil ? .count : .yesNo
            }
            return (c, preset ?? (c.check == .faces ? .mood : .custom))
        case .number:
            if let target = t.target {
                c.number = .until
                c.dayISO = target.day.iso
                return (c, preset ?? .countdown)
            }
            c.number = t.goal == nil ? .total : .goal
        case .thing:
            let type = item?.itemType ?? .other
            c.itemType = type
            c.itemSince = now
            c.copy = ThingCopy(title: item?.title ?? t.item ?? t.name, creator: item?.creator, coverRef: item?.coverRef, type: type, total: item?.total ?? t.goal)
            return (c, preset ?? (type == .book ? .reading : type == .show || type == .anime ? .watching : .custom))
        case .words: c.words = t.name
        case .place: c.place = t.name
        }
        return (c, preset ?? .custom)
    }

    private func tracker(_ i: Int) {
        let t = file.trackers[i]
        let tracker: Tracker
        var adds = false
        let logs: [File.TrackerDay]
        if let have = trackers.model(i) {
            tracker = have
            adds = untrash(have, \.deletedAt)
            logs = newLogs(t, have)
        } else {
            guard case .new = trackers.all[i] else { return }
            let item = findThing(t.item)
            let (config, kind) = setup(t, item)
            let unit = t.unit ?? (literal(t.id) || config.mode != .thing ? nil : ThingUnit.of(config.itemType ?? .other).unit)
            guard let new = try? commands.makeTracker(name: named(t.name), config: config, unit: unit, goal: t.goal ?? (config.mode == .thing && !literal(t.id) ? item?.total : nil), kind: kind) else { return }
            tracker = new
            made(new)
            trackers.made(i, new)
            if let id = trackers.ids[i] { new.id = id }
            new.itemID = item?.id
            new.placement = t.show.flatMap { TrackerPlacement(rawValue: $0.value.rawValue) } ?? .today
            if let o = t.order { new.sortOrder = o }
            new.nebulaID = t.nebula
            if literal(t.id) {
                new.name = t.name
                if let s = t.style { new.style = s.value }
                new.readsHealth = t.readsHealth ?? false
                new.targetDay = t.target?.day
                if t.settings == nil { new.configData = nil }
            }
            logs = t.log
            adds = true
        }
        remember(i, trackers.ids, is: tracker.id)
        for l in logs {
            guard let day = l.date?.day else { continue }
            let log = TrackerLog(day: day, value: l.value ?? 1, label: l.label, tracker: tracker)
            log.note = l.note
            context.insert(log)
            made(log)
            if let id = l.id.flatMap(UUID.init(uuidString:)) { log.id = id }
            if let c = l.created { log.createdAt = c.date }
            summary.trackerLogs += 1
            adds = true
        }
        if adds, !isRepeat(trackers, i) { count(.trackers) }
    }

    // Tasks, events, notes and Inbox

    /// The first day a repeat lands on, for one written with no date.
    private func firstDay(_ rule: RepeatRule) -> LocalDay {
        let fits: (LocalDay) -> Bool = { d in rule.freq == .weekdays ? d.weekday.isWeekday : rule.days.isEmpty || rule.days.contains(d.weekday) }
        return (0..<7).map { today.adding(days: $0) }.first(where: fits) ?? today
    }

    private func entry(_ i: Int) {
        let row = rows[i], t = row.item
        if let have = entries.model(i) {
            guard !isRepeat(entries, i) else { return }
            if untrash(have, \.deletedAt) { count(row.group) }
            remember(i, entries.ids, is: have.id)
            return
        }
        guard case .new = entries.all[i] else { return }
        if let words = row.words {
            let e = commands.makeInboxLine(words.line, words.read)
            made(e)
            entries.made(i, e)
            count(.inbox)
            return
        }
        let exact = literal(t.id)
        let kind = t.kind?.value ?? Self.kind(row.group)
        let state: EntryState = row.group == .inbox ? .inbox : .filed
        let rule = t.repeat?.rule
        var day = t.date?.day
        if day == nil, let rule, !exact { day = firstDay(rule) }
        let start = t.allDay == true ? nil : t.time?.minute ?? t.date?.minute
        var duration = t.duration
        if duration == nil, let start, let end = t.end?.minute {
            let long = end - start
            duration = long == 0 ? nil : long < 0 ? long + 1440 : long
        }
        let anytime = t.anytime ?? File.Item.isAnytime(kind, state, dated: day != nil)
        var project = projects.model(for: t.project)
        let milestone = t.milestone.flatMap { ref in
            milestoneByID[MiraMatches<Area>.key(ref)]
                ?? project?.orderedMilestones.first { MiraMatches<Area>.key($0.title) == MiraMatches<Area>.key(ref) }
                ?? (project == nil ? file.projects.indices.lazy.compactMap { [self] in projects.model($0) }.flatMap(\.orderedMilestones)
                    .first { MiraMatches<Area>.key($0.title) == MiraMatches<Area>.key(ref) } : nil)
                ?? storeMilestone(ref, in: project)
        }
        if project == nil, !exact { project = milestone?.project }
        var area = areas.model(for: t.area)
        if area == nil, !exact { area = project?.area }
        var who: [Person] = []
        for p in (t.people ?? []).compactMap({ people.model(for: $0) }) where !who.contains(where: { $0 === p }) { who.append(p) }
        // A repeat that's marked done was done on its first day, not for good.
        let doneOnce = t.done == true && !(rule?.repeats == true && !exact)
        let status: EntryStatus = t.letGo == true ? .letGo : doneOnce ? .done : .open
        let doneAt = t.doneAt?.date ?? (!exact && doneOnce ? day.map { $0.date(minute: start ?? 12 * 60) } ?? now : nil)
        let subtasks = t.subtasks.map { s in
            switch s {
            case .words(let w): Subtask(title: w)
            case .full(let k): Subtask(id: k.id.flatMap(UUID.init(uuidString:)) ?? UUID(), title: k.title, isDone: k.done ?? false)
            }
        }
        let draft = EntryDraft(kind: kind, title: named(t.name), body: t.notes ?? t.text ?? "", day: day, startMinute: start,
                               durationMinutes: duration, isAnytime: anytime, repeatRule: rule, status: status, doneAt: doneAt, state: state,
                               subtasks: subtasks, topic: t.topic, isPinned: t.pinned ?? false, project: project, milestone: milestone,
                               area: area, people: who)
        guard let e = try? commands.makeEntry(draft) else { return }
        made(e)
        entries.made(i, e)
        if let id = entries.ids[i] { e.id = id }
        e.suggestion = t.suggestion
        e.calendarItemID = t.calendarEvent
        if let o = t.order { e.sortOrder = o }
        if let c = t.created { e.createdAt = c.date }
        if let u = t.updated { e.updatedAt = u.date }
        e.nebulaID = t.nebula
        if exact {
            e.title = t.title ?? ""
            e.day = day
            e.startMinute = start
            e.milestone = milestone
        }
        var history = t.history
        if t.done == true, !doneOnce, let day {
            var first = File.Occurrence()
            first.date = MiraDate(day)
            first.done = true
            history.insert(first, at: 0)
        }
        for h in history {
            guard let on = h.date?.day else { continue }
            let o = Occurrence(day: on, entry: e)
            context.insert(o)
            made(o)
            if let id = h.id.flatMap(UUID.init(uuidString:)) { o.id = id }
            o.status = h.letGo == true ? .letGo : h.done == true ? .done : .open
            o.doneAt = h.doneAt?.date ?? (h.done == true && !exact ? on.date(minute: 12 * 60) : nil)
            o.isSkipped = h.skipped ?? false
            o.titleOverride = h.title
            o.startMinuteOverride = h.time?.minute
            o.durationOverride = h.duration
            o.movedToDay = h.movedTo?.day
            if let u = h.updated { o.updatedAt = u.date }
        }
        if kind == .task, status == .done { summary.doneTasks += 1 }
        count(row.group)
    }

    // Notebook

    private func page(_ i: Int) {
        let p = file.pages[i]
        if let have = pages.model(i) {
            if !isRepeat(pages, i), untrash(have, \.deletedAt) { count(.pages) }
            return
        }
        guard case .new = pages.all[i], let day = p.date?.day else { return }
        let page = commands.makePage(on: day, paper: p.paper ?? "lined")
        made(page)
        pages.made(i, page)
        if let id = pages.ids[i] { page.id = id }
        page.typedText = p.text
        page.drawing = p.drawing
        page.parsedAt = p.parsed?.date
        if let c = p.created { page.createdAt = c.date }
        if let u = p.updated ?? p.created { page.updatedAt = u.date }
        page.nebulaID = p.nebula
        for (n, l) in p.lines.enumerated() {
            let line = CaptureLine(text: l.text, order: l.order ?? n, confidence: l.confidence ?? 1, page: page)
            context.insert(line)
            made(line)
            if let id = l.id.flatMap(UUID.init(uuidString:)) { line.id = id }
            if let b = l.bounds { line.bounds = b }
            line.mark = l.mark ?? ""
            // Something she already has keeps the line it came from.
            if let e = entries.model(for: l.became), e.sourceLine == nil { line.entry = e }
        }
        if !(p.drawing ?? Data()).isEmpty { summary.handwritten += 1 }
        count(.pages)
    }

    // What Mira keeps

    private func day(_ i: Int) {
        let d = file.days[i]
        if let have = days.model(i) {
            if !isRepeat(days, i), untrash(have, \.deletedAt) { count(.days) }
            return
        }
        guard case .new = days.all[i], let on = d.date?.day else { return }
        let r = DayRecord(day: on)
        context.insert(r)
        made(r)
        days.made(i, r)
        if let id = days.ids[i] { r.id = id }
        r.intention = d.intention ?? ""
        r.startedAt = d.started?.date
        r.closedAt = d.closed?.date
        r.closeNote = d.closeNote ?? ""
        r.dismissedStart = d.startDismissed ?? false
        r.doneStepIDs = d.stepsDone ?? []
        r.hiddenCards = d.hiddenCards ?? []
        count(.days)
    }

    private func deviceCalendar(_ i: Int) {
        let c = file.calendars[i]
        guard case .new = calendars.all[i], let ek = c.calendar else { return }
        let link = CalendarLink(ekIdentifier: ek, title: c.name, account: c.account, isShown: c.shown ?? false)
        context.insert(link)
        made(link)
        calendars.made(i, link)
        if let id = calendars.ids[i] { link.id = id }
        count(.calendars)
    }

    private func rule(_ i: Int) {
        let r = file.learned[i]
        if let have = rules.model(i) {
            if !isRepeat(rules, i), untrash(have, \.deletedAt) { count(.learned) }
            return
        }
        guard case .new = rules.all[i] else { return }
        let rule = FilingRule(words: r.words, example: r.example ?? "")
        context.insert(rule)
        made(rule)
        rules.made(i, rule)
        if let id = rules.ids[i] { rule.id = id }
        rule.kindRaw = r.becomes?.value.rawValue
        rule.projectID = projects.model(for: r.project)?.id
        rule.topic = r.topic
        rule.uses = r.uses ?? 0
        if let c = r.created { rule.createdAt = c.date }
        if let u = r.updated { rule.updatedAt = u.date }
        count(.learned)
    }

    private func action(_ i: Int) {
        let a = file.miraDid[i]
        guard case .new = actions.all[i] else { return }
        func now(_ id: UUID) -> UUID { renamed[id] ?? id }
        let act = MiraAction(.filed, what: a.what ?? "", why: a.why ?? "", targetID: a.target.flatMap(UUID.init(uuidString:)).map(now))
        context.insert(act)
        made(act)
        actions.made(i, act)
        if let id = actions.ids[i] { act.id = id }
        act.kindRaw = a.kind
        if let at = a.at { act.at = at.date }
        // A moved thing keeps the id of the collection it was in here.
        act.tagsBefore = a.tagsBefore.map { $0.map { t in UUID(uuidString: t).flatMap { renamed[$0] }?.uuidString ?? t } }
        act.startedBefore = a.startedBefore?.date
        act.finishedBefore = a.finishedBefore?.date
        act.undoneAt = a.undone?.date
        count(.learned)
    }
}

extension MiraKid {
    /// Whether the import adds it.
    var adds: Bool { if case .have = self { false } else { true } }
}
