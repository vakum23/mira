import Foundation
import MiraCore
import MiraModel
import MiraDomain

extension Queries {
    /// `movedOn(from:)` for every day of a range, with one read of the days after and one of the
    /// moves (the week list asked again for each day card).
    public func movedOn(in range: ClosedRange<LocalDay>) -> [LocalDay: [DayItem]] {
        let next = items(in: range.lowerBound.adding(days: 1)...range.upperBound.adding(days: 1))
        let tasks = next.values.flatMap { $0 }.filter { $0.kind == .task }
        let carried = carriedFrom(tasks.map(\.entry))
        var out: [LocalDay: [DayItem]] = [:]
        for (day, items) in next {
            let from = day.adding(days: -1)
            let moved = items.filter { $0.kind == .task && carried[$0.entry.id] == from }
            if !moved.isEmpty { out[from] = moved }
        }
        return out
    }
}
