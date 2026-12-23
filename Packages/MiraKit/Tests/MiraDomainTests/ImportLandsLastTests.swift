#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Build 13 (from build 12's list): once People or a collection is in her own order, something
/// imported lands at the end, not the top. Never reordered, everything still reads A to Z.
@MainActor
struct ImportLandsLastTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }

    @Test func anImportedPersonGoesLastAfterAReorder() throws {
        let everyone = queries.everyone()
        try #require(everyone.count >= 2)
        _ = commands.movePerson(everyone[0], in: everyone, before: nil)
        // The import path makes people with `makePerson` and no order of its own.
        let imported = try commands.makePerson(name: "Aaron Aardvark")
        try context.save()
        #expect(queries.everyone().last === imported)
    }

    @Test func neverReorderedPeopleStillReadAToZ() throws {
        for p in queries.everyone() { p.sortOrder = 0 }
        let imported = try commands.makePerson(name: "Aaron Aardvark")
        try context.save()
        #expect(imported.sortOrder == 0)
        #expect(queries.everyone().first === imported)
    }

    @Test func anImportedThingGoesLastAfterAReorder() throws {
        let shelf = LibraryCollection(title: "Board games", style: .shelf)
        context.insert(shelf)
        let a = try commands.makeItem("Azul", to: shelf)
        let b = try commands.makeItem("Brass", to: shelf)
        try context.save()
        _ = commands.moveItem(a, in: [a, b], before: nil)
        let imported = try commands.makeItem("Agricola", to: shelf)
        try context.save()
        #expect(imported.sortOrder > max(a.sortOrder, b.sortOrder))
        #expect(queries.shelf(in: shelf).last === imported)
    }
}
#endif
