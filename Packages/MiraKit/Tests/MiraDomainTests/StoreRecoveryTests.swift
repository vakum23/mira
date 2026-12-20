#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
@testable import MiraModel

/// Audit item 2 (Dec 18): Mira crashed on every launch when its store couldn't open.
@MainActor
@Suite("Opening the store")
struct StoreRecoveryTests {
    func folder() throws -> URL {
        let f = FileManager.default.temporaryDirectory.appending(path: "mira-store-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: f, withIntermediateDirectories: true)
        return f
    }

    @Test func aGoodStoreOpensWithNoProblem() throws {
        let opening = MiraStoreFactory.openOrRecover(StoreOptions(folder: try folder()))
        #expect(opening.problem == nil)
    }

    @Test func anUnreadableStoreIsKeptAsACopyAndAFreshOneOpens() throws {
        let f = try folder()
        let bad = Data("this is not a database, but it is hers".utf8)
        try bad.write(to: f.appending(path: "Mira.store"))
        let opening = MiraStoreFactory.openOrRecover(StoreOptions(folder: f))
        guard case .keptAside(let kept) = opening.problem else {
            Issue.record("expected the store kept aside, got \(String(describing: opening.problem))"); return
        }
        // Nothing deleted: her bytes are in the copy.
        #expect(try Data(contentsOf: kept) == bad)
        #expect(kept.lastPathComponent.hasPrefix("Mira-kept-"))
        // And the fresh store works.
        let ctx = opening.container.mainContext
        ctx.insert(Area(name: "Writing", sortOrder: 0))
        try ctx.save()
        #expect(try ctx.fetch(FetchDescriptor<Area>()).count == 1)
    }

    func keptCopies(_ f: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: f.path).filter { $0.hasPrefix("Mira-kept-") }
    }

    /// Widgets review (architect 1): a widget, intent or complication never makes the store.
    @Test func anExtensionNeverMakesAStore() throws {
        let f = try folder()
        guard case .notMigrated = MiraStoreFactory.openWithoutMigrating(StoreOptions(folder: f)) else {
            Issue.record("expected not ready"); return
        }
        #expect(!FileManager.default.fileExists(atPath: f.appending(path: "Mira.store").path))
        // A build with no App Group has no shared store at all, and never one of its own.
        guard case .noAppGroup = MiraStoreFactory.openWithoutMigrating(StoreOptions()) else {
            Issue.record("expected no App Group"); return
        }
    }

    /// An extension opens the app's current store without iCloud, reads it and can write to it.
    @Test func anExtensionOpensTheCurrentStore() throws {
        let f = try folder()
        do {
            let app = MiraStoreFactory.openOrRecover(StoreOptions(folder: f))
            app.container.mainContext.insert(Area(name: "Writing", sortOrder: 0))
            try app.container.mainContext.save()
        }
        #expect(MiraStoreFactory.isCurrent(f.appending(path: "Mira.store")))
        guard let c = MiraStoreFactory.openWithoutMigrating(StoreOptions(folder: f)).container else {
            Issue.record("expected the store to open"); return
        }
        #expect(try c.mainContext.fetch(FetchDescriptor<Area>()).map(\.name) == ["Writing"])
        c.mainContext.insert(Area(name: "Home", sortOrder: 1))
        try c.mainContext.save()
    }

    /// An extension that finds a store from before the app's update leaves it alone: it shows
    /// its placeholder, and the app migrates it on its next launch.
    @Test func anExtensionNeverMigrates() throws {
        let f = try folder()
        let url = f.appending(path: "Mira.store")
        do {
            let schema = Schema(versionedSchema: MiraSchemaV5.self)
            let c = try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self,
                                       configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
            let ctx = ModelContext(c)
            let p = MiraSchemaV5.Project(); p.title = "Pottery"
            ctx.insert(p)
            try ctx.save()
        }
        #expect(!MiraStoreFactory.isCurrent(url))
        guard case .notMigrated = MiraStoreFactory.openWithoutMigrating(StoreOptions(folder: f)) else {
            Issue.record("expected the extension to leave an old store alone"); return
        }
        // Still the old version: nothing was migrated by the extension.
        #expect(!MiraStoreFactory.isCurrent(url))
        // The app migrates it, and keeps her project.
        let app = MiraStoreFactory.openOrRecover(StoreOptions(folder: f))
        #expect(app.problem == nil)
        #expect(MiraStoreFactory.isCurrent(url))
        #expect(try app.container.mainContext.fetch(FetchDescriptor<Project>()).map(\.title) == ["Pottery"])
    }

    /// The app's launch never moves a healthy store aside because another process has it open.
    @Test func aStoreAnotherProcessHoldsIsNeverMovedAside() throws {
        let f = try folder()
        let widget: ModelContainer
        do {
            let app = MiraStoreFactory.openOrRecover(StoreOptions(folder: f))
            app.container.mainContext.insert(Area(name: "Writing", sortOrder: 0))
            try app.container.mainContext.save()
        }
        guard let opened = MiraStoreFactory.openWithoutMigrating(StoreOptions(folder: f)).container else {
            Issue.record("expected the store to open"); return
        }
        widget = opened
        _ = try widget.mainContext.fetch(FetchDescriptor<Area>())
        let again = MiraStoreFactory.openOrRecover(StoreOptions(folder: f), retryPause: 0)
        #expect(again.problem == nil)
        #expect(try again.container.mainContext.fetch(FetchDescriptor<Area>()).count == 1)
        #expect(try keptCopies(f).isEmpty)
    }

    /// A healthy store the app can't open (here, one from another model) is a store, not a
    /// corrupt file: it is left where it is and this session runs in memory.
    @Test func aHealthyStoreThatWontOpenIsLeftWhereItIs() throws {
        let f = try folder()
        let url = f.appending(path: "Mira.store")
        do {
            let schema = Schema([Stranger.self])
            let c = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
            c.mainContext.insert(Stranger())
            try c.mainContext.save()
        }
        #expect(MiraStoreFactory.isStore(url))
        let opening = MiraStoreFactory.openOrRecover(StoreOptions(folder: f), retryPause: 0)
        #expect(opening.problem == .memoryOnly)
        #expect(FileManager.default.fileExists(atPath: url.path))
        #expect(try keptCopies(f).isEmpty)
    }

    /// Audit, Dec 18: the account card said "Syncs with iCloud" whatever happened.
    @Test func theAccountCardSaysWhetherItSyncs() {
        #expect(SyncState.now(nil, iCloud: true) == .on)
        #expect(SyncState.now(nil, iCloud: false) == .noICloud)
        #expect(SyncState.now(.syncOff, iCloud: true) == .thisDeviceOnly)
        #expect(SyncState.now(.memoryOnly, iCloud: true) == .thisDeviceOnly)
        #expect(!SyncState.now(.syncOff, iCloud: true).isOn)
    }
}
/// A store from some other model, for the test above.
@Model final class Stranger {
    var name: String = "someone else's"
    init() {}
}
#endif
