#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain

/// Build 12: People and a collection's things in her order, and Library › Notebook by date.
@MainActor
@Suite("Build 12 order")
struct Build12OrderTests {
    let container = try! MiraStoreFactory.makeContainer(.preview)
    var context: ModelContext { container.mainContext }
    var commands: Commands { Commands(context: context, today: { LocalDay(iso: "2026-12-17")! }) }
    var queries: Queries { Queries(context) }

    // MARK: People

    func people(_ names: [String]) throws -> [Person] {
        let ps = names.map { Person(name: $0) }
        for p in ps { context.insert(p) }
        try context.save()
        return ps
    }

    @Test func neverOrderedPeopleReadAToZAsBefore() throws {
        _ = try people(["Zoya", "maria", "Kemi", "🎂 Abe"])
        #expect(queries.everyone().map(\.name) == ["🎂 Abe", "Kemi", "maria", "Zoya"])
    }

    @Test func movingSomeoneKeepsTheRestAndUndoes() throws {
        _ = try people(["Ana", "Ben", "Cy", "Di"])
        let all = queries.everyone()
        let undo = commands.movePerson(all[3], in: all, before: all[1])
        #expect(undo.message == "Di · moved")
        #expect(queries.everyone().map(\.name) == ["Ana", "Di", "Ben", "Cy"])
        // Move up / Move down find their neighbours the same way.
        let now = queries.everyone()
        let down = Commands.neighbour(now, of: now[0], by: 1)
        _ = commands.movePerson(now[0], in: now, before: down.before)
        #expect(queries.everyone().map(\.name) == ["Di", "Ana", "Ben", "Cy"])
        try undo.revert()  // the first move's Undo puts back what it changed
        #expect(queries.everyone().map(\.name) == ["Ana", "Ben", "Cy", "Di"])
        #expect(queries.everyone().allSatisfy { $0.sortOrder == 0 })
    }

    @Test func peopleWithTheSameOrderFallBackOnTheirNames() throws {
        let ps = try people(["Cy", "Ana", "Ben"])
        ps[0].sortOrder = 1; ps[1].sortOrder = 2; ps[2].sortOrder = 2
        #expect(queries.everyone().map(\.name) == ["Cy", "Ana", "Ben"])
    }

    @Test func someoneAddedGoesLastAndUndoTakesThemAway() throws {
        _ = try people(["Zoya", "Ana"])
        let (p, undo) = try commands.addPerson(name: "Bea")
        #expect(queries.everyone().map(\.name) == ["Ana", "Zoya", "Bea"])
        let all = queries.everyone()
        _ = commands.movePerson(p, in: all, before: all[0])
        let (_, _) = try commands.addPerson(name: "Al")
        #expect(queries.everyone().map(\.name) == ["Bea", "Ana", "Zoya", "Al"])
        try undo.revert()
        #expect(!queries.everyone().map(\.name).contains("Bea"))
    }

    @Test func aMovesUndoHoldsItsCommands() throws {
        _ = try people(["Ana", "Ben"])
        let all = queries.everyone()
        // The Commands value made for the move is gone by the time Undo runs.
        let undo = Commands(context: context, today: { .today() }).movePerson(all[1], in: all, before: all[0])
        #expect(queries.everyone().map(\.name) == ["Ben", "Ana"])
        try undo.revert()
        #expect(queries.everyone().map(\.name) == ["Ana", "Ben"])
    }

    // MARK: A collection's things

    func shelf(_ titles: [String]) throws -> (LibraryCollection, [CollectionItem]) {
        let (c, _) = try commands.addCollection(title: "Books", style: .shelf)
        var items: [CollectionItem] = []
        // Made a minute apart, oldest first, as imported things are (order 0).
        for (i, t) in titles.enumerated() {
            let item = CollectionItem(title: t, status: "", collection: c)
            item.createdAt = Date(timeIntervalSince1970: 1_000_000 + Double(i) * 60)
            context.insert(item)
            items.append(item)
        }
        try context.save()
        return (c, items)
    }

    @Test func neverOrderedThingsReadNewestFirstAsBefore() throws {
        let (c, _) = try shelf(["a", "b", "c"])
        #expect(queries.shelf(in: c).map(\.title) == ["c", "b", "a"])
        // What the shelf showed before build 12.
        #expect(queries.shelf(in: c).map(\.title) == CollectionItem.shelfOrder(queries.items(in: c)).map(\.title))
    }

    @Test func movingAThingKeepsTheRestAndUndoes() throws {
        let (c, _) = try shelf(["a", "b", "c", "d"])  // shows d c b a
        let s = queries.shelf(in: c)
        let undo = commands.moveItem(s[3], in: s, before: s[1])
        #expect(undo.message == "a · moved")
        #expect(queries.shelf(in: c).map(\.title) == ["d", "a", "c", "b"])
        try undo.revert()
        #expect(queries.shelf(in: c).map(\.title) == ["d", "c", "b", "a"])
    }

