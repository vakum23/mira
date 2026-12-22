import Foundation

/// The Mira file, format version 1: everything in a planner, as one JSON file in Mira's own words
/// (Design/import/mira-format.md). A person can write one by hand, and Mira's backup is one.
///
/// Every property here is a key in the file, by the same name. A thing Mira writes always has its
/// `id`, and in a backup (`exported` is there) a missing field means "empty", not "fill it in".
public struct MiraFile: Codable, Equatable, Sendable {
    public static let version = 1

    public var mira = MiraFile.version
    /// When Mira wrote it. Only a backup has this.
    public var exported: MiraMoment?
    @MiraList public var areas: [Area] = []
    @MiraList public var projects: [Project] = []
    @MiraList public var tasks: [Item] = []
    @MiraList public var events: [Item] = []
    @MiraList public var habits: [Habit] = []
    @MiraList public var routines: [Routine] = []
    @MiraList public var people: [Person] = []
    @MiraList public var lists: [List] = []
    @MiraList public var collections: [Shelf] = []
    @MiraList public var trackers: [Tracker] = []
    @MiraList public var inbox: [MiraWritten<Item>] = []
    @MiraList public var notes: [Item] = []
    @MiraList public var pages: [Page] = []
    @MiraList public var days: [Day] = []
    @MiraList public var calendars: [DeviceCalendar] = []
    @MiraList public var learned: [Rule] = []
    @MiraList public var miraDid: [Action] = []

    public init() {}

    public var isBackup: Bool { exported != nil }

    public init(from decoder: Decoder) throws {
        guard let any = try? decoder.container(keyedBy: MiraKey.self) else { throw MiraFileError.notMira }
        let keys = Set(any.allKeys.map(\.stringValue))
        guard keys.contains("mira") else {
            if keys.contains("nebulaBackup") { throw MiraFileError.nebula }
            throw keys.contains("exportedAt") && keys.contains("items") ? MiraFileError.oldSummary : .notMira
        }
        let written = (try? any.decode(Double.self, forKey: "mira")) ?? (try? any.decode(String.self, forKey: "mira")).flatMap(Double.init)
        guard let written, written >= 1 else { throw MiraFileError.notMira }
        guard written < Double(Self.version + 1) else { throw MiraFileError.newer }

        let c = try decoder.container(keyedBy: CodingKeys.self)
        exported = (try? c.decodeIfPresent(MiraMoment.self, forKey: .exported)) ?? nil
        _areas = try c.decode(MiraList<Area>.self, forKey: .areas)
        _projects = try c.decode(MiraList<Project>.self, forKey: .projects)
        _tasks = try c.decode(MiraList<Item>.self, forKey: .tasks)
        _events = try c.decode(MiraList<Item>.self, forKey: .events)
        _habits = try c.decode(MiraList<Habit>.self, forKey: .habits)
        _routines = try c.decode(MiraList<Routine>.self, forKey: .routines)
        _people = try c.decode(MiraList<Person>.self, forKey: .people)
        _lists = try c.decode(MiraList<List>.self, forKey: .lists)
        _collections = try c.decode(MiraList<Shelf>.self, forKey: .collections)
        _trackers = try c.decode(MiraList<Tracker>.self, forKey: .trackers)
        _inbox = try c.decode(MiraList<MiraWritten<Item>>.self, forKey: .inbox)
        _notes = try c.decode(MiraList<Item>.self, forKey: .notes)
        _pages = try c.decode(MiraList<Page>.self, forKey: .pages)
        _days = try c.decode(MiraList<Day>.self, forKey: .days)
        _calendars = try c.decode(MiraList<DeviceCalendar>.self, forKey: .calendars)
        _learned = try c.decode(MiraList<Rule>.self, forKey: .learned)
        _miraDid = try c.decode(MiraList<Action>.self, forKey: .miraDid)
        let known = Set(Mirror(reflecting: MiraFile()).children.compactMap(\.label).map { $0.hasPrefix("_") ? String($0.dropFirst()) : $0 })
        for k in keys.subtracting(known).sorted() { MiraReadLog.of(decoder)?.unknown.append(MiraNote("The file", "“\(k)”")) }
    }

    // MARK: Vision

