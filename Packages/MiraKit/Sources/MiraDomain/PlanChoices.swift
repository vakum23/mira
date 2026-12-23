import Foundation
import SwiftData
import MiraCore
import MiraModel

/// What she chose for one thing Plan my day offered to move (UX review W4).
public enum PlanChoice: Equatable, Sendable {
    /// It stays today.
    case keep
    /// It goes to this day: the one Mira picked, or one she chose.
    case move(LocalDay)
    /// She deletes it: it goes to Trash, with Undo (build 13, 1.5: "Let go" became "Delete").
    case delete
}

extension Commands {
    /// Plan my day with her choices: each row moves to its day, stays, or goes to Trash; a row she
    /// didn't touch moves where Mira planned. One change, one Undo.
    public func apply(_ moves: [DayPlanner.Move], choices: [UUID: PlanChoice]) -> Undo {
        let ids = moves.map(\.id)
        let entries = ((try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { ids.contains($0.id) }))) ?? [])
        var undos: [Undo] = []
        var moved = 0, deleted = 0
        for m in moves {
            guard let e = entries.first(where: { $0.id == m.id }) else { continue }
            switch choices[m.id] ?? .move(m.to) {
            case .keep: continue
            case .move(let day): undos.append(move(e, to: .day(day))); moved += 1
            case .delete: undos.append(delete(e)); deleted += 1
            }
        }
        return Undo.combined(PlanChoices.message(moved: moved, deleted: deleted), undos)
    }
}

public enum PlanChoices {
    /// "Moved 3 things to later this week · deleted 1".
    public static func message(moved: Int, deleted: Int) -> String {
        var parts: [String] = []
        if moved > 0 { parts.append(moved == 1 ? "Moved 1 thing to later this week" : "Moved \(moved) things to later this week") }
        if deleted > 0 { parts.append(parts.isEmpty ? "Deleted \(deleted)" : "deleted \(deleted)") }
        return parts.isEmpty ? "Nothing moved" : parts.joined(separator: " · ")
    }

    /// The button, saying what a tap will do: "Move all 32", "Move 30 · delete 1", "Delete 2".
    public static func button(_ moves: [DayPlanner.Move], _ choices: [UUID: PlanChoice]) -> String {
        let (moved, deleted) = tally(moves, choices)
        if moved == 0 && deleted == 0 { return "Nothing to move" }
        var parts: [String] = []
        if moved > 0 { parts.append(moved == moves.count ? (moved == 1 ? "Move it" : "Move all \(moved)") : "Move \(moved)") }
        if deleted > 0 { parts.append(parts.isEmpty ? "Delete \(deleted)" : "delete \(deleted)") }
        return parts.joined(separator: " · ")
    }

    /// The folded card's line once it's done: "Moved 30 things to later this week · deleted 1".
    public static func done(_ moves: [DayPlanner.Move], _ choices: [UUID: PlanChoice]) -> String {
        let (moved, deleted) = tally(moves, choices)
        return message(moved: moved, deleted: deleted)
    }

    static func tally(_ moves: [DayPlanner.Move], _ choices: [UUID: PlanChoice]) -> (Int, Int) {
        var moved = 0, deleted = 0
        for m in moves {
            switch choices[m.id] ?? .move(m.to) {
            case .move: moved += 1
            case .delete: deleted += 1
            case .keep: break
            }
        }
        return (moved, deleted)
    }

    /// How many rows will change, for the button: "Move 3".
    public static func changes(_ moves: [DayPlanner.Move], _ choices: [UUID: PlanChoice]) -> Int {
        moves.filter { (choices[$0.id] ?? .move($0.to)) != .keep }.count
    }
}
