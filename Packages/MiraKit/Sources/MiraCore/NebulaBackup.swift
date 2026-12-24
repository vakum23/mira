import Foundation

/// A Nebula backup (Settings › Backup, `version: 1`), read leniently: every field is optional,
/// so a backup from an older or newer Nebula still opens. Times are Unix seconds.
/// The full store sits under `nebulaBackup`; the top level also holds a short summary.
public struct NebulaBackup: Codable, Sendable {
    public struct Area: Codable, Sendable { public var id: String?; public var name: String?; public var northStar: String?; public var colorHex: String?; public var order: Int? }
    public struct Goal: Codable, Sendable { public var id: String?; public var title: String?; public var status: String?; public var notes: String?; public var targetDate: Date?; public var order: Int?; public var pinned: Bool?; public var createdAt: Date?; public var area: String? }
    public struct Milestone: Codable, Sendable { public var id: String?; public var title: String?; public var notes: String?; public var isDone: Bool?; public var order: Int?; public var dueDate: Date?; public var goal: String? }
    public struct Task: Codable, Sendable {
        public var id: String?; public var title: String?; public var isDone: Bool?; public var completedAt: Date?; public var scheduledAt: Date?; public var dueDate: Date?
        public var durationMinutes: Int?; public var priority: String?; public var recurrenceRule: String?; public var notes: String?; public var order: Int?
        public var createdAt: Date?; public var excludedDates: [Date]?; public var completedDates: [Date]?; public var area: String?; public var goal: String?; public var milestone: String?
    }
    public struct Habit: Codable, Sendable { public var id: String?; public var title: String?; public var recurrenceRule: String?; public var notes: String?; public var completedDates: [Date]?; public var createdAt: Date?; public var area: String? }
    public struct Routine: Codable, Sendable { public var id: String?; public var title: String?; public var recurrenceRule: String?; public var scheduledTime: Date?; public var area: String?; public var createdAt: Date? }
    public struct Step: Codable, Sendable { public var id: String?; public var order: Int?; public var routine: String?; public var habit: String?; public var completedDates: [Date]? }
    public struct Event: Codable, Sendable {
        public var id: String?; public var title: String?; public var type: String?; public var recurrenceRule: String?; public var notes: String?
        public var startDate: Date?; public var endDate: Date?; public var recurrenceEndDate: Date?; public var isAllDay: Bool?; public var excludedDates: [Date]?; public var area: String?
    }
    public struct List: Codable, Sendable { public var id: String?; public var title: String?; public var area: String? }
    public struct ListItem: Codable, Sendable { public var id: String?; public var title: String?; public var linkURL: String?; public var noteText: String?; public var isDone: Bool?; public var order: Int?; public var list: String? }
    public struct Note: Codable, Sendable {
        public var id: String?; public var title: String?; public var templateType: String?; public var journalDay: String?
        public var bodyRTF: Data?; public var drawingData: Data?; public var createdAt: Date?; public var area: String?
        /// The page's text: what was typed in text boxes and what was read from the ink.
        public var blocksJSON: NebulaBlocks?
    }
    public struct Reference: Codable, Sendable { public var id: String?; public var title: String?; public var url: String?; public var notes: String? }
    public struct Person: Codable, Sendable { public var id: String?; public var name: String?; public var relationship: String?; public var notes: String?; public var birthday: Date?; public var checkInCadenceDays: Int? }
    public struct Conversation: Codable, Sendable { public var id: String?; public var title: String?; public var createdAt: Date? }
    public struct Message: Codable, Sendable { public var id: String?; public var role: String?; public var content: String?; public var createdAt: Date?; public var conversation: String? }
    public struct Card: Codable, Sendable {
        public var id: String?; public var presetKey: String?; public var name: String?; public var kindRaw: String?; public var sourceRaw: String?; public var configJSON: String?
        public var order: Int?; public var title: String?; public var subtitle: String?; public var note: String?; public var imageURL: String?; public var dateValue: Date?; public var startedAt: Date?
    }
    public struct CardEntry: Codable, Sendable {
        public var id: String?; public var typeRaw: String?; public var date: Date?; public var number: Double?
        public var text: String?; public var title: String?; public var subtitle: String?; public var note: String?; public var card: String?
    }
    public struct Book: Codable, Sendable { public var id: String?; public var title: String?; public var author: String?; public var statusRaw: String?; public var coverURL: String?; public var pageCount: Int? }
    /// What a card's settings say (Nebula's `CardConfig`).
    public struct CardConfig: Codable, Sendable {
        public var scaleLow: String?; public var scaleHigh: String?; public var unit: String?; public var goal: Double?; public var goalDate: Date?
        public var startValue: Double?; public var healthMetric: String?; public var calendarMatch: String?
        public init() {}
    }