    public struct Area: MiraItem {
        public var id: String?
        public var name = ""
        /// Kept as the area's first note until areas have a field for it.
        public var vision: String?
        public var order: Double?
        public var archived: MiraMoment?
        public var nebula: String?
        public init() {}
        public func check() throws { try Self.need(name, id: id) }
    }

    public struct Project: MiraItem {
        public var id: String?
        public var title = ""
        public var area: String?
        public var why: String?
        public var doneMeans: String?
        public var deadline: MiraDate?
        public var deadlineKind: MiraWord<DeadlineKind>?
        public var status: MiraWord<ProjectStatus>?
        public var focus: Bool?
        public var links: [String]?
        @MiraList public var milestones: [Milestone] = []
        public var order: Double?
        public var created: MiraMoment?
        public var updated: MiraMoment?
        public var finished: MiraMoment?
        public var nebula: String?
        public init() {}
        public func check() throws { try Self.need(title, id: id) }
    }

    public struct Milestone: MiraItem {
        public var id: String?
        public var title = ""
        public var date: MiraDate?
        public var done: Bool?
        public var order: Int?
        public var nebula: String?
        public init() {}
        public func check() throws { try Self.need(title, id: id) }
    }

    // MARK: Tasks, events, notes and Inbox

    /// A task, an event, a note, or an Inbox line. The section says which.
    public struct Item: MiraItem {
        public var id: String?
        public var title: String?
        /// What an Inbox line looks like: a task, an event or a note.
        public var kind: MiraWord<EntryKind>?
        public var date: MiraDate?
        public var time: MiraClock?
        /// When an event ends, on the same day or, if it's earlier than `time`, the next.
        public var end: MiraClock?
        /// Minutes.
        public var duration: Int?
        public var allDay: Bool?
        /// Ready whenever. A task with no date is, unless this is false.
        public var anytime: Bool?
        public var `repeat`: MiraRepeat?
        public var project: String?
        public var milestone: String?
        public var area: String?
        public var people: [String]?
        public var notes: String?
        /// A note's words. Same as `notes`.
        public var text: String?
        public var topic: String?
        public var pinned: Bool?
        @MiraList public var subtasks: [MiraWritten<Step>] = []
        public var done: Bool?
        public var doneAt: MiraMoment?
        /// Let go of, instead of done.
        public var letGo: Bool?
        public var suggestion: String?
        /// The device calendar's event it's linked to.
        public var calendarEvent: String?
        public var order: Double?
        public var created: MiraMoment?
        public var updated: MiraMoment?
        public var nebula: String?
        /// The days of a repeating one that went differently.
        @MiraList public var history: [Occurrence] = []
        public init() {}

        /// Its title, or the start of its words when it has none.
        public var name: String {
            let t = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty { return t }
            let first = (text ?? notes ?? "").split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
            return String(first.trimmingCharacters(in: .whitespaces).prefix(60))
        }

        public func check() throws {
            guard title == nil || id == nil else { return }
            if name.isEmpty { throw MiraUnreadable("it has no title") }
            if let time, time.minute >= 1440, id == nil { throw MiraUnreadable("its time should be before 24:00") }
            if let duration, duration < 0, id == nil { throw MiraUnreadable("its duration should be 0 or more minutes") }
        }
    }

    public struct Step: MiraItem {
        public var id: String?
        public var title = ""
        public var done: Bool?
        /// For a routine's step: the habit it also ticks.
        public var habit: String?
        public init() {}
        public func check() throws { try Self.need(title, id: id) }
    }

    public struct Occurrence: MiraItem {
        public var id: String?
        /// The day of the repeat this is about.
        public var date: MiraDate?
        public var done: Bool?
        public var doneAt: MiraMoment?
        public var letGo: Bool?
        public var skipped: Bool?
        public var title: String?
        public var time: MiraClock?
        public var duration: Int?
        public var movedTo: MiraDate?
        public var updated: MiraMoment?
        public init() {}
        public func check() throws { if date == nil { throw MiraUnreadable("it has no date") } }
    }

    // MARK: Habits

    public struct Habit: MiraItem {
        public var id: String?
        public var title = ""
        public var rhythm: MiraRhythm?
        public var start: MiraDate?
        public var routine: String?
        public var paused: Bool?
        public var archived: MiraMoment?
        /// "health" when Apple Health counts it.
        public var source: MiraWord<HabitSource>?
        public var healthType: String?
        public var order: Double?
        public var created: MiraMoment?
        public var nebula: String?
        /// Every day it was done, with how much.
        @MiraList public var log: [MiraWritten<HabitDay>] = []
        public init() {}
        public func check() throws { try Self.need(title, id: id) }
    }

