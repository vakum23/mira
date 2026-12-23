import SwiftUI

/// What a row can do to move, for `reorderable`: up, down, and "Move to…" another parent
/// (a task to another milestone, say). Each closure goes through a Command with its Undo; a nil
/// one is left out of the menu (the first row has no Move up).
public struct ReorderMoves {
    public var up: (() -> Void)?
    public var down: (() -> Void)?
    /// "Move to…" choices: a parent's name and the move.
    public var destinations: [(title: String, move: () -> Void)]
    /// The submenu's words: "Move to…", or "Move to milestone…" where "Move to…" already means a day.
    public var destinationsLabel = "Move to…"

    public init(up: (() -> Void)? = nil, down: (() -> Void)? = nil, destinations: [(title: String, move: () -> Void)] = []) {
        self.up = up
        self.down = down
        self.destinations = destinations
    }

    public var isEmpty: Bool { up == nil && down == nil && destinations.isEmpty }
}

/// The move items, for a row that already has a long-press menu of its own: put this inside it.
public struct ReorderMenuItems: View {
    let moves: ReorderMoves
    public init(_ moves: ReorderMoves) { self.moves = moves }
    public var body: some View {
        if let up = moves.up { Button("Move up", action: up) }
        if let down = moves.down { Button("Move down", action: down) }
        #if !os(watchOS)
        if !moves.destinations.isEmpty {
            Menu(moves.destinationsLabel) {
                ForEach(Array(moves.destinations.enumerated()), id: \.offset) { _, d in Button(d.title, action: d.move) }
            }
        }
        #endif
    }
}

extension View {
    /// One way to reorder anything she makes (astrid, Dec 21: "I should be able to reorder
    /// anything"). The row drags as `prefix + id`; dropping another row of the same `prefix` on
    /// it calls `dropBefore` with that row's id, to put it just before this one. A long press
    /// offers Move up / Move down / Move to… (pass `menu: false` and put `ReorderMenuItems` in
    /// the row's own menu when it has one), and VoiceOver gets the same as actions.
    ///
    /// - Parameter prefix: names the kind of row ("mira.milestone:"), so only its own kind lands.
    /// - Parameter drags: false when the row is already draggable with the same payload.
    public func reorderable(_ prefix: String, id: String, moves: ReorderMoves, menu: Bool = true, drags: Bool = true,
                            dropBefore: @escaping (String) -> Void) -> some View {
        modifier(ReorderRow(prefix: prefix, id: id, moves: moves, menu: menu, drags: drags, dropBefore: dropBefore))
    }

    /// A place to drop a row last, such as a list's add row.
    public func reorderEnd(_ prefix: String, dropLast: @escaping (String) -> Void) -> some View {
        modifier(ReorderEnd(prefix: prefix, dropLast: dropLast))
    }
}

private struct ReorderRow: ViewModifier {
    let prefix: String
    let id: String
    let moves: ReorderMoves
    let menu: Bool
    let drags: Bool
    let dropBefore: (String) -> Void
    @State private var over = false

    func body(content: Content) -> some View {
        #if os(watchOS)
        content
        #else
        content
            // Where it lands: a line just above this row.
            .overlay(alignment: .top) {
                if over { Capsule().fill(MiraTheme.accent).frame(height: 2.5).offset(y: -2).allowsHitTesting(false) }
            }
            .modifier(Drags(on: drags, payload: prefix + id))
            .dropDestination(for: String.self) { items, _ in
                guard let s = items.first(where: { $0.hasPrefix(prefix) }) else { return false }
                let moved = String(s.dropFirst(prefix.count))
                guard moved != id else { return false }
                dropBefore(moved)
                return true
            } isTargeted: { over = $0 }
            .modifier(MoveMenu(on: menu && !moves.isEmpty, moves: moves))
            .accessibilityActions {
                if let up = moves.up { Button("Move up", action: up) }
                if let down = moves.down { Button("Move down", action: down) }
                ForEach(Array(moves.destinations.enumerated()), id: \.offset) { _, d in Button("Move to \(d.title)", action: d.move) }
            }
        #endif
    }
}

#if !os(watchOS)
private struct Drags: ViewModifier {
    let on: Bool
    let payload: String
    func body(content: Content) -> some View {
        if on { content.draggable(payload) } else { content }
    }
}

private struct MoveMenu: ViewModifier {
    let on: Bool
    let moves: ReorderMoves
    func body(content: Content) -> some View {
        if on { content.contextMenu { ReorderMenuItems(moves) } } else { content }
    }
}
#endif

private struct ReorderEnd: ViewModifier {
    let prefix: String
    let dropLast: (String) -> Void
    @State private var over = false

    func body(content: Content) -> some View {
        #if os(watchOS)
        content
        #else
        content
            .overlay(alignment: .top) {
                if over { Capsule().fill(MiraTheme.accent).frame(height: 2.5).offset(y: -2).allowsHitTesting(false) }
            }
            .dropDestination(for: String.self) { items, _ in
                guard let s = items.first(where: { $0.hasPrefix(prefix) }) else { return false }
                dropLast(String(s.dropFirst(prefix.count)))
                return true
            } isTargeted: { over = $0 }
        #endif
    }
}
