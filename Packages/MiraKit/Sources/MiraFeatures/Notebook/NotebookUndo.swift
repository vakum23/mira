import SwiftUI
import MiraCore
import MiraDesign
#if canImport(PencilKit) && os(iOS)
import PencilKit
#endif

// MARK: - One undo stack per page

/// Each page keeps its own Undo and Redo (prototype `V.strokes[V.page]`, `V.redo[V.page]`): ink,
/// typed and spoken lines, zoom-box writing and lasso deletes. Turning to another page never
/// undoes something on this one.
@MainActor
final class PageUndoStacks {
    private var stacks: [UUID: UndoManager] = [:]
    /// The ink each page had when it was last on the canvas, so a page whose ink changed while
    /// it was away (another device, Undo from a toast) starts again with an empty stack.
    private var lastInk: [UUID: Data] = [:]
    /// Today's page before it exists: the first stroke makes it.
    let unsaved = UUID()

    func key(_ pageID: UUID?) -> UUID { pageID ?? unsaved }

    func manager(_ pageID: UUID?) -> UndoManager {
        let k = key(pageID)
        if let m = stacks[k] { return m }
        let m = UndoManager()
        m.levelsOfUndo = 200
        stacks[k] = m
        return m
    }

    /// The page that didn't exist yet was made: its stack is that page's now.
    func adopt(_ pageID: UUID) {
        guard stacks[pageID] == nil else { return }
        if let m = stacks.removeValue(forKey: unsaved) { stacks[pageID] = m }
        if let d = lastInk.removeValue(forKey: unsaved) { lastInk[pageID] = d }
    }

    func remember(_ pageID: UUID?, ink: Data) { lastInk[key(pageID)] = ink }

    /// The page is back on the canvas with `ink`: keeps its stack only if its ink is as it was left.
    func check(_ pageID: UUID?, ink: Data) {
        let k = key(pageID)
        if lastInk[k] != ink { stacks[k]?.removeAllActions() }
    }

    /// Clears a page's stack: its ink was changed from outside the canvas.
    func clear(_ pageID: UUID?) { stacks[key(pageID)]?.removeAllActions() }
}

/// A step on a page's undo stack, so the toast offering the same Undo can take it off the stack
/// (and do nothing once the bar has undone it).
final class UndoStep: NSObject {
    var live = true
}

@MainActor
enum PageHistory {
    /// Puts a change on the page's own stack (the bar's Undo and Redo) and, with `toast`, offers
    /// the same Undo on the toast. `again` does the change again for Redo, and returns its Undo.
    static func record(_ undo: Undo, again: @escaping @MainActor () -> Undo?, on stack: UndoManager,
                       session: MiraSession, toast: Bool = true) {
        let step = UndoStep()
        register(undo, again: again, step: step, on: stack, session: session)
        guard toast else { session.changed(); return }
        session.show(Undo(undo.message) { [weak stack] in
            guard step.live else { return }
            step.live = false
            stack?.removeAllActions(withTarget: step)
            try undo.revert()
        })
    }

    private static func register(_ undo: Undo, again: @escaping @MainActor () -> Undo?, step: UndoStep,
                                 on stack: UndoManager, session: MiraSession) {
        stack.registerUndo(withTarget: step) { step in
            MainActor.assumeIsolated {
                guard step.live else { return }
                step.live = false
                try? undo.revert()
                session.changed()
                stack.registerUndo(withTarget: step) { _ in
                    MainActor.assumeIsolated {
                        guard let redone = again() else { return }
                        session.changed()
                        register(redone, again: again, step: UndoStep(), on: stack, session: session)
                    }
                }
                stack.setActionName(undo.message)
            }
        }
        stack.setActionName(undo.message)
    }

    /// An Undo that runs once, however many places offer it (the parse chip and the toast).
    static func once(_ undo: Undo) -> Undo {
        let step = UndoStep()
        return Undo(undo.message) {
            guard step.live else { return }
            step.live = false
            try undo.revert()
        }
    }
}

#if canImport(PencilKit) && os(iOS)
/// The page's canvas. PencilKit registers each stroke with the canvas's undo manager; this one
/// hands it the page's own stack instead of the window's shared one.
final class PageCanvasView: PKCanvasView {
    var pageUndo: UndoManager?
    override var undoManager: UndoManager? { pageUndo ?? super.undoManager }
    /// Saves ink still waiting for its pause right away (set by the canvas's coordinator).
    var flushPending: () -> Void = {}
}

/// The zoom box's canvas keeps its own throwaway undo, so the bar's Undo only ever acts on the page.
final class BoxCanvasView: PKCanvasView {
    private let ownUndo = UndoManager()
    override var undoManager: UndoManager? { ownUndo }
}

@MainActor
enum InkHistory {
    /// Puts `drawing` on the canvas with an Undo and Redo on the page's stack, for ink set from
    /// code (zoom-box writing, a lasso delete), which PencilKit keeps no undo step for.
    static func set(_ drawing: PKDrawing, on canvas: PageCanvasView, name: String) {
        let before = canvas.drawing
        canvas.drawing = drawing
        guard let stack = canvas.undoManager else { return }
        register(before: before, after: drawing, on: canvas, stack: stack, name: name)
    }

    private static func register(before: PKDrawing, after: PKDrawing, on canvas: PageCanvasView, stack: UndoManager, name: String) {
        stack.registerUndo(withTarget: canvas) { c in
            MainActor.assumeIsolated {
                c.drawing = before
                register(before: after, after: before, on: c, stack: stack, name: name)
            }
        }
        stack.setActionName(name)
    }
}
#endif