    public var version: Int?
    public var areas: [Area]?
    public var goals: [Goal]?
    public var milestones: [Milestone]?
    public var tasks: [Task]?
    public var habits: [Habit]?
    public var routines: [Routine]?
    public var routineSteps: [Step]?
    public var events: [Event]?
    public var lists: [List]?
    public var listItems: [ListItem]?
    public var notes: [Note]?
    public var references: [Reference]?
    public var people: [Person]?
    public var conversations: [Conversation]?
    public var messages: [Message]?
    public var cards: [Card]?
    public var cardEntries: [CardEntry]?
    public var books: [Book]?

    public enum ReadError: Error, Equatable { case notNebula }

    /// A list that holds things becomes a collection: its source, or nil to stay a list.
    public static func collectionMatch(_ l: List) -> SourceMatch? {
        SourceMatcher.thingsMatch(l.title ?? "")
    }

    /// Reads a backup file: the full store under `nebulaBackup`, or the store on its own.
    public static func read(_ data: Data) throws -> NebulaBackup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw ReadError.notNebula }
        let store = (root["nebulaBackup"] as? [String: Any]) ?? root
        // A Nebula backup says so: it sits under `nebulaBackup` or carries Nebula's `version`.
        // Any other .json (a Mira export, say) isn't one, rather than an empty review.
        guard root["nebulaBackup"] != nil || store["version"] != nil else { throw ReadError.notNebula }
        guard store["tasks"] != nil || store["areas"] != nil || store["goals"] != nil || store["notes"] != nil else { throw ReadError.notNebula }
        let body = try JSONSerialization.data(withJSONObject: store)
        do { return try decoder.decode(NebulaBackup.self, from: body) } catch { throw ReadError.notNebula }
    }

    public static func config(_ card: Card) -> CardConfig {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let json = card.configJSON, let c = try? decoder.decode(CardConfig.self, from: Data(json.utf8)) else {
            return CardConfig()
        }
        return c
    }
}


/// A note's `blocksJSON`: `{"isPage":true,"recognizedText":"…","textBoxes":[{"text":"…"}]}`,
/// sometimes `[]` or empty. Read leniently: a JSON string, base64 of one, or the object itself;
/// anything else is no text, never a failed backup.
public struct NebulaBlocks: Codable, Sendable, Equatable {
    public struct TextBox: Codable, Sendable, Equatable { public var text: String? }
    public var isPage: Bool?
    public var recognizedText: String?
    public var textBoxes: [TextBox]?

    public init(isPage: Bool? = nil, recognizedText: String? = nil, textBoxes: [TextBox]? = nil) {
        self.isPage = isPage; self.recognizedText = recognizedText; self.textBoxes = textBoxes
    }

