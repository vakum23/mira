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

    public var today: LocalDay { commands.today() }
    public var queries: Queries { Queries(commands.context) }

    public init(context: ModelContext, today: @escaping () -> LocalDay = { LocalDay.today() }) {
        self.commands = MiraDomain.Commands(context: context, today: today)
    }

    /// Runs a command and shows its Undo.
    public func perform(_ command: (MiraDomain.Commands) throws -> Undo) rethrows {
        let undo = try command(commands)
        toasts.show(undo)
    }

    public func emptyTrash() {
        toasts.show(commands.emptyTrash(), onExpire: { [commands] in commands.commitPendingPurge() })
    }
}
