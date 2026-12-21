import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Queries {
    /// `carriedFrom` for many tasks with one fetch: what Today's list and the week read, where a
    /// fetch per row on every redraw made a tick slow to show (UX review P5, W1).
    public func carriedFrom(_ entries: [Entry]) -> [UUID: LocalDay] {
        let on = Dictionary(entries.compactMap { e in e.dayISO.map { (e.id, $0) } }, uniquingKeysWith: { a, _ in a })
        guard !on.isEmpty else { return [:] }
        let carried = MiraAction.Kind.carried.rawValue
        let d = FetchDescriptor<MiraAction>(predicate: #Predicate { $0.kindRaw == carried && $0.undoneAt == nil },
                                            sortBy: [SortDescriptor(\.at, order: .reverse)])
        var seen = Set<UUID>()
        var out: [UUID: LocalDay] = [:]
        for a in (try? context.fetch(d)) ?? [] {
            // Only each task's latest move counts, as in `carriedFrom(_:)`.
            guard let id = a.targetID, let iso = on[id], seen.insert(id).inserted else { continue }
            if let days = a.tagsBefore, days.count == 2, days[1] == iso, let from = LocalDay(iso: days[0]) { out[id] = from }
        }
        return out
    }
}
