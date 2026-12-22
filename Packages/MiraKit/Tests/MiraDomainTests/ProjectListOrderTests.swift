import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain

/// Build 10 (astrid, Dec 21: "pull them out of the area headings"): Projects is one list across
/// areas, so projects have one order. Numbered per area until now; set once from the Areas order.
@MainActor
struct ProjectListOrderTests {
    func store() throws -> (ModelContainer, ModelContext) {
        let c = try MiraStoreFactory.makeContainer(.preview)
        return (c, c.mainContext)
    }

    func project(_ ctx: ModelContext, _ title: String, _ area: Area?, _ order: Double) -> Project {
        let p = Project(title: title, why: ""); p.area = area; p.sortOrder = order; ctx.insert(p); return p
    }

    @Test func perAreaOrdersBecomeOneOrderAreaByAreaWithNoAreaLast() throws {
        let (container, ctx) = try store(); defer { _ = container }
        for p in Queries(ctx).projects() { ctx.delete(p) }
        let home = Area(name: "Home", sortOrder: 1), work = Area(name: "Work", sortOrder: 2)
        ctx.insert(home); ctx.insert(work)
        let w2 = project(ctx, "w2", work, 2), h1 = project(ctx, "h1", home, 1), loose = project(ctx, "loose", nil, 1)
        let w1 = project(ctx, "w1", work, 1), h2 = project(ctx, "h2", home, 2)
        try ctx.save()
        let commands = Commands(context: ctx)
        let undo = try #require(commands.flattenProjectOrder())
        let order = Queries(ctx).projects().map(\.title)
        #expect(order == ["h1", "h2", "w1", "w2", "loose"])
        #expect(Set([h1, h2, w1, w2, loose].map(\.sortOrder)).count == 5)
        // Once is enough: a second run changes nothing.
        #expect(commands.flattenProjectOrder() == nil)
        try undo.revert()
        #expect(h1.sortOrder == 1 && w2.sortOrder == 2 && loose.sortOrder == 1)
    }

    @Test func movingInTheOneListCrossesAreasAndUndoes() throws {
        let (container, ctx) = try store(); defer { _ = container }
        for p in Queries(ctx).projects() { ctx.delete(p) }
        let home = Area(name: "Home", sortOrder: 1), work = Area(name: "Work", sortOrder: 2)
        ctx.insert(home); ctx.insert(work)
        _ = project(ctx, "h1", home, 1); _ = project(ctx, "w1", work, 1); _ = project(ctx, "loose", nil, 1)
        try ctx.save()
        let commands = Commands(context: ctx)
        _ = commands.flattenProjectOrder()
        let list = Queries(ctx).projects()
        let loose = try #require(list.first { $0.title == "loose" })
        let undo = commands.moveProject(loose, in: list, before: list.first)
        #expect(Queries(ctx).projects().map(\.title) == ["loose", "h1", "w1"])
        try undo.revert()
        #expect(Queries(ctx).projects().map(\.title) == ["h1", "w1", "loose"])
    }

    @Test func aNewProjectGoesAtTheEnd() throws {
        let (container, ctx) = try store(); defer { _ = container }
        let commands = Commands(context: ctx)
        _ = commands.flattenProjectOrder()
        let (p, _) = try commands.addProject(title: "brand new")
        #expect(Queries(ctx).projects().filter { !$0.isFocus }.last?.id == p.id)
    }
}
