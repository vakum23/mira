#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Build 13: tick-off lists (schema V8). A list keeps a tick for each line; every line command
/// keeps the ticks in step and its Undo puts both back; Mira files carry the ticks.
@MainActor
@Suite(.serialized)
struct TickListTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }

    func list(_ lines: [String], ticks: [Bool] = []) throws -> MasterList {
        let l = MasterList(title: "Safeway run", lines: lines, lineDone: ticks)
        context.insert(l)
        try context.save()
        return l
    }

    // MARK: Schema

    @Test func aVersionSevenStoreKeepsItsListsUnticked() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "mira-v7-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let id = UUID()
        do {
            let schema = Schema(versionedSchema: MiraSchemaV7.self)
            let c = try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self,
                                       configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
            let ctx = ModelContext(c)
            let l = MiraSchemaV7.MasterList()
            l.id = id; l.title = "Packing for LA"; l.lines = ["charger", "passport", "✓ shoes"]; l.sortOrder = 3; l.nebulaID = "N1"
            let gone = MiraSchemaV7.MasterList(); gone.title = "Old"; gone.deletedAt = Date()
            ctx.insert(l); ctx.insert(gone)
            let p = Person(name: "Ines"); ctx.insert(p)
            try ctx.save()
        }
        let schema = Schema(versionedSchema: MiraSchemaCurrent.self)
        let c = try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self,
                                   configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
        let ctx = ModelContext(c)
        let lists = try ctx.fetch(FetchDescriptor<MasterList>())
        #expect(lists.count == 2)
        let l = try #require(lists.first { $0.id == id })
        // Exactly as it was: nothing converted, nothing ticked.
        #expect(l.title == "Packing for LA" && l.lines == ["charger", "passport", "✓ shoes"])
        #expect(l.sortOrder == 3 && l.nebulaID == "N1" && l.deletedAt == nil)
        #expect(l.lineDone.isEmpty && l.ticks == [false, false, false])
        #expect(try ctx.fetch(FetchDescriptor<Person>()).first?.name == "Ines")
        // The new field holds and reads back.
        l.lineDone = [false, true, false]
        try ctx.save()
        #expect(try ctx.fetch(FetchDescriptor<MasterList>()).first { $0.id == id }?.isDone(line: 1) == true)
    }

    @Test func ticksShorterThanTheLinesReadUnticked() throws {
        let l = MasterList(title: "x", lines: ["a", "b", "c"], lineDone: [true])
        #expect(l.isDone(line: 0) && !l.isDone(line: 1) && !l.isDone(line: 2) && !l.isDone(line: 9))
        #expect(l.ticks == [true, false, false])
        // Longer than the lines (never written so, but read safely): the extra is dropped.
        let m = MasterList(title: "y", lines: ["a"], lineDone: [false, true, true])
        #expect(m.ticks == [false])
    }

    // MARK: Line commands keep the ticks in step

    @Test func tickingALineAndUndo() throws {
        let l = try list(["eggs", "milk"])
        let undo = try commands.toggleLine(at: 1, of: l)
        #expect(l.ticks == [false, true] && undo.message == "milk · done")
        let again = try commands.toggleLine(at: 1, of: l)
        #expect(l.ticks == [false, false] && again.message == "milk · not done")
        try again.revert()
        #expect(l.ticks == [false, true])
        try undo.revert()
        #expect(l.lineDone.isEmpty && l.lines == ["eggs", "milk"])
        #expect(throws: DomainError.self) { try commands.toggleLine(at: 5, of: l) }
    }

    @Test func addingALineAddsItUnticked() throws {
        let l = try list(["eggs", "milk"], ticks: [true])
        let undo = try commands.addLine("bread", to: l)
        #expect(l.lines == ["eggs", "milk", "bread"] && l.lineDone == [true, false, false])
        try undo.revert()
        #expect(l.lines == ["eggs", "milk"] && l.lineDone == [true])
    }

    @Test func editingALineKeepsItsTick() throws {
        let l = try list(["eggs", "milk"], ticks: [false, true])
        let undo = try commands.editLine(at: 1, of: l, to: "oat milk")
        #expect(l.lines == ["eggs", "oat milk"] && l.ticks == [false, true])
        try undo.revert()
        #expect(l.lines == ["eggs", "milk"] && l.lineDone == [false, true])
    }

    @Test func deletingALineTakesItsTickWithIt() throws {
        let l = try list(["eggs", "milk", "bread"], ticks: [true, false, true])
        let undo = try commands.deleteLine(at: 0, of: l)
        #expect(l.lines == ["milk", "bread"] && l.lineDone == [false, true])
        try undo.revert()
        #expect(l.lines == ["eggs", "milk", "bread"] && l.lineDone == [true, false, true])
    }

    @Test func movingALineTakesItsTickWithIt() throws {
        let l = try list(["a", "b", "c", "d"], ticks: [false, false, false, true])
        let undo = commands.moveLine(of: l, from: 3, before: 1)
        #expect(l.lines == ["a", "d", "b", "c"] && l.ticks == [false, true, false, false])
        _ = commands.moveLine(of: l, from: 1, before: nil)
        #expect(l.lines == ["a", "b", "c", "d"] && l.ticks == [false, false, false, true])
        _ = commands.moveLine(of: l, from: 0, before: 2)
        #expect(l.lines == ["b", "a", "c", "d"])
        try undo.revert()
        #expect(l.lines == ["a", "b", "c", "d"] && l.lineDone == [false, false, false, true])
    }

    @Test func makingALineATaskKeepsItAndItsTick() throws {
        let l = try list(["call the vet", "milk"], ticks: [true])
        let (task, undo) = try commands.makeTask(fromLineAt: 0, of: l)
        #expect(task.title == "call the vet" && undo.message == "Task made, in Anytime")
        #expect(l.lines == ["call the vet", "milk"] && l.ticks == [true, false])
        #expect(queries.anytime().contains { $0.title == "call the vet" })
        try undo.revert()
        #expect(!queries.anytime().contains { $0.title == "call the vet" })
        #expect(l.ticks == [true, false])
    }

    @Test func clearTickedRemovesTheTickedLines() throws {
        let l = try list(["eggs", "milk", "bread", "salmon"], ticks: [true, false, true])
        let undo = commands.clearTicked(of: l)
        #expect(l.lines == ["milk", "salmon"] && l.ticks == [false, false])
        #expect(undo.message == "2 ticked lines cleared")
        try undo.revert()
        #expect(l.lines == ["eggs", "milk", "bread", "salmon"] && l.lineDone == [true, false, true])
        let nothing = try list(["a"])
        #expect(commands.clearTicked(of: nothing).message == "Nothing ticked" && nothing.lines == ["a"])
    }

    @Test func untickAllKeepsEveryLine() throws {
        let l = try list(["charger", "passport", "shoes"], ticks: [true, true])
        let undo = commands.untickAll(of: l)
        #expect(l.lines == ["charger", "passport", "shoes"] && l.ticks == [false, false, false])
        try undo.revert()
        #expect(l.lineDone == [true, true])
    }

    @Test func howManyAreLeft() throws {
        #expect(queries.linesLeft(in: try list([])) == ListLeft(left: 0, total: 0))
        let some = try list(["a", "b", "c"], ticks: [true])
        #expect(queries.linesLeft(in: some) == ListLeft(left: 2, total: 3))
        // Build 14, 5.31: what's done is counted, as projects do.
        #expect(ListLeft(left: 2, total: 3).words == "1 of 3 done")
        #expect(ListLeft(left: 7, total: 7).words == "7 lines")
        #expect(ListLeft(left: 0, total: 4).words == "All done")
        #expect(ListLeft(left: 0, total: 0).words == "")
    }

    // MARK: Mira files carry the ticks

    @Test func aBackupComesBackWithItsTicks() throws {
        let l = try list(["eggs", "milk", "bread"], ticks: [false, true])
        let file = try MiraFile(everythingIn: context)
        let written = try #require(file.lists.first { $0.id == l.id.uuidString })
        #expect(written.items.count == 3)
        if case .words("eggs") = written.items[0] {} else { Issue.record("an unticked line is just its words") }
        if case .full(let f) = written.items[1] { #expect(f.title == "milk" && f.done == true) } else { Issue.record("a ticked line is written in full") }

        let fresh = try MiraStoreFactory.makeContainer(.preview)
        let importer = MiraFileImporter(try MiraFile.read(try file.data()), commands: PreviewWorld.commands(fresh.mainContext), today: PreviewWorld.today)
        _ = try importer.run()
        let back = try #require(try fresh.mainContext.fetch(FetchDescriptor<MasterList>()).first { $0.id == l.id })
        #expect(back.lines == ["eggs", "milk", "bread"] && back.ticks == [false, true, false])
    }

    @Test func anOlderFileComesInUnticked() throws {
        let json = #"{"mira": 1, "lists": [{"title": "Packing", "items": ["Charger", "✓ Passport"]}]}"#
        let fresh = try MiraStoreFactory.makeContainer(.preview)
        let importer = MiraFileImporter(try MiraFile.read(Data(json.utf8)), commands: PreviewWorld.commands(fresh.mainContext), today: PreviewWorld.today)
        let undo = try importer.run()
        let l = try #require(try fresh.mainContext.fetch(FetchDescriptor<MasterList>()).first)
        #expect(l.lines == ["Charger", "✓ Passport"] && l.lineDone.isEmpty && l.ticks == [false, false])
        try undo.revert()
    }

    @Test func linesAddedToAListSheHasKeepTheirTicks() throws {
        let l = try list(["eggs"], ticks: [true])
        let json = #"{"mira": 1, "lists": [{"title": "Safeway run", "items": ["eggs", {"title": "lemons", "done": true}, "salt"]}]}"#
        let importer = MiraFileImporter(try MiraFile.read(Data(json.utf8)), commands: commands, today: PreviewWorld.today)
        let undo = try importer.run()
        #expect(l.lines == ["eggs", "lemons", "salt"] && l.ticks == [true, true, false])
        try undo.revert()
        #expect(l.lines == ["eggs"] && l.lineDone == [true])
    }
}
#endif
