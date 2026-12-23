import Foundation
import SwiftData
import MiraCore
import MiraModel

// Settings › Data › Back up Mira: everything in the store as one Mira file. What each property
// becomes, and the few that are left out and why, is in Design/import/mira-format.md and checked by
// `MiraFileCoverageTests`. Trash is left out, so a link to something in Trash is too.

extension MiraFile {
    /// Everything in `context`, with ids. Not tied to the main actor: the screen gives it a context
    /// of its own on another thread, so a planner full of handwriting never freezes the app.
    public init(everythingIn context: ModelContext, at now: Date = Date()) throws {
        self.init()
        exported = MiraMoment(now)

        func live<T: PersistentModel>(_ type: T.Type, _ deleted: KeyPath<T, Date?>) throws -> [T] {
            try context.fetch(FetchDescriptor<T>()).filter { $0[keyPath: deleted] == nil }
        }
        /// The same order every time: hers, then when it was made, then by id.
        func ordered<T>(_ all: [T], _ order: (T) -> Double, _ id: (T) -> UUID) -> [T] {
            all.map { (order($0), id($0).uuidString, $0) }.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map(\.2)
        }

        areas = try ordered(live(MiraModel.Area.self, \.deletedAt), \.sortOrder, \.id).map { a in
            var o = Area()
            o.id = a.id.uuidString; o.name = a.name; o.order = a.sortOrder
            o.archived = a.archivedAt.map(MiraMoment.init); o.nebula = a.nebulaID
            return o
        }
        projects = try ordered(live(MiraModel.Project.self, \.deletedAt), \.sortOrder, \.id).map { p in
            var o = Project()
            o.id = p.id.uuidString; o.title = p.title; o.area = Self.link(p.area)
            o.why = Self.words(p.why); o.doneMeans = Self.words(p.doneMeans)
            o.deadline = p.deadline.map(MiraDate.init); o.deadlineKind = p.deadlineKind.map(MiraWord.init)
            o.status = MiraWord(p.status); o.focus = Self.yes(p.isFocus); o.links = Self.some(p.links)
            o.order = p.sortOrder; o.created = MiraMoment(p.createdAt); o.updated = MiraMoment(p.updatedAt)
            o.finished = p.finishedAt.map(MiraMoment.init); o.nebula = p.nebulaID
            o.milestones = ordered((p.milestones ?? []).filter { $0.deletedAt == nil }, { Double($0.order) }, \.id).map { m in
                var k = Milestone()
                k.id = m.id.uuidString; k.title = m.title; k.date = m.day.map(MiraDate.init)
                k.done = Self.yes(m.isDone); k.order = m.order; k.nebula = m.nebulaID
                return k
            }
            return o
        }

        let entries = try ordered(live(Entry.self, \.deletedAt), { $0.createdAt.timeIntervalSinceReferenceDate }, \.id)
        for e in entries {
            let item = Self.item(e)
            if e.state == .inbox {
                inbox.append(.full(item))
            } else {
                switch e.kind {
                case .task: tasks.append(item)
                case .event: events.append(item)
                case .note: notes.append(item)
                }
            }
        }

        habits = try ordered(live(MiraModel.Habit.self, \.deletedAt), \.sortOrder, \.id).map { h in
            var o = Habit()
            o.id = h.id.uuidString; o.title = h.title; o.rhythm = MiraRhythm(h.rhythm, unit: h.unit)
            o.start = h.startedOn.map(MiraDate.init); o.routine = Self.link(h.routine)
            o.paused = Self.yes(h.isPaused); o.archived = h.archivedAt.map(MiraMoment.init)
            o.source = h.source == .manual ? nil : MiraWord(h.source); o.healthType = h.healthType
            o.order = h.sortOrder; o.created = MiraMoment(h.createdAt); o.nebula = h.nebulaID
            o.log = ordered((h.logs ?? []).filter { $0.deletedAt == nil }, { Self.dayOrder($0.dayISO) }, \.id).compactMap { l in
                guard let day = LocalDay(iso: l.dayISO) else { return nil }
                var d = HabitDay()
                d.id = l.id.uuidString; d.date = MiraDate(day); d.value = l.value == 1 ? nil : l.value; d.created = MiraMoment(l.createdAt)
                return .full(d)
            }
            return o
        }
        routines = try ordered(live(MiraModel.Routine.self, \.deletedAt), \.sortOrder, \.id).map { r in
            var o = Routine()
            o.id = r.id.uuidString; o.title = r.title; o.time = r.timeMinute.map(MiraClock.init)
            o.order = r.sortOrder; o.nebula = r.nebulaID
            o.days = r.days
            let habitIDs = Set(habits.compactMap(\.id))
            o.steps = r.steps.map { s in
                var k = Step()
                k.id = s.id.uuidString; k.title = s.title
                k.habit = s.habitID.map(\.uuidString).flatMap { habitIDs.contains($0) ? $0 : nil }
                return .full(k)
            }
            return o
        }

        people = try ordered(live(MiraModel.Person.self, \.deletedAt), { $0.createdAt.timeIntervalSinceReferenceDate }, \.id).map { p in
            var o = Person()
            o.id = p.id.uuidString; o.name = p.name; o.about = Self.words(p.about)
            o.birthday = p.birthday.map(MiraBirthday.init); o.contact = p.contactID
            o.created = MiraMoment(p.createdAt); o.nebula = p.nebulaID
            o.order = p.sortOrder == 0 ? nil : p.sortOrder
            return o
        }
        lists = try ordered(live(MasterList.self, \.deletedAt), \.sortOrder, \.id).map { l in
            var o = List()
            o.id = l.id.uuidString; o.title = l.title
            // A ticked line is written in full with `"done": true`; the rest as just their words.
            o.items = zip(l.lines, l.ticks).map { line, done in
                guard done else { return .words(line) }
                var full = Line()
                full.title = line; full.done = true
                return .full(full)
            }
            o.order = l.sortOrder; o.nebula = l.nebulaID
            return o
        }
        collections = try ordered(live(LibraryCollection.self, \.deletedAt), \.sortOrder, \.id).map { c in
            var o = Shelf()
            o.id = c.id.uuidString; o.title = c.title; o.tags = Self.some(c.tags)
            o.startTag = c.startTag; o.finishTag = c.finishTag; o.style = MiraWord(c.style)
            o.source = c.sourceRaw.flatMap(CollectionSource.init(rawValue:)).map(MiraWord.init)
            o.type = c.itemTypeRaw.flatMap(ItemType.init(rawValue:)).map(MiraWord.init)
            o.order = c.sortOrder; o.nebula = c.nebulaID
            // Newest first, as the Library shows them.
            o.items = ordered((c.items ?? []).filter { $0.deletedAt == nil }, { -$0.createdAt.timeIntervalSinceReferenceDate }, \.id).map { i in
                var t = Thing()
                t.id = i.id.uuidString; t.title = i.title; t.creator = i.creator; t.tags = Self.some(i.tags)
                t.note = Self.words(i.note); t.rating = i.rating
                t.started = i.startedAt.map(MiraMoment.init); t.finished = i.finishedAt.map(MiraMoment.init)
                t.year = i.year; t.link = i.link; t.type = i.itemTypeRaw.flatMap(ItemType.init(rawValue:)).map(MiraWord.init)
                t.length = i.total; t.minutes = i.runtime; t.cover = i.coverRef; t.catalogueID = i.sourceID; t.photo = i.photo
                t.created = MiraMoment(i.createdAt); t.nebula = i.nebulaID
                t.order = i.sortOrder == 0 ? nil : i.sortOrder
                return .full(t)
            }
            return o
        }

        let things = Set(collections.flatMap(\.items).compactMap { if case .full(let t) = $0 { t.id } else { nil } })
        trackers = try ordered(live(MiraModel.Tracker.self, \.deletedAt), \.sortOrder, \.id).map { t in
            var o = Tracker()
            o.id = t.id.uuidString; o.name = t.name; o.kind = MiraWord(t.mode); o.unit = t.unit; o.goal = t.goal
            o.target = t.targetDay.map(MiraDate.init); o.preset = MiraWord(t.kind); o.style = MiraWord(t.style)
            o.show = MiraWord(MiraShow(rawValue: t.placement.rawValue) ?? .today)
            o.readsHealth = Self.yes(t.readsHealth)
            o.item = t.itemID.map(\.uuidString).flatMap { things.contains($0) ? $0 : nil }
            o.settings = t.configData == nil ? nil : t.config
            o.order = t.sortOrder; o.nebula = t.nebulaID
            o.log = ordered((t.logs ?? []).filter { $0.deletedAt == nil }, { Self.dayOrder($0.dayISO) }, \.id).compactMap { l in
                guard let day = LocalDay(iso: l.dayISO) else { return nil }
                var d = TrackerDay()
                d.id = l.id.uuidString; d.date = MiraDate(day); d.value = l.value; d.label = l.label; d.note = l.note
                d.created = MiraMoment(l.createdAt)
                return d
            }
            return o
        }

        pages = try ordered(live(MiraModel.Page.self, \.deletedAt), { $0.createdAt.timeIntervalSinceReferenceDate }, \.id).compactMap { p in
            guard let day = LocalDay(iso: p.dayISO) else { return nil }
            var o = Page()
            o.id = p.id.uuidString; o.date = MiraDate(day); o.text = p.typedText; o.paper = p.paper; o.drawing = p.drawing
            o.parsed = p.parsedAt.map(MiraMoment.init); o.created = MiraMoment(p.createdAt); o.updated = MiraMoment(p.updatedAt)
            o.nebula = p.nebulaID
            o.lines = ordered(p.lines ?? [], { Double($0.order) }, \.id).map { l in
                var k = PageLine()
                k.id = l.id.uuidString; k.text = l.text; k.bounds = l.bounds; k.confidence = l.confidence == 1 ? nil : l.confidence
                k.mark = Self.words(l.mark); k.order = l.order
                k.became = l.entry.flatMap { $0.deletedAt == nil ? $0.id.uuidString : nil }
                return k
            }
            return o
        }
        days = try ordered(live(DayRecord.self, \.deletedAt), { Self.dayOrder($0.dayISO) }, \.id).compactMap { r in
            guard let day = LocalDay(iso: r.dayISO) else { return nil }
            var o = Day()
            o.id = r.id.uuidString; o.date = MiraDate(day); o.intention = Self.words(r.intention)
            o.started = r.startedAt.map(MiraMoment.init); o.closed = r.closedAt.map(MiraMoment.init)
            o.closeNote = Self.words(r.closeNote); o.startDismissed = Self.yes(r.dismissedStart)
            o.stepsDone = Self.some(r.doneStepIDs); o.hiddenCards = Self.some(r.hiddenCards)
            return o
        }
        calendars = try ordered(context.fetch(FetchDescriptor<CalendarLink>()), { _ in 0 }, \.id).map { c in
            var o = DeviceCalendar()
            o.id = c.id.uuidString; o.name = c.title; o.account = c.account; o.calendar = c.ekIdentifier; o.shown = c.isShown
            return o
        }
        let projectIDs = Set(projects.compactMap(\.id))
        learned = try ordered(live(FilingRule.self, \.deletedAt), { $0.createdAt.timeIntervalSinceReferenceDate }, \.id).map { r in
            var o = Rule()
            o.id = r.id.uuidString; o.words = r.words; o.example = Self.words(r.example)
            o.becomes = r.kindRaw.flatMap(EntryKind.init(rawValue:)).map(MiraWord.init)
            o.project = r.projectID.map(\.uuidString).flatMap { projectIDs.contains($0) ? $0 : nil }
            o.topic = r.topic; o.uses = r.uses; o.created = MiraMoment(r.createdAt); o.updated = MiraMoment(r.updatedAt)
            return o
        }
        miraDid = try ordered(context.fetch(FetchDescriptor<MiraAction>()), { $0.at.timeIntervalSinceReferenceDate }, \.id).map { a in
            var o = Action()
            o.id = a.id.uuidString; o.at = MiraMoment(a.at); o.kind = a.kindRaw; o.what = Self.words(a.what); o.why = Self.words(a.why)
            o.target = a.targetID?.uuidString; o.tagsBefore = a.tagsBefore
            o.startedBefore = a.startedBefore.map(MiraMoment.init); o.finishedBefore = a.finishedBefore.map(MiraMoment.init)
            o.undone = a.undoneAt.map(MiraMoment.init)
            return o
        }
    }

