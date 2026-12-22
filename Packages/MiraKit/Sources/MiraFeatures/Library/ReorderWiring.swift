import SwiftUI
import MiraCore
import MiraDomain
import MiraDesign

/// Move up / Move down for a row of a list ordered by a Double field, each through the list's
/// own move command with its Undo ("I should be able to reorder anything", astrid, Dec 21).
@MainActor
func listMoves<T: AnyObject>(_ session: MiraSession, _ list: [T], _ item: T, within whole: [T]? = nil,
                             _ move: @escaping (MiraDomain.Commands, T, [T], T?) -> Undo) -> ReorderMoves {
    let up = Commands.neighbour(list, of: item, by: -1)
    var down = Commands.neighbour(list, of: item, by: 1)
    // A shown part of a longer list (a fold): "down" past the part's last row goes before the
    // row that follows it in the whole list, not to the very end.
    if down.ok, down.before == nil, let whole, let i = list.firstIndex(where: { $0 === item }),
       let at = whole.firstIndex(where: { $0 === list[i + 1] }) {
        down.before = at + 1 < whole.count ? whole[at + 1] : nil
    }
    return ReorderMoves(
        up: up.ok ? { session.perform { move($0, item, list, up.before) } } : nil,
        down: down.ok ? { session.perform { move($0, item, list, down.before) } } : nil)
}

/// A dropped row's id put just before `target` (nil: last), through the same move command.
@MainActor
func listDrop<T: AnyObject>(_ session: MiraSession, _ list: [T], id: String, idOf: (T) -> UUID, before target: T?,
                            _ move: @escaping (MiraDomain.Commands, T, [T], T?) -> Undo) {
    guard let item = list.first(where: { idOf($0).uuidString == id }), item !== target else { return }
    session.perform { move($0, item, list, target) }
}
