#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// "I should be able to reorder anything": one reorder, three kinds of order field.
@MainActor
@Suite("Reorder anything")
struct ReorderAnythingTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }

    func habits(_ names: [String]) throws -> [Habit] {
        let hs = names.map { Habit(title: $0, rhythm: .daily) }
        for h in hs { context.insert(h) }
        try context.save()
        return hs
    }

    @Test func aDoubleOrderTakesTheMidpointAndUndoes() throws {
        let hs = try habits(["a", "b", "c"])
        for (i, h) in hs.enumerated() { h.sortOrder = Double(i + 1) }
        let undo = commands.reorder(hs, moving: hs[2], before: hs[0], order: \.sortOrder, message: "c · moved")
        #expect(undo.message == "c · moved")
        #expect(hs.sorted { $0.sortOrder < $1.sortOrder }.map(\.title) == ["c", "a", "b"])
        #expect(hs[0].sortOrder == 1 && hs[1].sortOrder == 2)  // only the moved one changed
        _ = commands.reorder(hs, moving: hs[2], before: hs[1], order: \.sortOrder, message: "")
        #expect(hs.sorted { $0.sortOrder < $1.sortOrder }.map(\.title) == ["a", "c", "b"])
        try undo.revert()
        #expect(hs.map(\.sortOrder) == [1, 2, 3])
    }

    @Test func neverOrderedListsAreNumberedOnTheFirstMove() throws {
        let hs = try habits(["a", "b", "c"])  // all sortOrder 0
        _ = commands.reorder(hs, moving: hs[2], before: hs[1], order: \.sortOrder, message: "")
        #expect(hs.sorted { $0.sortOrder < $1.sortOrder }.map(\.title) == ["a", "c", "b"])
        // Persists: read back through the store's own order.
        #expect(queries.habits().filter { ["a", "b", "c"].contains($0.title) }.map(\.title) == ["a", "c", "b"])
    }

    @Test func anIntOrderIsRenumbered() throws {
        let p = Project(title: "shed")
        context.insert(p)
        try context.save()
        let (a, _) = try commands.addMilestone("a", to: p)
        _ = try commands.addMilestone("b", to: p)
        let undo = commands.reorder(p.orderedMilestones, moving: a, before: nil, order: \.order, message: "")
        #expect(p.orderedMilestones.map(\.title) == ["b", "a"])
        #expect(p.orderedMilestones.map(\.order) == [0, 1])
        try undo.revert()
        #expect(p.orderedMilestones.map(\.title) == ["a", "b"])
    }

    @Test func anArrayMovesWithinItsOwner() throws {
        let list = MasterList(title: "packing", lines: ["a", "b", "c", "d"])
        context.insert(list)
        try context.save()
        let undo = commands.reorder(list, \.lines, from: 3, before: 1, message: "")
        #expect(list.lines == ["a", "d", "b", "c"])
        _ = commands.reorder(list, \.lines, from: 0, before: nil, message: "")
        #expect(list.lines == ["d", "b", "c", "a"])
        _ = commands.reorder(list, \.lines, from: 0, before: 2, message: "")
        #expect(list.lines == ["b", "d", "c", "a"])
        try undo.revert()
        #expect(list.lines == ["a", "b", "c", "d"])
    }

    @Test func aRoutinesStepsMove() throws {
        let (r, _) = try commands.addRoutine(title: "morning", timeMinute: nil, steps: ["tea", "stretch", "read"])
        _ = commands.moveStep(of: r, from: 2, before: 0)
        #expect(r.steps.map(\.title) == ["read", "tea", "stretch"])
    }

    @Test func moveUpAndDownFindTheirNeighbour() throws {
        let hs = try habits(["a", "b", "c"])
        #expect(Commands.neighbour(hs, of: hs[1], by: -1).before === hs[0])
        #expect(Commands.neighbour(hs, of: hs[1], by: 1).ok && Commands.neighbour(hs, of: hs[1], by: 1).before == nil)
        #expect(Commands.neighbour(hs, of: hs[0], by: 1).before === hs[2])
        #expect(!Commands.neighbour(hs, of: hs[0], by: -1).ok)
        #expect(!Commands.neighbour(hs, of: hs[2], by: 1).ok)
    }
}
#endif
