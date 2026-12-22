import Foundation
import SwiftData
import MiraCore

/// Version 6's models, frozen as they shipped (Dec 19 to build 10), so a version 6 store knows what
/// it is migrating from. They point at each other, so they're frozen together. Never edit these;
/// change the live models and add a version instead. (FilingRule and MiraAction are unchanged.)
extension MiraSchemaV6 {
    @Model
    public final class Entry {
        public var id: UUID = UUID()
        public var kindRaw: String = EntryKind.task.rawValue
        public var title: String = ""
        public var body: String = ""
        public var dayISO: String?
        public var startMinute: Int?
        public var durationMinutes: Int?
        public var isAnytime: Bool = false
        public var statusRaw: String = EntryStatus.open.rawValue
        public var doneAt: Date?
        public var repeatData: Data?
        public var stateRaw: String = EntryState.filed.rawValue
        public var subtasksData: Data?
        public var topic: String?
        public var isPinned: Bool = false
        public var calendarItemID: String?
        public var suggestion: String?
        public var sortOrder: Double = 0
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?
        public var nebulaID: String?
        public var project: MiraSchemaV6.Project?
        public var milestone: MiraSchemaV6.Milestone?
        public var area: MiraSchemaV6.Area?
        public var people: [MiraSchemaV6.Person]? = []
        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV6.Occurrence.entry)
        public var occurrences: [MiraSchemaV6.Occurrence]? = []
        @Relationship(inverse: \MiraSchemaV6.CaptureLine.entry)
        public var sourceLine: MiraSchemaV6.CaptureLine?

