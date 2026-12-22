#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// "I should be able to reorder anything" (Dec 21): Library's collections and lists, a list's
/// lines, trackers, and a day's undated tasks; each a move the list reads back, and its Undo.
@MainActor
struct ReorderMineTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }

    @Test func collectionsMoveAndUndo() throws {
        let before = queries.collections()
        let new = ["r1", "r2", "r3"].map { LibraryCollection(title: $0, style: .shelf) }
        for (i, c) in new.enumerated() { c.sortOrder = 1000 + Double(i); context.insert(c) }
        try context.save()
        let all = queries.collections()
        let undo = commands.moveCollection(new[2], in: all, before: new[0])
        let mine = { queries.collections().map(\.title).filter { $0.hasPrefix("r") && $0.count == 2 } }
        #expect(mine() == ["r3", "r1", "r2"])
        try undo.revert()
        #expect(mine() == ["r1", "r2", "r3"])
        #expect(queries.collections().count == before.count + 3)
    }

    @Test func listsMoveAndUndo() throws {
        let new = ["L1", "L2", "L3"].map { MasterList(title: $0) }
        for (i, l) in new.enumerated() { l.sortOrder = 1000 + Double(i); context.insert(l) }
        try context.save()
        let mine = { queries.masterLists().map(\.title).filter { ["L1", "L2", "L3"].contains($0) } }
        let undo = commands.moveList(new[0], in: queries.masterLists(), before: nil)
        #expect(mine() == ["L2", "L3", "L1"])
        try undo.revert()
        #expect(mine() == ["L1", "L2", "L3"])
    }

    @Test func aListsLinesMoveAndUndo() throws {
        let list = MasterList(title: "Big things", lines: ["a", "b", "c", "d"])
        context.insert(list)
        try context.save()
        let undo = commands.moveLine(of: list, from: 3, before: 1)
        #expect(list.lines == ["a", "d", "b", "c"])
        _ = commands.moveLine(of: list, from: 0, before: nil)
        #expect(list.lines == ["d", "b", "c", "a"])
        try undo.revert()
        #expect(list.lines == ["a", "b", "c", "d"])
    }

    @Test func trackersMoveAndUndo() throws {
        let new = ["t1", "t2", "t3"].map { Tracker(kind: .custom, name: $0, style: .count) }
        for (i, t) in new.enumerated() { t.sortOrder = 1000 + Double(i); context.insert(t) }
        try context.save()
        let mine = { queries.trackers().map(\.name).filter { ["t1", "t2", "t3"].contains($0) } }
        let all = queries.trackers()
        let undo = commands.moveTracker(new[1], in: all, before: new[0])
        #expect(mine() == ["t2", "t1", "t3"])
        #expect(undo.message.contains("moved"))
        try undo.revert()
        #expect(mine() == ["t1", "t2", "t3"])
    }

    @Test func aDaysUndatedTasksMoveAndUndo() throws {
        let day = PreviewWorld.today.adding(days: 40)
        var made: [Entry] = []
        for t in ["first", "second", "third"] {
            let (e, _) = try commands.add(EntryDraft(kind: .task, title: t, day: day))
            made.append(e)
        }
        let order = { queries.items(on: day).filter { $0.startMinute == nil }.map(\.title) }
        #expect(order() == ["first", "second", "third"])
        let undo = commands.moveDayTask(made[2], in: made, before: made[0])
        #expect(order() == ["third", "first", "second"])
        try undo.revert()
        #expect(order() == ["first", "second", "third"])
    }
}
#endif
