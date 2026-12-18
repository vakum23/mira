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
    public var weekStart: Weekday = .monday
    /// Show Mira's pencil marks and margin notes.
    public var showMarks = true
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
