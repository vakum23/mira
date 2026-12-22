import Foundation
import MiraCore
import MiraModel

/// What the delete confirmations say. Trash keeps no list of what was let go, and that list would
/// need a new stored property, so restoring from Trash brings back a project without the tasks it
/// kept, or an area without its projects. Undo, while its toast shows, brings back everything. The
/// sheets say so plainly (QA, Dec 21).
public enum DeleteWords {
    /// A project with open tasks: keep them, or delete them too.
    public static func project(tasks n: Int) -> String {
        "It has \(n) \(n == 1 ? "task" : "tasks"). Delete them too and they come back with it from Trash. "
            + "Keep \(n == 1 ? "it" : "them") and \(n == 1 ? "it stays" : "they stay") where \(n == 1 ? "it is" : "they are"), "
            + "but the project comes back from Trash without \(n == 1 ? "it" : "them")."
    }

    /// An area, with the projects under it.
    public static func area(projects n: Int) -> String {
        n == 0
            ? "Anything filed under it stays, with no area. Brought back from Trash, it comes back empty."
            : "Its \(n == 1 ? "project stays" : "\(n) projects stay"), with everything in \(n == 1 ? "it" : "them"). "
                + "They just won’t have an area. Brought back from Trash, the area comes back empty."
    }
}

extension Queries {
    /// The habit a routine step counts toward, while it is live: none once the habit is in Trash
    /// or archived, and back again when it is restored (QA, Dec 21: the "habit" tag stayed).
    public func habit(for step: RoutineStep) -> Habit? {
        guard let id = step.habitID else { return nil }
        return habits().first { $0.id == id }
    }
}
