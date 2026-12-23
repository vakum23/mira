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
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?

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
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?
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
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?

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
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?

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
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?
    /// The days it's for (V7): a `RoutineDays`, or nil for every day.
    public var repeatData: Data?

    @Relationship(deleteRule: .nullify, inverse: \Habit.routine)
    public var habits: [Habit]? = []

    public init(title: String, timeMinute: Int? = nil, steps: [RoutineStep] = []) {
        self.title = title
        self.timeMinute = timeMinute
        self.stepsData = BlobCoding.encode(steps)
    }
}

extension Routine {
    /// The days it's for; nil is every day.
    public var days: RoutineDays? {
        get { BlobCoding.decode(RoutineDays.self, from: repeatData) }
        set { repeatData = BlobCoding.encode(newValue) }
    }

    /// True when it's for `day`.
    public func isDue(on day: LocalDay) -> Bool { days?.isDue(on: day) ?? true }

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
    /// Cards she hid for this day only, such as "plan" or "noticed" (V6). Synced, like `dismissedStart`.
    public var hiddenCards: [String] = []

    public init(day: LocalDay) {
        self.dayISO = day.iso
    }
}

/// A tick-off list in Library › Collections, such as "2027 big things" or a shopping list.
@Model
public final class MasterList {
    public var id: UUID = UUID()
    public var title: String = ""
    public var lines: [String] = []
    public var sortOrder: Double = 0
    public var deletedAt: Date?
    /// The Nebula id it was imported from (V6), so a second import, on any device, makes no doubles.
    public var nebulaID: String?
    /// Which lines are ticked (V8), by place, beside `lines`. Shorter than the lines (every list
    /// from before V8 has none) reads as unticked; read it through `isDone(line:)`. Only the
    /// list commands change it, always in step with the lines.
    public var lineDone: [Bool] = []

    public init(title: String, lines: [String] = [], lineDone: [Bool] = []) {
        self.title = title
        self.lines = lines
        self.lineDone = lineDone
    }

    /// Whether the line at `index` is ticked. A line past the end of `lineDone` is not.
    public func isDone(line index: Int) -> Bool {
        lineDone.indices.contains(index) && lineDone[index]
    }

    /// A tick for every line, as many as there are lines: unticked where `lineDone` runs short,
    /// and anything past the last line dropped.
    public var ticks: [Bool] {
        lines.indices.map { isDone(line: $0) }
    }
}

/// Which device calendars show in Mira. Events stay in EventKit and are never copied.
@Model
public final class CalendarLink {
    public var id: UUID = UUID()
    public var ekIdentifier: String = ""
    public var title: String = ""
    /// Before V6 the choice was stored as hidden; kept in step with `isShown` for older builds.
    public var isHidden: Bool = false
    /// She switched it on (V6). A calendar with no link, or a link that is off, stays out of Mira.
    public var isShown: Bool = false
    /// The calendar's account ("iCloud", "Gmail") (V6), to match a calendar on another device,
    /// where its identifier differs, by title and account.
    public var account: String?

    public init(ekIdentifier: String, title: String, account: String? = nil, isShown: Bool = false) {
        self.ekIdentifier = ekIdentifier
        self.title = title
        self.account = account
        self.isShown = isShown
        self.isHidden = !isShown
    }
}

/// After the V5 to V6 stage. Until V6 a calendar with no link, or with `isHidden` false, showed;
/// now only calendars she switched on show. Each link keeps the choice it had, and calendars on
/// this device that had no link yet (so they showed) are switched on once, the next time Mira
/// reads the device's calendars (`CalendarUpgrade.pending`). Safe to run again.
public enum CalendarUpgrade {
    /// Where "keep this device's unseen calendars on, once" is kept until Mira next lists calendars.
    public static let pendingKey = "mira.calendarsKeepUnseenOn"
    public static var defaults: UserDefaults { MiraDefaults.shared }

    public static func fill(_ context: ModelContext) {
        for link in (try? context.fetch(FetchDescriptor<CalendarLink>())) ?? [] {
            link.isShown = !link.isHidden
        }
        defaults.set(true, forKey: pendingKey)
    }

    /// Inside the version 6 stage, which reads version 6's frozen calendar links.
    static func fillFrozen(_ context: ModelContext) {
        for link in (try? context.fetch(FetchDescriptor<MiraSchemaV6.CalendarLink>())) ?? [] {
            link.isShown = !link.isHidden
        }
        defaults.set(true, forKey: pendingKey)
    }

    /// True once after an upgrade from V5, until `Commands.adoptCalendars` has run.
    public static var pending: Bool { defaults.bool(forKey: pendingKey) }
    public static func done() { defaults.removeObject(forKey: pendingKey) }
}