    private static func item(_ e: Entry) -> Item {
        var o = Item()
        o.id = e.id.uuidString; o.title = e.title
        if e.state == .inbox { o.kind = MiraWord(e.kind) }
        o.date = e.day.map(MiraDate.init); o.time = e.startMinute.map(MiraClock.init)
        // An event says when it ends, when that's later the same day; anything else its minutes.
        if e.kind == .event, let start = e.startMinute, let long = e.durationMinutes, long > 0, start + long < 1440 {
            o.end = MiraClock(start + long)
        } else {
            o.duration = e.durationMinutes
        }
        if e.kind == .event, e.startMinute == nil, e.state == .filed { o.allDay = true }
        if e.isAnytime != Item.isAnytime(e.kind, e.state, dated: e.day != nil) { o.anytime = e.isAnytime }
        o.repeat = e.repeatRule.flatMap { $0.repeats ? MiraRepeat($0) : nil }
        let project = e.project.flatMap { $0.deletedAt == nil ? $0 : nil }
        o.project = project?.id.uuidString
        if let m = e.milestone, m.deletedAt == nil, m.project?.deletedAt == nil, m.project != nil { o.milestone = m.id.uuidString }
        o.area = link(e.area)
        o.people = some(e.livePeople.map(\.id.uuidString).sorted())
        if e.kind == .note { o.text = words(e.body) } else { o.notes = words(e.body) }
        o.topic = e.topic; o.pinned = yes(e.isPinned)
        o.subtasks = e.subtasks.map { s in
            var k = Step()
            k.id = s.id.uuidString; k.title = s.title; k.done = yes(s.isDone)
            return .full(k)
        }
        o.done = yes(e.status == .done); o.letGo = yes(e.status == .letGo); o.doneAt = e.doneAt.map(MiraMoment.init)
        o.suggestion = e.suggestion; o.calendarEvent = e.calendarItemID
        o.order = e.sortOrder; o.created = MiraMoment(e.createdAt); o.updated = MiraMoment(e.updatedAt); o.nebula = e.nebulaID
        o.history = (e.occurrences ?? []).map { (dayOrder($0.dayISO), $0.id.uuidString, $0) }.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.compactMap { _, _, x in
            guard let day = x.day else { return nil }
            var k = Occurrence()
            k.id = x.id.uuidString; k.date = MiraDate(day); k.done = yes(x.status == .done); k.letGo = yes(x.status == .letGo)
            k.doneAt = x.doneAt.map(MiraMoment.init); k.skipped = yes(x.isSkipped); k.title = x.titleOverride
            k.time = x.startMinuteOverride.map(MiraClock.init); k.duration = x.durationOverride
            k.movedTo = x.movedToDay.map(MiraDate.init); k.updated = MiraMoment(x.updatedAt)
            return k
        }
        return o
    }