    public struct HabitDay: MiraItem {
        public var id: String?
        public var date: MiraDate?
        /// How much; 1 when it isn't said.
        public var value: Double?
        public var created: MiraMoment?
        public init() {}
        public func check() throws { if date == nil { throw MiraUnreadable("it has no date") } }
    }

    public struct Routine: MiraItem {
        public var id: String?
        public var title = ""
        public var time: MiraClock?
        /// Habits by name, in order.
        public var habits: [String]?
        /// The same, with steps that aren't habits. Mira writes these.
        @MiraList public var steps: [MiraWritten<Step>] = []
        /// The days it's for; left out for every day.
        public var days: RoutineDays?
        public var order: Double?
        public var nebula: String?
        public init() {}
        public func check() throws { try Self.need(title, id: id) }
    }

    // MARK: Library

    public struct Person: MiraItem {
        public var id: String?
        public var name = ""
        public var role: String?
        public var about: String?
        public var birthday: MiraBirthday?
        /// Days between check-ins. Kept in About until people have a field for it.
        public var checkInEvery: Int?
        /// The contact picked for them on this device.
        public var contact: String?
        public var created: MiraMoment?
        public var order: Double?
        public var nebula: String?
        public init() {}
        public func check() throws { try Self.need(name, id: id) }
    }

    public struct List: MiraItem {
        public var id: String?
        public var title = ""
        @MiraList public var items: [MiraWritten<Line>] = []
        public var order: Double?
        public var nebula: String?
        public init() {}
        public func check() throws { try Self.need(title, id: id) }
    }

    public struct Line: MiraItem {
        public var title = ""
        public var done: Bool?
        public var link: String?
        public var note: String?
        public init() {}
        public func check() throws { try Self.need(title, id: nil) }