        public init() {}
    }

    @Model
    public final class Occurrence {
        public var id: UUID = UUID()
        public var dayISO: String = ""
        public var statusRaw: String = EntryStatus.open.rawValue
        public var doneAt: Date?
        public var isSkipped: Bool = false
        public var titleOverride: String?
        public var startMinuteOverride: Int?
        public var durationOverride: Int?
        public var movedToDayISO: String?
        public var updatedAt: Date = Date()
        public var entry: MiraSchemaV6.Entry?

        public init() {}
    }

    @Model
    public final class Area {
        public var id: UUID = UUID()
        public var name: String = ""
        public var sortOrder: Double = 0
        public var archivedAt: Date?
        public var deletedAt: Date?
        public var nebulaID: String?
        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV6.Project.area)
        public var projects: [MiraSchemaV6.Project]? = []
        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV6.Entry.area)
        public var entries: [MiraSchemaV6.Entry]? = []

        public init() {}
    }

    @Model
    public final class Project {
        public var id: UUID = UUID()
        public var title: String = ""
        public var why: String = ""
        public var doneMeans: String = ""
        public var deadlineISO: String?
        public var deadlineKindRaw: String?
        public var statusRaw: String = ProjectStatus.active.rawValue
        public var isFocus: Bool = false
        public var links: [String] = []
        public var sortOrder: Double = 0
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?
        public var nebulaID: String?
        public var finishedAt: Date?
        public var area: MiraSchemaV6.Area?
        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV6.Entry.project)
        public var entries: [MiraSchemaV6.Entry]? = []
        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV6.Milestone.project)
        public var milestones: [MiraSchemaV6.Milestone]? = []

        public init() {}
    }

    @Model
    public final class Milestone {
        public var id: UUID = UUID()
        public var title: String = ""
        public var dayISO: String?
        public var isDone: Bool = false
        public var order: Int = 0
        public var deletedAt: Date?
        public var nebulaID: String?
        public var project: MiraSchemaV6.Project?
        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV6.Entry.milestone)
        public var entries: [MiraSchemaV6.Entry]? = []

        public init() {}
    }

    @Model
    public final class Habit {
        public var id: UUID = UUID()
        public var title: String = ""
        public var rhythmData: Data?
        public var unit: String?
        public var sourceRaw: String = HabitSource.manual.rawValue
        public var healthType: String?
        public var startedOnISO: String?
        public var isPaused: Bool = false
        public var archivedAt: Date?
        public var sortOrder: Double = 0
        public var createdAt: Date = Date()
        public var deletedAt: Date?
        public var nebulaID: String?
        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV6.HabitLog.habit)
        public var logs: [MiraSchemaV6.HabitLog]? = []
        public var routine: MiraSchemaV6.Routine?

        public init() {}
    }

    @Model
    public final class HabitLog {
        public var id: UUID = UUID()
        public var dayISO: String = ""
        public var value: Double = 1
        public var createdAt: Date = Date()
        public var deletedAt: Date?
        public var habit: MiraSchemaV6.Habit?

        public init() {}
    }

    @Model
    public final class Routine {
        public var id: UUID = UUID()
        public var title: String = ""
        public var timeMinute: Int?
        public var stepsData: Data?
        public var sortOrder: Double = 0
        public var deletedAt: Date?
        public var nebulaID: String?
        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV6.Habit.routine)
        public var habits: [MiraSchemaV6.Habit]? = []

        public init() {}
    }

    @Model
    public final class DayRecord {
        public var id: UUID = UUID()
        public var dayISO: String = ""
        public var intention: String = ""
        public var startedAt: Date?
        public var closedAt: Date?
        public var closeNote: String = ""
        public var dismissedStart: Bool = false
        public var doneStepIDs: [String] = []
        public var deletedAt: Date?
        public var hiddenCards: [String] = []

        public init() {}
    }

    @Model
    public final class MasterList {
        public var id: UUID = UUID()
        public var title: String = ""
        public var lines: [String] = []
        public var sortOrder: Double = 0
        public var deletedAt: Date?
        public var nebulaID: String?

        public init() {}
    }

    @Model
    public final class CalendarLink {
        public var id: UUID = UUID()
        public var ekIdentifier: String = ""
        public var title: String = ""
        public var isHidden: Bool = false
        public var isShown: Bool = false
        public var account: String?

        public init() {}
    }

    @Model
    public final class Tracker {
        public var id: UUID = UUID()
        public var kindRaw: String = TrackerKind.custom.rawValue
        public var name: String = ""
        public var unit: String?
        public var goal: Double?
        public var styleRaw: String = TrackerStyle.count.rawValue
        public var placementRaw: String = TrackerPlacement.today.rawValue
        public var readsHealth: Bool = false
        public var targetDayISO: String?
        public var itemID: UUID?
        public var sortOrder: Double = 0
        public var deletedAt: Date?
        public var nebulaID: String?
        public var configData: Data?
        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV6.TrackerLog.tracker)
        public var logs: [MiraSchemaV6.TrackerLog]? = []

        public init() {}
    }

    @Model
    public final class TrackerLog {
        public var id: UUID = UUID()
        public var dayISO: String = ""
        public var value: Double = 0
        public var label: String?
        public var note: String?
        public var createdAt: Date = Date()
        public var deletedAt: Date?
        public var tracker: MiraSchemaV6.Tracker?

        public init() {}
    }

    @Model
    public final class Person {
        public var id: UUID = UUID()
        public var name: String = ""
        public var about: String = ""
        public var birthdayData: Data?
        public var contactID: String?
        public var createdAt: Date = Date()
        public var deletedAt: Date?
        public var nebulaID: String?
        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV6.Entry.people)
        public var entries: [MiraSchemaV6.Entry]? = []

        public init() {}
    }

    @Model
    public final class LibraryCollection {
        public var id: UUID = UUID()
        public var title: String = ""
        public var styleRaw: String = CollectionStyle.shelf.rawValue
        public var statuses: [String] = ["want to", "in progress", "finished"]
        public var tags: [String] = []
        public var startTag: String?
        public var finishTag: String?
        public var sortOrder: Double = 0
        public var deletedAt: Date?
        public var nebulaID: String?
        public var sourceRaw: String?
        public var itemTypeRaw: String?
        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV6.CollectionItem.collection)
        public var items: [MiraSchemaV6.CollectionItem]? = []

        public init() {}
    }

    @Model
    public final class CollectionItem {
        public var id: UUID = UUID()
        public var title: String = ""
        public var creator: String?
        public var status: String = ""
        public var rating: Int?
        public var tags: [String] = []
        public var note: String = ""
        public var startedAt: Date?
        public var finishedAt: Date?
        public var coverRef: String?
        public var createdAt: Date = Date()
        public var deletedAt: Date?
        public var nebulaID: String?
        public var sourceID: String?
        public var itemTypeRaw: String?
        public var total: Double?
        public var runtime: Int?
        public var year: Int?
        public var link: String?
        @Attribute(.externalStorage) public var photo: Data?
        public var collection: MiraSchemaV6.LibraryCollection?

        public init() {}
    }

    @Model
    public final class Page {
        public var id: UUID = UUID()
        public var dayISO: String = ""
        @Attribute(.externalStorage) public var drawing: Data?
        public var typedText: String?
        public var parsedAt: Date?
        public var paper: String = "dot"
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?
        public var nebulaID: String?
        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV6.CaptureLine.page)
        public var lines: [MiraSchemaV6.CaptureLine]? = []

        public init() {}
    }

    @Model
    public final class CaptureLine {
        public var id: UUID = UUID()
        public var text: String = ""
        public var boundsData: Data?
        public var confidence: Double = 1
        public var mark: String = ""
        public var order: Int = 0
        public var page: MiraSchemaV6.Page?
        public var entry: MiraSchemaV6.Entry?

        public init() {}
    }

}
