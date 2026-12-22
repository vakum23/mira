import Foundation
import SwiftData
import MiraCore
import MiraModel

/// What the nudge planner needs from the store, as plain values.
public struct NudgeInputs: Sendable {
    public var timed: [TimedItem]
    public var projects: [PacedProject]
    public var anytime: [ResurfaceCandidate]
}

extension Queries {
    /// Timed items for the planner's horizon, projects with deadlines, and Anytime items.
    public func nudgeInputs(today: LocalDay) -> NudgeInputs {
        var timed: [TimedItem] = []
        for offset in 0..<NudgePlanner.horizonDays {
            let day = today.adding(days: offset)
            for item in items(on: day) {
                guard let start = item.startMinute, item.kind != .note, item.status == .open else { continue }
                timed.append(TimedItem(id: item.entry.id.uuidString, title: item.title, day: day,
                                       startMinute: start, isEvent: item.kind == .event, isDone: item.isDone))
            }
        }
        let projects = self.projects().compactMap { p -> PacedProject? in
            guard p.status == .active, let due = p.deadline else { return nil }
            let progress = progress(of: p, today: today)
            return PacedProject(id: p.id.uuidString, title: p.title, startDay: LocalDay(p.createdAt), due: due,
                                done: progress.done, total: progress.total, nextStep: progress.nextStep)
        }
        let anytime = self.anytime().map {
            ResurfaceCandidate(id: $0.id.uuidString, title: $0.title, lastTouched: LocalDay($0.updatedAt))
        }
        return NudgeInputs(timed: timed, projects: projects, anytime: anytime)
    }

    /// Today and tomorrow, for "Start your day" and "Close out the day".
    public func ritualInputs(today: LocalDay) -> [DayRitual] {
        (0..<NudgePlanner.horizonDays).map { offset in
            let day = today.adding(days: offset)
            let record = dayRecord(on: day)
            let things = items(on: day).filter { $0.kind != .note && $0.status != .letGo }
            let tasks = things.filter { $0.kind == .task }
            let first = things.filter { !$0.isDone && $0.startMinute != nil }.min { ($0.startMinute ?? 0) < ($1.startMinute ?? 0) }
            return DayRitual(day: day, started: record?.startedAt != nil || record?.dismissedStart == true,
                             closed: record?.closedAt != nil, things: things.count,
                             firstTitle: first?.title, firstMinute: first?.startMinute,
                             done: tasks.filter(\.isDone).count, total: tasks.count)
        }
    }

    /// The entry a nudge is about, if it still exists.
    public func entry(id: String) -> Entry? {
        guard let uuid = UUID(uuidString: id) else { return nil }
        return try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.id == uuid && $0.deletedAt == nil })).first
    }

    public func project(id: String) -> Project? {
        guard let uuid = UUID(uuidString: id) else { return nil }
        return try? context.fetch(FetchDescriptor<Project>(predicate: #Predicate { $0.id == uuid && $0.deletedAt == nil })).first
    }
}

/// Nudge settings kept on this device, in the same shared store as her preferences.
public enum NudgePreferences {
    static let key = "mira.nudgeSettings"

    public static func load(_ defaults: UserDefaults = MiraDefaults.shared) -> NudgeSettings {
        MiraDefaults.moveFromStandard([Preferences.key, key], to: defaults)
        return saved(defaults) ?? .standard
    }

    /// Her saved nudge settings, or nil when she has never changed any.
    static func saved(_ defaults: UserDefaults) -> NudgeSettings? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(NudgeSettings.self, from: $0) }
    }

    /// The week's first day from her preferences, so the notification and Today agree.
    public static func weekStart(_ defaults: UserDefaults = MiraDefaults.shared) -> Weekday {
        Preferences.load(defaults).weekStart
    }

    /// What the planner reads from her preferences: your name, awake hours, and whether
    /// the Start and Close out cards are on. The one `Preferences.load`, not a copy of its keys.
    public static func ritualPreferences(_ defaults: UserDefaults = MiraDefaults.shared) -> (name: String?, awakeStart: Int, start: Bool, close: Bool) {
        let p = Preferences.load(defaults)
        return (p.name, p.awake.start, p.startRitual, p.closeRitual)
    }

    public static func save(_ settings: NudgeSettings, _ defaults: UserDefaults = MiraDefaults.shared) {
        defaults.set(try? JSONEncoder().encode(settings), forKey: key)
    }

    /// The settings the planner uses: one source per value (architect 7). "Quiet" proactivity
    /// means reminders only, quiet hours follow the awake hours unless she set her own, and the
    /// rituals' times are Planner's.
    public static func effective(_ settings: NudgeSettings, _ p: Preferences) -> NudgeSettings {
        var s = settings
        s.remindersOnly = p.proactivity == .quiet
        if s.ownQuietHours != true { (s.quietStart, s.quietEnd) = p.awake.quiet }
        // Q18: one time per ritual, set in Planner, for the card and the notification.
        (s.startDayMinute, s.closeOutMinute) = (p.startAt, p.closeAt)
        return s
    }

    /// Forgets this device's nudge settings (Delete everything).
    public static func reset(_ defaults: UserDefaults = MiraDefaults.shared) {
        defaults.removeObject(forKey: key)
    }
}

extension Queries {
    /// The nudges planned now, from her saved nudge settings and preferences: the one plan the
    /// phone's notifications and the Watch's nudge card both come from.
    public func plannedNudges(today: LocalDay, minuteNow: Int, settings saved: NudgeSettings = NudgePreferences.load(),
                              preferences: Preferences = Preferences.load(), shownToday: Int = 0) -> [PlannedNudge] {
        let inputs = nudgeInputs(today: today)
        let settings = NudgePreferences.effective(saved, preferences)
        let noticed = settings.enabled.contains(.noticed)
            ? noticed(today: today, weekStart: preferences.weekStart, off: settings.noticedOffKinds) : nil
        return NudgePlanner.plan(today: today, minuteNow: minuteNow, settings: settings,
                                 timed: inputs.timed, projects: inputs.projects, anytime: inputs.anytime,
                                 noticed: noticed, alreadyShownToday: shownToday,
                                 rituals: ritualInputs(today: today), name: preferences.name,
                                 awakeStart: preferences.awake.start, startRitual: preferences.startRitual,
                                 closeRitual: preferences.closeRitual)
    }
}
