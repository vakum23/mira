import SwiftUI
import MiraCore
import MiraDesign

/// One long-press menu for a task row, everywhere (build 13, 2.13): Edit, Move to…, Tomorrow,
/// Move up, Move down, Delete, in that order. A row leaves out what it can't do (a done task has
/// no Tomorrow, a row with no order has no Move up). Anytime puts "Today" first (2.8).
struct TaskRowMenuItems: View {
    var today: (() -> Void)? = nil
    let edit: () -> Void
    var moveTo: (() -> Void)? = nil
    var tomorrow: (() -> Void)? = nil
    /// What `tomorrow` is called: "Tomorrow", or "Today" for a task already on tomorrow
    /// (`QuickMove.choice`, review R). The caller's action moves it to `quick.target(today:)`.
    var quick: QuickMove = .tomorrow
    var moves = ReorderMoves()
    /// "Delete", or "Skip this time" on one day of a repeating task (1.5).
    var deleteWord = "Delete"
    let delete: () -> Void

    /// The order, for the guard test.
    static let order = ["Edit", "Move to…", "Tomorrow", "Move up", "Move down", "Delete"]

    var body: some View {
        if let today { Button("Today", action: today) }
        Button("Edit", action: edit)
        if let moveTo { Button("Move to…", action: moveTo) }
        // Never "Today" twice: an Anytime row's own "Today" comes first.
        if let tomorrow, !(today != nil && quick == .today) { Button(quick.label, action: tomorrow) }
        ReorderMenuItems(moves)
        Button(deleteWord, role: .destructive, action: delete)
    }
}

/// An Anytime row's one button (build 14, 2.8): "Pick a day", opening Move to, the same words
/// on every device and in Today's fold. "Today" stays first in the row's menu and its swipe.
struct PickADayButton: View {
    let title: String
    let action: () -> Void
    static let words = "Pick a day"

    var body: some View {
        Button(Self.words, action: action)
            .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            .fixedSize()
            .accessibilityLabel("Pick a day for \(title)")
    }
}

/// A task row's swipe-left actions (2.12): "Today" first on an Anytime row, then Move, then Delete.
/// An Anytime row has its own "Pick a day" beside it, so its swipe is Today and Delete only (review W).
enum TaskSwipe {
    static func anytime(today: @escaping () -> Void, delete: @escaping () -> Void) -> [SwipeAction] {
        [SwipeAction("Today", perform: today), SwipeAction("Delete", destructive: true, perform: delete)]
    }

    static func actions(today: (() -> Void)? = nil, move: @escaping () -> Void, deleteWord: String = "Delete",
                        delete: @escaping () -> Void) -> [SwipeAction] {
        (today.map { [SwipeAction("Today", perform: $0)] } ?? [])
            + [SwipeAction("Move", perform: move), SwipeAction(deleteWord, destructive: true, perform: delete)]
    }
}
