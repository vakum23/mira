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

    /// Audit, Dec 18: the account card said "Syncs with iCloud" whatever happened.
    @Test func theAccountCardSaysWhetherItSyncs() {
        #expect(SyncState.now(nil, iCloud: true) == .on)
        #expect(SyncState.now(nil, iCloud: false) == .noICloud)
        #expect(SyncState.now(.syncOff, iCloud: true) == .thisDeviceOnly)
        #expect(SyncState.now(.memoryOnly, iCloud: true) == .thisDeviceOnly)
        #expect(!SyncState.now(.syncOff, iCloud: true).isOn)
    }
}
#endif
