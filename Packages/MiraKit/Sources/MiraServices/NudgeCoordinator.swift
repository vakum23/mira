import Foundation
import Observation
import MiraCore
import MiraModel
import MiraDomain

/// Nudge settings kept on this device, in the same shared store as her preferences.
public enum NudgePreferences {
    static let key = "mira.nudgeSettings"

    public static func load(_ defaults: UserDefaults = MiraDefaults.shared) -> NudgeSettings {
        MiraDefaults.moveFromStandard([Preferences.key, key], to: defaults)
        guard let data = defaults.data(forKey: key),
              let s = try? JSONDecoder().decode(NudgeSettings.self, from: data) else { return .standard }
        return s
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
    /// means reminders only, and quiet hours follow the awake hours unless she set her own.
    public static func effective(_ settings: NudgeSettings, _ p: Preferences) -> NudgeSettings {
        var s = settings
        s.remindersOnly = p.proactivity == .quiet
        if s.ownQuietHours != true { (s.quietStart, s.quietEnd) = p.awake.quiet }
        return s
    }

    /// Forgets this device's nudge settings (Delete everything).
    public static func reset(_ defaults: UserDefaults = MiraDefaults.shared) {
        defaults.removeObject(forKey: key)
    }
}

/// Plans nudges from the store and hands them to the scheduler. Call `replan()` on app open,
/// after each change, and from background refresh. Nudge buttons call the same commands as the app.
@MainActor
public final class NudgeCoordinator {
    public let scheduler: NudgeScheduler
    private let commands: MiraDomain.Commands
    private let minuteNow: () -> Int
    public var settings: NudgeSettings {
        didSet { NudgePreferences.save(settings); Task { await replan() } }
    }

    public init(commands: MiraDomain.Commands, scheduler: NudgeScheduler, minuteNow: @escaping () -> Int,
                settings: NudgeSettings = NudgePreferences.load()) {
        self.commands = commands
        self.scheduler = scheduler
        self.minuteNow = minuteNow
        self.settings = settings
    }

    /// What would be scheduled now. Also used by Settings to preview the day.
    public func plan(shownToday: Int = 0) -> [PlannedNudge] {
        let today = commands.today()
        let queries = Queries(commands.context)
        let inputs = queries.nudgeInputs(today: today)
        let preferences = Preferences.load()
        let settings = NudgePreferences.effective(settings, preferences)
        let noticed = settings.enabled.contains(.noticed)
            ? queries.noticed(today: today, weekStart: preferences.weekStart, off: settings.noticedOffKinds) : nil
        let prefs = (name: preferences.name, awakeStart: preferences.awake.start,
                     start: preferences.startRitual, close: preferences.closeRitual)
        return NudgePlanner.plan(today: today, minuteNow: minuteNow(), settings: settings,
                                 timed: inputs.timed, projects: inputs.projects, anytime: inputs.anytime,
                                 noticed: noticed, alreadyShownToday: shownToday,
                                 rituals: queries.ritualInputs(today: today), name: prefs.name,
                                 awakeStart: prefs.awakeStart, startRitual: prefs.start, closeRitual: prefs.close)
    }

    public func replan() async {
        let shown = await scheduler.shownToday()
        await scheduler.replace(with: plan(shownToday: shown))
    }

    /// Applies a nudge button. Returns the Undo so the app can show it if open.
    @discardableResult
    public func handle(_ action: NudgeAction, subjectID: String, kind: NudgeKind) -> Undo? {
        let queries = Queries(commands.context)
        if kind == .startDay || kind == .closeOut {
            // The subject is the day. Only Close out has a button; a tap just opens Today.
            guard action == .moveOpen, let day = LocalDay(iso: subjectID) else { return nil }
            let undo = commands.moveOpen(from: day)
            Task { await replan() }
            return undo
        }
        guard let entry = queries.entry(id: subjectID) else { return nil }
        let today = commands.today()
        let undo: Undo?
        switch action {
        case .done:
            undo = entry.isDone ? nil : commands.toggleDone(entry, on: entry.isRepeating ? today : nil)
        case .tomorrow:
            undo = commands.move(entry, to: .day(today.adding(days: 1)),
                                 scope: entry.isRepeating ? .thisDayOnly : .everyTime, from: entry.isRepeating ? today : nil)
        case .today:
            undo = commands.move(entry, to: .day(today))
        case .letGo:
            undo = commands.letGo(entry, on: entry.isRepeating ? today : nil)
        case .later, .open, .moveOpen:
            undo = nil
        }
        Task { await replan() }
        return undo
    }
}