    @Test func thingsWithTheSameOrderStayNewestFirst() throws {
        let (c, items) = try shelf(["a", "b", "c"])
        items[0].sortOrder = 1; items[1].sortOrder = 2; items[2].sortOrder = 2
        #expect(queries.shelf(in: c).map(\.title) == ["a", "c", "b"])
    }

    @Test func aThingAddedGoesLast() throws {
        let (c, _) = try shelf(["a", "b"])  // shows b a
        let (_, undo) = try commands.addItem("new", to: c)
        #expect(queries.shelf(in: c).map(\.title) == ["b", "a", "new"])
        _ = try commands.addItem(from: ThingPick(title: "newer", type: .book), to: c)
        #expect(queries.shelf(in: c).map(\.title) == ["b", "a", "new", "newer"])
        try undo.revert()
        #expect(queries.shelf(in: c).map(\.title) == ["b", "a", "newer"])
    }

    @Test func herOrderHoldsInsideEachPartOfTheShelf() throws {
        let (c, items) = try shelf(["a", "b", "c", "d"])
        c.startTag = "reading"
        items[0].tags = ["reading"]  // a is under way: first, whatever its order
        try context.save()
        #expect(queries.shelf(in: c).map(\.title) == ["a", "d", "c", "b"])
        let s = queries.shelf(in: c)
        _ = commands.moveItem(s[3], in: s, before: s[1])  // b before d, among the waiting
        #expect(queries.shelf(in: c).map(\.title) == ["a", "b", "d", "c"])
        #expect(s[0].shelfPart == 0 && s[1].shelfPart == 2)
    }

    @Test func aTagsViewMovesAmongItsOwnAndTheRestKeepTheirPlaces() throws {
        let (c, items) = try shelf(["a", "b", "c", "d"])  // d c b a
        items[0].tags = ["gift"]; items[2].tags = ["gift"]
        try context.save()
        let whole = queries.shelf(in: c)
        let tagged = queries.shelf(in: c, tag: "gift")
        #expect(tagged.map(\.title) == ["c", "a"])
        _ = commands.moveItem(tagged[1], in: whole, before: tagged[0])
        #expect(queries.shelf(in: c, tag: "gift").map(\.title) == ["a", "c"])
        #expect(queries.shelf(in: c).map(\.title) == ["d", "a", "c", "b"])
    }

    // MARK: Notebook pages by date

    @discardableResult
    func page(_ iso: String, madeAt minutes: Double) -> Page {
        let p = Page(day: LocalDay(iso: iso)!)
        p.createdAt = Date(timeIntervalSince1970: 2_000_000 + minutes * 60)
        p.updatedAt = p.createdAt
        context.insert(p)
        return p
    }

    @Test func pagesListByTheirDateWhateverWasEditedLast() throws {
        // Made out of order: a page for an earlier day written later, two pages on one day.
        let dec3 = page("2026-12-03", madeAt: 50)
        page("2026-12-17", madeAt: 10)
        page("2026-11-28", madeAt: 20)
        let dec17b = page("2026-12-17", madeAt: 30)
        page("2025-12-31", madeAt: 40)
        try context.save()
        let want = ["2026-12-17", "2026-12-17", "2026-12-03", "2026-11-28", "2025-12-31"]
        #expect(queries.pages().map(\.dayISO) == want)
        #expect(queries.pages().first === dec17b)  // the newer of the day's two first
        // Editing an older page doesn't bring it up.
        _ = commands.typeLine("call mom", on: dec3)
        dec3.updatedAt = Date(timeIntervalSince1970: 9_000_000)
        try context.save()
        #expect(queries.pages().map(\.dayISO) == want)
        #expect(queries.pages().first === dec17b)
    }

    @Test func pagesGroupByMonthNewestFirst() throws {
        page("2026-11-02", madeAt: 1)
        page("2026-12-17", madeAt: 2)
        page("2026-11-30", madeAt: 3)
        page("2025-12-01", madeAt: 4)
        page("2026-12-01", madeAt: 5)
        try context.save()
        let months = queries.pagesByMonth()
        #expect(months.map { $0.month?.iso } == ["2026-12-01", "2026-11-01", "2025-12-01"])
        #expect(months.map { $0.pages.map(\.dayISO) } == [["2026-12-17", "2026-12-01"], ["2026-11-30", "2026-11-02"], ["2025-12-01"]])
    }

    @Test func aPageWithNoReadableDateGoesLast() throws {
        let odd = page("2026-12-03", madeAt: 1)
        odd.dayISO = "someday"
        page("2026-01-05", madeAt: 2)
        try context.save()
        #expect(queries.pages().last === odd)
        #expect(queries.pagesByMonth().last?.month == nil)
    }
}
#endif
