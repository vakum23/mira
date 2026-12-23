import Foundation
import Observation
import MiraCore
import MiraModel
import MiraDomain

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
        Queries(commands.context).plannedNudges(today: commands.today(), minuteNow: minuteNow(), settings: settings,
                                                shownToday: shownToday)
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
        case .delete:
            // To Trash, or only today's turn of a repeat (build 13, 1.5: was "Let go").
            undo = commands.delete(entry, on: entry.isRepeating ? today : nil)
        case .later, .open, .moveOpen:
            undo = nil
        }
        Task { await replan() }
        return undo
    }
}
