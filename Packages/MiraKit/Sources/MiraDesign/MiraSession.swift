import SwiftUI
import SwiftData
import Observation
import MiraCore
import MiraModel
import MiraDomain

/// What every screen needs to change data: the commands, the queries, the toast, and today.
/// Put one in the environment at the app's root.
@MainActor
@Observable
public final class MiraSession {
    public let commands: MiraDomain.Commands
    public let toasts = ToastCenter()
    /// The user's settings. Saved whenever they change.
    public var preferences: Preferences {
        didSet { if preferences != oldValue { preferences.save() } }
    }
    public var weekStart: Weekday { preferences.weekStart }
    /// Show Mira's pencil marks and margin notes.
    public var showMarks: Bool {
        get { preferences.showMarks }
        set { preferences.showMarks = newValue }
    }
    /// Changes Ask Mira has made, newest first, each with its Undo.
    public private(set) var actionLog: [(id: UUID, message: String, undo: Undo)] = []
    /// Bumped after every change and every Undo. Views that list query results read it,
    /// so they redraw when something is added or removed.
    public private(set) var revision = 0
    /// Minutes after midnight now. Injected so previews can sit at 2:20 PM on Dec 17.
    public var minuteNow: () -> Int

    public var today: LocalDay { commands.today() }
    public var queries: Queries { Queries(commands.context) }

    public init(context: ModelContext, today: @escaping () -> LocalDay = { LocalDay.today() },
                minuteNow: @escaping () -> Int = MiraSession.clockMinute) {
        self.commands = MiraDomain.Commands(context: context, today: today)
        self.minuteNow = minuteNow
        self.preferences = Preferences.load()
    }

    /// Runs a change Ask Mira made, shows its Undo, and keeps it in the action log.
    public func performFromAsk(_ command: (MiraDomain.Commands) throws -> Undo) rethrows {
        let undo = try command(commands)
        actionLog.insert((UUID(), undo.message, undo), at: 0)
        changed()
        toasts.show(tracked(undo))
    }

    /// Undoes one entry in Mira's action log.
    public func undoLogged(_ id: UUID) {
        guard let i = actionLog.firstIndex(where: { $0.id == id }) else { return }
        let entry = actionLog.remove(at: i)
        try? entry.undo.revert()
        changed()
    }

    nonisolated public static func clockMinute() -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// Runs a command and shows its Undo.
    public func perform(_ command: (MiraDomain.Commands) throws -> Undo) rethrows {
        let undo = try command(commands)
        changed()
        toasts.show(tracked(undo))
    }

    /// Shows a toast for an Undo made elsewhere (a parse, say), and keeps views in step.
    public func show(_ undo: Undo, onExpire: (() -> Void)? = nil) {
        changed()
        toasts.show(tracked(undo), onExpire: onExpire)
    }

    public func emptyTrash() {
        show(commands.emptyTrash(), onExpire: { [commands] in commands.commitPendingPurge() })
    }

    /// Call after any change made outside `perform`.
    public func changed() { revision += 1 }

    private func tracked(_ undo: Undo) -> Undo {
        Undo(undo.message) { [weak self] in
            try undo.revert()
            self?.changed()
        }
    }
}