        /// As Mira's lists keep it: "✓ " before a done one, then its link and note.
        public var words: String {
            func t(_ s: String?) -> String { (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
            var out = done == true ? "✓ " + t(title) : t(title)
            if !t(link).isEmpty { out += " " + t(link) }
            if !t(note).isEmpty { out += " · " + t(note).split(whereSeparator: \.isNewline).joined(separator: " ") }
            return out
        }
    }

    /// A collection.
    public struct Shelf: MiraItem {
        public var id: String?
        public var title = ""
        public var type: MiraWord<ItemType>?
        public var tags: [String]?
        @MiraList public var items: [MiraWritten<Thing>] = []
        /// The tags Mira adds when one is started and when it's finished.
        public var startTag: String?
        public var finishTag: String?
        public var style: MiraWord<CollectionStyle>?
        /// The catalogue it looks things up in.
        public var source: MiraWord<CollectionSource>?
        public var order: Double?
        public var nebula: String?
        public init() {}
        public func check() throws { try Self.need(title, id: id) }
    }

    /// Something in a collection.
    public struct Thing: MiraItem {
        public var id: String?
        public var title = ""
        public var creator: String?
        public var tags: [String]?
        public var note: String?
        public var rating: Int?
        public var started: MiraMoment?
        public var finished: MiraMoment?
        public var year: Int?
        public var link: String?
        public var type: MiraWord<ItemType>?
        /// Pages, episodes or chapters.
        public var length: Double?
        /// A film's length in minutes.
        public var minutes: Int?
        public var cover: String?
        public var catalogueID: String?
        /// Her own picture, in base64.
        public var photo: Data?
        public var created: MiraMoment?
        public var order: Double?
        public var nebula: String?
        public init() {}
        public func check() throws { try Self.need(title, id: id) }
    }

    // MARK: Trackers

    public struct Tracker: MiraItem {
        public var id: String?
        public var name = ""
        public var kind: MiraWord<TrackerMode>?
        public var unit: String?
        public var goal: Double?
        public var target: MiraDate?
        public var show: MiraWord<MiraShow>?
        /// For a thing: what it follows in a collection.
        public var item: String?
        /// Which of Mira's own trackers it is: mood, water, steps…
        public var preset: MiraWord<TrackerKind>?
        public var style: MiraWord<TrackerStyle>?
        public var readsHealth: Bool?
        /// Everything else it's set to, as Mira keeps it.
        public var settings: TrackerConfig?
        public var order: Double?
        public var nebula: String?
        @MiraList public var log: [TrackerDay] = []
        public init() {}
        public func check() throws { try Self.need(name, id: id) }
    }

    public struct TrackerDay: MiraItem {
        public var id: String?
        public var date: MiraDate?
        public var value: Double?
        public var label: String?
        public var note: String?
        public var created: MiraMoment?
        public init() {}
        public func check() throws { if date == nil { throw MiraUnreadable("it has no date") } }
    }

    // MARK: Notebook

    public struct Page: MiraItem {
        public var id: String?
        public var date: MiraDate?
        /// The typed words, exactly: a line of figure spaces (U+2007) says how far down the next one sits.
        public var text: String?
        public var paper: String?
        /// The handwriting, as PencilKit keeps it, in base64.
        public var drawing: Data?
        /// The lines Mira read, and what each became.
        @MiraList public var lines: [PageLine] = []
        /// When it was last parsed.
        public var parsed: MiraMoment?
        public var created: MiraMoment?
        public var updated: MiraMoment?
        public var nebula: String?
        public init() {}
        public func check() throws { if date == nil { throw MiraUnreadable("it has no date") } }
    }

    public struct PageLine: MiraItem {
        public var id: String?
        public var text = ""
        /// Where it sits on the page, and whether its ink was erased.
        public var bounds: LineBounds?
        public var confidence: Double?
        public var mark: String?
        public var order: Int?
        /// The task, event or note it became.
        public var became: String?
        public init() {}
    }

    // MARK: What Mira keeps

    /// One day's Start the day and Close out.
    public struct Day: MiraItem {
        public var id: String?
        public var date: MiraDate?
        public var intention: String?
        public var started: MiraMoment?
        public var closed: MiraMoment?
        public var closeNote: String?
        public var startDismissed: Bool?
        /// Routine steps ticked that day, by the step's id.
        public var stepsDone: [String]?
        public var hiddenCards: [String]?
        public init() {}
        public func check() throws { if date == nil { throw MiraUnreadable("it has no date") } }
    }

    /// Whether a device calendar shows in Mira. Its events stay in the calendar.
    public struct DeviceCalendar: MiraItem {
        public var id: String?
        public var name = ""
        public var account: String?
        /// The device's own id for it.
        public var calendar: String?
        public var shown: Bool?
        public init() {}
    }

    /// Something Mira learned from a correction.
    public struct Rule: MiraItem {
        public var id: String?
        public var words = ""
        public var example: String?
        public var becomes: MiraWord<EntryKind>?
        public var project: String?
        public var topic: String?
        public var uses: Int?
        public var created: MiraMoment?
        public var updated: MiraMoment?
        public init() {}
    }

    /// One line of "Mira did", with what it needs to be taken back.
    public struct Action: MiraItem {
        public var id: String?
        public var at: MiraMoment?
        public var kind = ""
        public var what: String?
        public var why: String?
        /// The id of what it was done to.
        public var target: String?
        public var tagsBefore: [String]?
        public var startedBefore: MiraMoment?
        public var finishedBefore: MiraMoment?
        public var undone: MiraMoment?
        public init() {}
    }
}

/// An id for something whose file gives it a short one of its own ("sam-2"): the same words always
/// give the same id, so importing the file again knows it.
public enum MiraFileID {
    public static func uuid(_ id: String?, section: String, name: String) -> UUID? {
        guard let id = id?.trimmingCharacters(in: .whitespacesAndNewlines), !id.isEmpty else { return nil }
        if let u = UUID(uuidString: id) { return u }
        let text = Array("mira|\(section)|\(id.lowercased())|\(name.lowercased())".utf8)
        // FNV-1a, once each way, for 16 bytes.
        func hash(_ bytes: some Sequence<UInt8>, _ seed: UInt64) -> UInt64 { bytes.reduce(seed) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 } }
        let halves = [hash(text, 0xCBF2_9CE4_8422_2325), hash(text.reversed(), 0x8422_2325_CBF2_9CE4)]
        var b = halves.flatMap { h in (0..<8).map { UInt8(truncatingIfNeeded: h >> (UInt64($0) * 8)) } }
        b[6] = b[6] & 0x0F | 0x80   // version 8: made from words
        b[8] = b[8] & 0x3F | 0x80
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }
}
