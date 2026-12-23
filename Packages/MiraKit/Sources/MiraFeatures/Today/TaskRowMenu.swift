import SwiftUI
import MiraDesign

/// One long-press menu for a task row, everywhere (build 13, 2.13): Edit, Move to…, Tomorrow,
/// Move up, Move down, Delete, in that order. A row leaves out what it can't do (a done task has
/// no Tomorrow, a row with no order has no Move up). Anytime puts "Today" first (2.8).
struct TaskRowMenuItems: View {
    var today: (() -> Void)? = nil
    let edit: () -> Void
    var moveTo: (() -> Void)? = nil
    var tomorrow: (() -> Void)? = nil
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
        if let tomorrow { Button("Tomorrow", action: tomorrow) }
        ReorderMenuItems(moves)
        Button(deleteWord, role: .destructive, action: delete)
    }
}
