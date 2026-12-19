#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain

/// "Clear sample" (astrid, Dec 19): only what the welcome's sample made goes, and Undo brings it back.
@MainActor
struct SampleClearTests {
    static let today = LocalDay(iso: "2026-12-17")!

    private func setUp() throws -> (ModelContainer, Commands, Queries) {
        let container = try MiraStoreFactory.makeContainer(.preview)
        let c = Commands(context: container.mainContext, today: { Self.today })
        return (container, c, Queries(container.mainContext))
    }

    /// Her own things, then the sample's (a page, two tasks, a project), the way the welcome
    /// records them: what's new between before and after.
    private func seed(_ c: Commands) throws -> (hers: [Entry], sampleIDs: [UUID], sampleTask: Entry) {
        let (mine, _) = try c.add(EntryDraft(kind: .task, title: "my own errand", day: Self.today))
        let (older, _) = try c.add(EntryDraft(kind: .task, title: "an older sample line, never tagged", day: Self.today))
        let before = c.liveIDs()
        let (page, _) = c.newPage(on: Self.today)
        _ = c.appendLine("water the plants today", to: page)
        let (t1, _) = try c.add(EntryDraft(kind: .task, title: "water the plants", day: Self.today))
        _ = try c.add(EntryDraft(kind: .task, title: "book a dentist visit", day: Self.today.adding(days: 2)))
        _ = try c.addProject(title: "plan a weekend trip")
        let ids = Array(c.liveIDs().subtracting(before))
        return ([mine, older], ids, t1)
    }

    @Test func clearTakesOnlyTheSample() throws {
        let (_container, c, q) = try setUp(); _ = _container
        let (hers, ids, _) = try seed(c)
        #expect(ids.count == 4)
        #expect(q.sampleLeft(ids) == 4)
        let (n, _) = c.clearSample(ids)
        #expect(n == 4)
        #expect(q.sampleLeft(ids) == 0)
        // Hers, and anything made before ids were kept, are untouched.
        #expect(hers.allSatisfy { $0.deletedAt == nil })
    }

    @Test func undoBringsTheSampleBack() throws {
        let (_container, c, q) = try setUp(); _ = _container
        let (_, ids, _) = try seed(c)
        let (_, undo) = c.clearSample(ids)
        try undo.revert()
        #expect(q.sampleLeft(ids) == 4)
    }

    /// A sample thing she edited still came from the sample, so it's cleared too; Undo is there
    /// if she wanted to keep it.
    @Test func anEditedSampleThingIsStillSample() throws {
        let (_container, c, q) = try setUp(); _ = _container
        let (_, ids, task) = try seed(c)
        task.title = "water the plants and the herbs"
        _ = c.clearSample(ids)
        #expect(task.deletedAt != nil)
        #expect(q.sampleLeft(ids) == 0)
    }

    @Test func noSampleMeansNothingToClear() throws {
        let (_container, c, q) = try setUp(); _ = _container
        _ = try seed(c)
        #expect(q.sampleLeft(nil) == 0)
        #expect(c.clearSample([]).count == 0)
    }
}
#endif
