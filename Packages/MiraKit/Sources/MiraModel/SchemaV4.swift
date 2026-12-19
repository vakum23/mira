import Foundation
import SwiftData
import MiraCore

/// Version 4's planning, people and notebook models, frozen as they shipped (Dec 18), so a
/// version 1 to 4 store knows what it is migrating from. These eight point at each other, so
/// they're frozen together. Never edit these; change the live models and add a version instead.
extension MiraSchemaV4 {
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


        public var project: MiraSchemaV4.Project?
        public var milestone: MiraSchemaV4.Milestone?
        public var area: MiraSchemaV4.Area?
        public var people: [MiraSchemaV4.Person]? = []

        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV4.Occurrence.entry)
        public var occurrences: [MiraSchemaV4.Occurrence]? = []

        @Relationship(inverse: \MiraSchemaV4.CaptureLine.entry)
        public var sourceLine: MiraSchemaV4.CaptureLine?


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

        public var entry: MiraSchemaV4.Entry?


        public init() {}
    }

    @Model
    public final class Area {
        public var id: UUID = UUID()
        public var name: String = ""
        public var sortOrder: Double = 0
        public var archivedAt: Date?
        public var deletedAt: Date?

        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV4.Project.area)
        public var projects: [MiraSchemaV4.Project]? = []
        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV4.Entry.area)
        public var entries: [MiraSchemaV4.Entry]? = []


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

        public var area: MiraSchemaV4.Area?

        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV4.Entry.project)
        public var entries: [MiraSchemaV4.Entry]? = []
        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV4.Milestone.project)
        public var milestones: [MiraSchemaV4.Milestone]? = []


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

        public var project: MiraSchemaV4.Project?
        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV4.Entry.milestone)
        public var entries: [MiraSchemaV4.Entry]? = []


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

        @Relationship(deleteRule: .nullify, inverse: \MiraSchemaV4.Entry.people)
        public var entries: [MiraSchemaV4.Entry]? = []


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

        @Relationship(deleteRule: .cascade, inverse: \MiraSchemaV4.CaptureLine.page)
        public var lines: [MiraSchemaV4.CaptureLine]? = []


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
        public var page: MiraSchemaV4.Page?
        public var entry: MiraSchemaV4.Entry?


        public init() {}
    }
}
