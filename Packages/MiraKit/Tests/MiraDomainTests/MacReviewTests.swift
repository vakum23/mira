#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Mac review (12), Dec 19: the commands behind drag and drop, each with its Undo.
@MainActor
@Suite("Mac review")
struct MacReviewTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }

    /// UI 15: a project dropped on an area is filed there, and Undo puts it back.
    @Test func dropAProjectOnAnArea() throws {
        let c = commands
        guard let (home, _) = c.addArea("Home"), let (work, _) = c.addArea("Work") else {
            Issue.record("no areas"); return
        }
        let (p, _) = try c.addProject(title: "paint the hall", area: home)
        #expect(queries.area(id: work.id.uuidString) === work)
        let undo = c.setArea(p, to: work)
        #expect(p.area === work)
        #expect(undo.message == "paint the hall · moved to Work")
        try undo.revert()
        #expect(p.area === home)
        let none = c.setArea(p, to: nil)
        #expect(p.area == nil)
        #expect(none.message.hasSuffix(AreaGroup.noAreaName))
    }

    /// UI 15: an area dragged before another takes its place, and Undo restores the order.
    @Test func moveAnAreaBeforeAnother() throws {
        let c = commands
        let names = ["Alpha", "Beta", "Gamma"]
        let made = names.compactMap { c.addArea($0)?.0 }
        let start = made.map(\.sortOrder)
        let gamma = made[2], alpha = made[0]
        let undo = c.moveArea(gamma, before: alpha)
        let moved = queries.areas().map(\.name)
        #expect(moved.firstIndex(of: "Gamma")! < moved.firstIndex(of: "Alpha")!)
        try undo.revert()
        #expect(made.map(\.sortOrder) == start)
        _ = c.moveArea(alpha, before: nil)
        #expect(queries.areas().last?.name == "Alpha")
    }
}
#endif
