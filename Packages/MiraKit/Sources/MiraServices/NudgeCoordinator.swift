import Foundation
import Observation
import MiraCore
import MiraModel
import MiraDomain

/// Nudge settings kept on this device.
public enum NudgePreferences {
    static let key = "mira.nudgeSettings"

    public static func load(_ defaults: UserDefaults = .standard) -> NudgeSettings {
        guard let data = defaults.data(forKey: key),
              let s = try? JSONDecoder().decode(NudgeSettings.self, from: data) else { return .standard }
        return s
    }

    /// The week's first day from the app's preferences, so the notification and Today agree.
    public static func weekStart(_ defaults: UserDefaults = .standard) -> Weekday {
        struct Only: Decodable { var weekStart: Weekday? }
        guard let data = defaults.data(forKey: "mira.preferences"),
              let p = try? JSONDecoder().decode(Only.self, from: data) else { return .monday }
        return p.weekStart ?? .monday
    }

    /// What the planner reads from the app's preferences: your name, awake hours, and whether
    /// the Start and Close out cards are on.
    public static func ritualPreferences(_ defaults: UserDefaults = .standard) -> (name: String?, awakeStart: Int, start: Bool, close: Bool) {
        struct Only: Decodable { var name: String?; var awakeStart: Int?; var startRitual: Bool?; var closeRitual: Bool? }
        guard let data = defaults.data(forKey: "mira.preferences"),
              let p = try? JSONDecoder().decode(Only.self, from: data) else { return (nil, AwakeHours.standard.start, true, true) }
        return (p.name, p.awakeStart ?? AwakeHours.standard.start, p.startRitual ?? true, p.closeRitual ?? true)
    }

    public static func save(_ settings: NudgeSettings, _ defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(settings), forKey: key)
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
        let noticed = settings.enabled.contains(.noticed)
            ? queries.noticed(today: today, weekStart: NudgePreferences.weekStart(), off: settings.noticedOffKinds) : nil
        let prefs = NudgePreferences.ritualPreferences()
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