    private struct Raw: Codable { var isPage: Bool?; var recognizedText: String?; var textBoxes: [TextBox]? }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let raw = try? c.decode(Raw.self) { self.init(isPage: raw.isPage, recognizedText: raw.recognizedText, textBoxes: raw.textBoxes); return }
        if let s = try? c.decode(String.self) {
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            for data in [Data(trimmed.utf8), Data(base64Encoded: trimmed)].compactMap({ $0 }) {
                if let raw = try? JSONDecoder().decode(Raw.self, from: data) {
                    self.init(isPage: raw.isPage, recognizedText: raw.recognizedText, textBoxes: raw.textBoxes); return
                }
            }
        }
        self.init()
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(Raw(isPage: isPage, recognizedText: recognizedText, textBoxes: textBoxes))
    }

    /// The text boxes' words, one box a line.
    public var boxText: String {
        (textBoxes ?? []).compactMap { $0.text?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
    /// The words read from the handwriting, one line each.
    public var inkLines: [String] {
        (recognizedText ?? "").split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }
}

/// Nebula's repeat strings, as Mira repeat rules.
public enum NebulaRecurrence {
    /// `""` none, `daily`, `weekly`, `monthly`, `yearly`, `monthdays:1,15`,
    /// `custom:<every>:<week|month>:<mask>` with Mon=1, Tue=2, Wed=4 … Sun=64.
    /// One rule per start day: "the 1st and 15th" becomes two monthly rules, so the result
    /// pairs each rule with the day of the month it starts on (nil keeps the item's own day).
    public static func rules(_ raw: String?, start: LocalDay) -> [(rule: RepeatRule, start: LocalDay)] {
        let s = (raw ?? "").trimmingCharacters(in: .whitespaces).lowercased()
        switch s {
        case "": return []
        case "daily": return [(.daily, start)]
        case "weekly": return [(.weekly([start.weekday]), start)]
        case "weekdays": return [(.weekdays, start)]
        case "monthly": return [(.monthly, start)]
        case "yearly": return [(RepeatRule(freq: .custom, every: 12, unit: .month), start)]
        default: break
        }
        if s.hasPrefix("monthdays:") {
            let days = s.dropFirst("monthdays:".count).split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                .filter { (1...31).contains($0) }
            return Array(Set(days)).sorted().map { d in (.monthly, nextDay(of: d, onOrAfter: start)) }
        }
        if s.hasPrefix("custom:") {
            let parts = s.split(separator: ":").map(String.init)
            guard parts.count >= 3 else { return [] }
            let every = max(1, Int(parts[1]) ?? 1)
            let mask = parts.count > 3 ? Int(parts[3]) ?? 0 : 0
            let days = weekdays(mask)
            switch parts[2] {
            case "month": return [(RepeatRule(freq: .custom, every: every, unit: .month), start)]
            case "day": return [(every == 1 ? .daily : RepeatRule(freq: .custom, every: every, unit: .day), start)]
            default:
                if every == 1, days.count == 7 { return [(.daily, start)] }
                if every == 1 { return [(.weekly(days.isEmpty ? [start.weekday] : days), start)] }
                return [(RepeatRule(freq: .custom, every: every, unit: .week, days: days), start)]
            }
        }
        return []
    }

    /// Mon=1, Tue=2, Wed=4, Thu=8, Fri=16, Sat=32, Sun=64.
    public static func weekdays(_ mask: Int) -> [Weekday] {
        Weekday.allCases.filter { mask & (1 << $0.rawValue) != 0 }
    }

    static func nextDay(of dayOfMonth: Int, onOrAfter start: LocalDay) -> LocalDay {
        var month = start.adding(days: 1 - start.day)
        for _ in 0..<13 {
            let last = LocalDay.daysIn(month: month.month, year: month.year)
            if dayOfMonth <= last, let d = LocalDay(year: month.year, month: month.month, day: dayOfMonth), d >= start { return d }
            month = month.addingClamped(months: 1)
        }
        return start
    }
}

/// The groups the review shows, in its order.
public enum NebulaGroup: String, CaseIterable, Sendable, Hashable {
    case areas, projects, openTasks, events, habits, routines, people, lists, collections, trackers, notes
    case doneTasks, chats
    /// One-off events already over: a switch of their own beside Events, off to start.
    case pastEvents

    public var label: String {
        switch self {
        case .areas: "Areas"
        case .projects: "Goals as projects"
        case .openTasks: "Open tasks"
        case .events: "Events"
        case .habits: "Habits"
        case .routines: "Routines"
        case .people: "People"
        case .lists: "Lists"
        case .collections: "Collections"
        case .pastEvents: "Past events"
        case .trackers: "Trackers"
        case .notes: "Notes"
        case .doneTasks: "Done tasks"
        case .chats: "Old chats"
        }
    }

    /// Where the group lands in Mira, for the review and the summary.
    public var destination: String {
        switch self {
        case .areas: "Vision › Areas"
        case .projects: "Vision › Projects, with milestones"
        case .openTasks: "Their projects, areas and days"
        case .events: "Calendar"
        case .habits: "Habits, with their history"
        case .routines: "Routines, steps linked to habits"
        case .people: "Library › People"
        case .lists: "Library › Lists"
        case .collections: "Library › Collections, with covers where there are some"
        case .pastEvents: "Calendar, as they were"
        case .trackers: "Today › Trackers, with their logs"
        case .notes: "Notebook pages and Library notes"
        case .doneTasks: "History, marked done"
        case .chats: "Library notes"
        }
    }

    /// Old chats and past events stay out unless she turns them on. Done tasks come in, so a
    /// project shows what she has finished, not "0 of" (build 14, 5.19: the whole group, on).
    public var onByDefault: Bool { self != .chats && self != .pastEvents }
}

extension NebulaBackup {
    /// True for a card Mira has no home for yet (it waits in Inbox).
    public static func isInboxCard(_ c: Card) -> Bool {
        ["spotify", "listens", "applemusic"].contains((c.sourceRaw ?? "").lowercased())
    }

    /// True for an event worth bringing over: one ahead of `today`, or one that repeats.
    public static func isAhead(_ e: Event, today: LocalDay) -> Bool {
        if !(e.recurrenceRule ?? "").isEmpty { return true }
        guard let start = e.startDate else { return false }
        return LocalDay(e.endDate ?? start) >= today
    }

    /// True for a one-off event that's over: left out unless she switches past events on.
    public static func isPast(_ e: Event, today: LocalDay) -> Bool {
        e.startDate != nil && !isAhead(e, today: today)
    }

    // MARK: One set of rules for the review and the import (architect 8)

    static func clean(_ s: String?) -> String { (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Still to do, or repeating: an open task. A done one-off is history.
    public static func isOpen(_ t: Task) -> Bool { t.isDone != true || !clean(t.recurrenceRule).isEmpty }
    /// The name a card files under: its name, or its title when it has none.
    public static func trackerKey(_ c: Card) -> String { (clean(c.name).isEmpty ? clean(c.title) : clean(c.name)).lowercased() }
    public static func canImport(_ t: Task) -> Bool { t.id != nil && !clean(t.title).isEmpty }
    public static func canImport(_ e: Event) -> Bool { e.id != nil && e.startDate != nil && !clean(e.title).isEmpty }
    public static func canImport(_ n: Note) -> Bool {
        guard n.id != nil else { return false }
        if let d = n.drawingData, !d.isEmpty { return true }
        let blocks = n.blocksJSON ?? NebulaBlocks()
        return !clean(n.title).isEmpty || !(n.bodyRTF ?? Data()).isEmpty || !blocks.boxText.isEmpty || !blocks.inkLines.isEmpty
    }
    public static func canImport(_ r: Reference) -> Bool { r.id != nil && !(clean(r.title).isEmpty && clean(r.url).isEmpty) }
    public func canImport(_ c: Conversation) -> Bool {
        c.id != nil && (messages ?? []).contains { $0.conversation == c.id && !Self.clean($0.content).isEmpty }
    }

    /// The import's own lists, each filtered by the rules it files by, so the number the review
    /// promises is the number filed.
    public var areaList: [Area] { (areas ?? []).filter { $0.id != nil && !Self.clean($0.name).isEmpty } }
    public var goalList: [Goal] { (goals ?? []).filter { $0.id != nil && !Self.clean($0.title).isEmpty } }
    public var openTasks: [Task] { (tasks ?? []).filter { Self.canImport($0) && Self.isOpen($0) } }
    public var doneTasks: [Task] { (tasks ?? []).filter { Self.canImport($0) && !Self.isOpen($0) } }
    public func eventsAhead(today: LocalDay) -> [Event] { (events ?? []).filter { Self.canImport($0) && Self.isAhead($0, today: today) } }
    public func eventsPast(today: LocalDay) -> [Event] { (events ?? []).filter { Self.canImport($0) && Self.isPast($0, today: today) } }
    public var habitList: [Habit] { (habits ?? []).filter { $0.id != nil && !Self.clean($0.title).isEmpty } }
    /// Habits that are no routine's step: in Mira, a habit used as a step is that step.
    public var habitsNotSteps: [Habit] {
        let steps = Set((routineSteps ?? []).compactMap(\.habit))
        return habitList.filter { !steps.contains($0.id ?? "") }
    }
    public var routineList: [Routine] { (routines ?? []).filter { $0.id != nil && !Self.clean($0.title).isEmpty } }
    public var personList: [Person] { (people ?? []).filter { $0.id != nil && !Self.clean($0.name).isEmpty } }
    public var plainLists: [List] { (lists ?? []).filter { $0.id != nil && !Self.clean($0.title).isEmpty && Self.collectionMatch($0) == nil } }
    public var thingLists: [List] { (lists ?? []).filter { $0.id != nil && !Self.clean($0.title).isEmpty && Self.collectionMatch($0) != nil } }
    public var bookList: [Book] { (books ?? []).filter { $0.id != nil && !Self.clean($0.title).isEmpty } }
    public var noteList: [Note] { (notes ?? []).filter(Self.canImport) }
    public var referenceList: [Reference] { (references ?? []).filter(Self.canImport) }
    public var chatList: [Conversation] { (conversations ?? []).filter(canImport) }
    public var trackerCards: [Card] { (cards ?? []).filter { $0.id != nil && !Self.isInboxCard($0) && !Self.trackerKey($0).isEmpty } }
    public var inboxCards: [Card] { (cards ?? []).filter { $0.id != nil && Self.isInboxCard($0) } }

    /// What each group would bring in, before anything already imported is taken out.
    public func counts(today: LocalDay) -> [NebulaGroup: Int] {
        [
            .areas: areaList.count,
            .projects: goalList.count,
            .openTasks: openTasks.count,
            .events: eventsAhead(today: today).count,
            .pastEvents: eventsPast(today: today).count,
            .habits: habitsNotSteps.count,
            .routines: routineList.count,
            .people: personList.count,
            .lists: plainLists.count,
            .collections: thingLists.count + bookList.count,
            .trackers: Set(trackerCards.map(Self.trackerKey)).count,
            .notes: noteList.count + referenceList.count,
            .doneTasks: doneTasks.count,
            .chats: chatList.count,
        ]
    }

    /// The words an Inbox leftover is filed under.
    public static func inboxTitle(_ c: Card) -> String {
        let name = clean(c.name).isEmpty ? "Listening" : clean(c.name)
        return clean(c.title).isEmpty ? name : "\(name): \(clean(c.title))"
    }

    /// What waits in Inbox: things Mira has no home for yet.
    public var inboxLeftovers: [String] { inboxCards.map(Self.inboxTitle) }
}
