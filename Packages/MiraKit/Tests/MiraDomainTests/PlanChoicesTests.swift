#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
@testable import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// UX review W4: Plan my day moves only what she chose, with one Undo.
@MainActor
struct PlanChoicesTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today

    @Test func eachRowKeepsMovesOrDeletes() throws {
        let commands = Commands(context: context)
        let es = (0..<4).map { Entry(kind: .task, title: "t\($0)", day: today) }
        es.forEach(context.insert)
        try context.save()
        let fri = today.adding(days: 1), sat = today.adding(days: 2)
        let moves = es.map { DayPlanner.Move(id: $0.id, title: $0.title, to: fri) }
        let choices: [UUID: PlanChoice] = [es[1].id: .keep, es[2].id: .move(sat), es[3].id: .delete]
        #expect(PlanChoices.changes(moves, choices) == 3)
        let undo = commands.apply(moves, choices: choices)
        #expect(undo.message == "Moved 2 things to later this week · deleted 1")
        #expect(es[0].day == fri, "untouched rows go where Mira planned")
        #expect(es[1].day == today, "kept today")
        #expect(es[2].day == sat, "the day she picked")
        #expect(es[3].deletedAt != nil, "deleted goes to Trash (build 13, 1.5)")
        #expect(es[3].status == .open, "not the old let-go state")
        try undo.revert()
        #expect(es.allSatisfy { $0.day == today } && es[3].deletedAt == nil, "one Undo puts all back")
    }

    @Test func messages() {
        #expect(PlanChoices.message(moved: 1, deleted: 0) == "Moved 1 thing to later this week")
        #expect(PlanChoices.message(moved: 0, deleted: 2) == "Deleted 2")
        #expect(PlanChoices.message(moved: 0, deleted: 0) == "Nothing moved")
    }
}
#endif

#if canImport(SwiftData)
/// UX recheck W4: the button says what a tap does.
struct PlanButtonWordsTests {
    @Test func saysWhatHappens() {
        let d = LocalDay(iso: "2026-12-22")!
        let moves = (0..<32).map { DayPlanner.Move(id: UUID(), title: "t\($0)", to: d) }
        #expect(PlanChoices.button(moves, [:]) == "Move all 32")
        var c: [UUID: PlanChoice] = [moves[0].id: .keep, moves[1].id: .delete]
        #expect(PlanChoices.button(moves, c) == "Move 30 · delete 1")
        #expect(PlanChoices.done(moves, c) == "Moved 30 things to later this week · deleted 1")
        c = Dictionary(uniqueKeysWithValues: moves.map { ($0.id, PlanChoice.keep) })
        #expect(PlanChoices.button(moves, c) == "Nothing to move")
        #expect(PlanChoices.button([moves[0]], [:]) == "Move it")
    }
}
#endif
