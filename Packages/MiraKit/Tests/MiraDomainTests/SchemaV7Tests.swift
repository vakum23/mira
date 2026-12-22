#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain

/// Version 7 (build 10): a version 6 store, as build 9 left it, opens with everything kept;
/// routines are for every day until told otherwise, and people and items keep their order.
@MainActor
struct SchemaV7Tests {
    @Test func aVersionSixStoreOpensWithEverythingKept() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "mira-v6-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let steps = [RoutineStep(title: "rinse"), RoutineStep(title: "glow drops")]
        do {
            let schema = Schema(versionedSchema: MiraSchemaV6.self)
            let c = try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self,
                                       configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
            let ctx = ModelContext(c)
            let r = MiraSchemaV6.Routine(); r.title = "Morning skin"; r.stepsData = try JSONEncoder().encode(steps); r.nebulaID = "R1"
            let p = MiraSchemaV6.Person(); p.name = "Ines"
            let shelf = MiraSchemaV6.LibraryCollection(); shelf.title = "Books"
            let item = MiraSchemaV6.CollectionItem(); item.title = "The Waves"; item.collection = shelf
            ctx.insert(r); ctx.insert(p); ctx.insert(shelf); ctx.insert(item)
            try ctx.save()
        }
        let schema = Schema(versionedSchema: MiraSchemaCurrent.self)
        let c = try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self,
                                   configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
        let ctx = ModelContext(c)
        let routine = try #require(try ctx.fetch(FetchDescriptor<Routine>()).first)
        #expect(routine.title == "Morning skin" && routine.steps == steps && routine.nebulaID == "R1")
        #expect(routine.days == nil && routine.isDue(on: LocalDay(iso: "2026-12-17")!))
        #expect(try ctx.fetch(FetchDescriptor<Person>()).first?.sortOrder == 0)
        #expect(try ctx.fetch(FetchDescriptor<CollectionItem>()).first?.collection?.title == "Books")
        // The new field holds and reads back.
        routine.days = RoutineDays(weekdays: [.monday], since: LocalDay(iso: "2026-12-14")!)
        try ctx.save()
        #expect(try ctx.fetch(FetchDescriptor<Routine>()).first?.days?.weekdays == [.monday])
    }
}
#endif
