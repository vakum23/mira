import Foundation
import SwiftData
import MiraCore

/// A life area, such as Writing or Side projects. Areas have no colour.
@Model
public final class Area {
    public var id: UUID = UUID()
    public var name: String = ""
    public var sortOrder: Double = 0
    public var archivedAt: Date?
    public var deletedAt: Date?

    @Relationship(deleteRule: .nullify, inverse: \Project.area)
    public var projects: [Project]? = []
    @Relationship(deleteRule: .nullify, inverse: \Entry.area)
    public var entries: [Entry]? = []

    public init(name: String, sortOrder: Double = 0) {
        self.name = name
        self.sortOrder = sortOrder
    }
}

/// Progress and "next step" are never stored: see `Queries.progress(of:)`.
@Model
public final class Project {
    public var id: UUID = UUID()
    public var title: String = ""
    public var why: String = ""
    /// What finished looks like.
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
    /// When she marked it done (V5). nil while it isn't.
    public var finishedAt: Date?

    public var area: Area?

    @Relationship(deleteRule: .nullify, inverse: \Entry.project)
    public var entries: [Entry]? = []
    @Relationship(deleteRule: .cascade, inverse: \Milestone.project)
    public var milestones: [Milestone]? = []

    public init(title: String, why: String = "", status: ProjectStatus = .active, isFocus: Bool = false) {
        self.title = title
        self.why = why
        self.statusRaw = status.rawValue
        self.isFocus = isFocus
    }
}

extension Project {
    public var status: ProjectStatus {
        get { ProjectStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    public var deadline: LocalDay? {
        get { deadlineISO.flatMap(LocalDay.init(iso:)) }
        set { deadlineISO = newValue?.iso }
    }

    public var deadlineKind: DeadlineKind? {
        get { deadlineKindRaw.flatMap(DeadlineKind.init(rawValue:)) }
        set { deadlineKindRaw = newValue?.rawValue }
    }

    public var orderedMilestones: [Milestone] {
        (milestones ?? []).filter { $0.deletedAt == nil }.sorted { $0.order < $1.order }
    }
}

@Model
public final class Milestone {
    public var id: UUID = UUID()
    public var title: String = ""
    public var dayISO: String?
    public var isDone: Bool = false
    public var order: Int = 0
    public var deletedAt: Date?

    public var project: Project?
    @Relationship(deleteRule: .nullify, inverse: \Entry.milestone)
    public var entries: [Entry]? = []

    public init(title: String, order: Int, day: LocalDay? = nil) {
        self.title = title
        self.order = order
        self.dayISO = day?.iso
    }
}

extension Milestone {
    public var day: LocalDay? {
        get { dayISO.flatMap(LocalDay.init(iso:)) }
        set { dayISO = newValue?.iso }
    }
}

/// Streaks, rings and week dots are derived from logs: see `HabitStats`.
@Model
public final class Habit {
    public var id: UUID = UUID()
    public var title: String = ""
    public var rhythmData: Data?
    public var unit: String?
    public var sourceRaw: String = HabitSource.manual.rawValue
    /// The HealthKit quantity it reads, such as "stepCount", when the source is Health.
    public var healthType: String?
    public var startedOnISO: String?
    public var isPaused: Bool = false
    public var archivedAt: Date?
    public var sortOrder: Double = 0
    public var createdAt: Date = Date()
    public var deletedAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \HabitLog.habit)
    public var logs: [HabitLog]? = []
    public var routine: Routine?

    public init(title: String, rhythm: HabitRhythm, unit: String? = nil, source: HabitSource = .manual) {
        self.title = title
        self.rhythmData = BlobCoding.encode(rhythm)
        self.unit = unit
        self.sourceRaw = source.rawValue
    }
}

extension Habit {
    public var rhythm: HabitRhythm {
        get { BlobCoding.decode(HabitRhythm.self, from: rhythmData) ?? .daily }
        set { rhythmData = BlobCoding.encode(newValue) }
    }

    public var source: HabitSource {
        get { HabitSource(rawValue: sourceRaw) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }

    public var startedOn: LocalDay? {
        get { startedOnISO.flatMap(LocalDay.init(iso:)) }
        set { startedOnISO = newValue?.iso }
    }

    /// Value per day, summing duplicate logs that can arrive from two devices.
    public var valuesByDay: [LocalDay: Double] {
        var out: [LocalDay: Double] = [:]
        for log in logs ?? [] where log.deletedAt == nil {
            if let d = LocalDay(iso: log.dayISO) { out[d, default: 0] += log.value }
        }
        return out
    }
}

@Model
public final class HabitLog {
    public var id: UUID = UUID()
    public var dayISO: String = ""
    public var value: Double = 1
    public var createdAt: Date = Date()
    public var deletedAt: Date?
    public var habit: Habit?

    public init(day: LocalDay, value: Double = 1, habit: Habit) {
        self.dayISO = day.iso
        self.value = value
        self.habit = habit
    }
}

@Model
public final class Routine {
    public var id: UUID = UUID()
    public var title: String = ""
    public var timeMinute: Int?
    public var stepsData: Data?
    public var sortOrder: Double = 0
    public var deletedAt: Date?

    @Relationship(deleteRule: .nullify, inverse: \Habit.routine)
    public var habits: [Habit]? = []

    public init(title: String, timeMinute: Int? = nil, steps: [RoutineStep] = []) {
        self.title = title
        self.timeMinute = timeMinute
        self.stepsData = BlobCoding.encode(steps)
    }
}

extension Routine {
    public var steps: [RoutineStep] {
        get { BlobCoding.decode([RoutineStep].self, from: stepsData) ?? [] }
        set { stepsData = BlobCoding.encode(newValue) }
    }
}

/// One day's rituals: the intention from Start the day and the note from Close out.
@Model
public final class DayRecord {
    public var id: UUID = UUID()
    public var dayISO: String = ""
    public var intention: String = ""
    public var startedAt: Date?
    public var closedAt: Date?
    public var closeNote: String = ""
    public var dismissedStart: Bool = false
    /// Routine steps checked off on this day, by step id.
    public var doneStepIDs: [String] = []
    public var deletedAt: Date?

    public init(day: LocalDay) {
        self.dayISO = day.iso
    }
}

/// A long-lived list on Year › Lists, such as "2027 big things".
@Model
public final class MasterList {
    public var id: UUID = UUID()
    public var title: String = ""
    public var lines: [String] = []
    public var sortOrder: Double = 0
    public var deletedAt: Date?

    public init(title: String, lines: [String] = []) {
        self.title = title
        self.lines = lines
    }
}

/// Which device calendars show in Mira. Events stay in EventKit and are never copied.
@Model
public final class CalendarLink {
    public var id: UUID = UUID()
    public var ekIdentifier: String = ""
    public var title: String = ""
    public var isHidden: Bool = false

    public init(ekIdentifier: String, title: String, isHidden: Bool = false) {
        self.ekIdentifier = ekIdentifier
        self.title = title
        self.isHidden = isHidden
    }
}