    private static func link(_ a: MiraModel.Area?) -> String? { a.flatMap { $0.deletedAt == nil ? $0.id.uuidString : nil } }
    private static func link(_ r: MiraModel.Routine?) -> String? { r.flatMap { $0.deletedAt == nil ? $0.id.uuidString : nil } }
    private static func words(_ s: String) -> String? { s.isEmpty ? nil : s }
    private static func yes(_ b: Bool) -> Bool? { b ? true : nil }
    private static func some(_ all: [String]) -> [String]? { all.isEmpty ? nil : all }
    private static func dayOrder(_ iso: String) -> Double { Double(LocalDay(iso: iso)?.dayNumber ?? 0) }
}

/// Makes the backup file, all of it off the main actor.
public enum MiraBackup {
    public static func name(on day: LocalDay) -> String { "Mira backup \(day.iso).json" }

    /// Reads the store with a context of its own and writes the file into `folder`.
    public static func write(from container: ModelContainer, day: LocalDay, to folder: URL = FileManager.default.temporaryDirectory) async throws -> URL {
        try await Task.detached(priority: .userInitiated) {
            let data = try MiraFile(everythingIn: ModelContext(container)).data()
            let url = folder.appending(path: name(on: day))
            try data.write(to: url, options: .atomic)
            return url
        }.value
    }
}

extension MiraFile.Item {
    /// Whether something is in Anytime when the file doesn't say: a filed task with no date is.
    static func isAnytime(_ kind: EntryKind, _ state: EntryState, dated: Bool) -> Bool { kind == .task && state == .filed && !dated }
}
