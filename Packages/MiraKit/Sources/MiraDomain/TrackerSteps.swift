import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Commands {
    /// One tap on a book or show's tile: moves where she is on by `step` pages or episodes, never
    /// past the end. The same log as saying where she stopped.
    public func stepForward(_ tracker: Tracker, by step: Double, on day: LocalDay) -> (undo: Undo, askToFinish: Bool) {
        let q = Queries(context)
        let now = q.reached(tracker, through: day)
        let total = q.thing(of: tracker)?.total.flatMap { $0 > 0 ? $0 : nil }
        return logReached(tracker, page: max(now, min(total ?? .infinity, now + step)), on: day)
    }
}
