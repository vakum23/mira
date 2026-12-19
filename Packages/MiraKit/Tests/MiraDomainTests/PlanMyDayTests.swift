#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

@MainActor
struct PlanMyDayTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today

    /// A crowded day offers a plan; moving goes through Commands, and one Undo brings every
    /// task back to today.
    @Test func aFullDayOffersAPlanAndOneUndoTakesItBack() throws {
        let c = PreviewWorld.commands(context)
        let q = Queries(context)
        for i in 0..<10 { _ = try c.add(EntryDraft(kind: .task, title: "chore \(i)", day: today)) }
        // Late in the day with little time left.
        let plan = try #require(q.planMyDay(on: today, now: 21 * 60, awake: .standard, weekStart: .monday))
        #expect(plan.keep.count == 3)
        #expect(!plan.moves.isEmpty)
        #expect(plan.moves.allSatisfy { $0.to > today })
        let before = q.items(on: today).filter { $0.kind == .task && !$0.isDone }.count
        let undo = c.apply(plan.moves)
        let after = q.items(on: today).filter { $0.kind == .task && !$0.isDone }.count
        #expect(after == before - plan.moves.count)
        try undo.revert()
        #expect(q.items(on: today).filter { $0.kind == .task && !$0.isDone }.count == before)
    }

    @Test func aDayWithRoomHasNoPlan() throws {
        let c = PreviewWorld.commands(context)
        let q = Queries(context)
        let empty = today.adding(days: 40)
        _ = try c.add(EntryDraft(kind: .task, title: "one", day: empty))
        _ = try c.add(EntryDraft(kind: .task, title: "two", day: empty))
        #expect(q.planMyDay(on: empty, now: 8 * 60, awake: .standard, weekStart: .monday) == nil)
    }
}
#endif
