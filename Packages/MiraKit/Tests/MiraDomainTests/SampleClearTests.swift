#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraParse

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

    /// UX review W21, W22: the card, the toast and the welcome count the same things: not the
    /// page they were written on.
    @Test func theCardAndTheToastCountTheSameThings() throws {
        let (_container, c, q) = try setUp(); _ = _container
        let (_, ids, _) = try seed(c)
        #expect(q.sampleThingsLeft(ids) == 3)
        let (_, undo) = c.clearSample(ids)
        #expect(undo.message == "Cleared 3 sample things")
        #expect(q.sampleThingsLeft(ids) == 0)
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

    /// Architect 2: the sample is exactly what its own read made. A task that syncs in from another
    /// device (another context) while it reads, and today's page she already had, are never sample.
    @Test func onlyWhatTheSampleReadMadeIsTagged() throws {
        let (container, c, q) = try setUp()
        let today = c.page(for: Self.today)
        _ = c.appendLine("her own line", to: today)
        // The welcome starts a fresh page when today's already has writing.
        let (fresh, _) = c.newPage(on: Self.today)
        let pctx = ParseContext(pageDay: Self.today, people: [], projects: [], habits: [])
        let lines = ["water the plants today", "book a dentist visit this week"].map {
            LineToFile(parsed: RuleParser.parse($0, context: pctx))
        }
        // Meanwhile, iCloud brings a task from her phone.
        let other = ModelContext(container)
        let synced = Entry(kind: .task, title: "from her phone", state: .filed)
        other.insert(synced)
        try other.save()
        let (summary, _) = c.file(lines, on: fresh)
        let ids = Commands.sampleMade(by: summary, freshPage: fresh)
        #expect(summary.made.count == 2)
        #expect(ids.contains(fresh.id) && !ids.contains(today.id) && !ids.contains(synced.id))
        _ = c.clearSample(Commands.addingSample(ids, to: nil))
        #expect(q.sampleLeft(ids) == 0)
        let phone = try container.mainContext.fetch(FetchDescriptor<Entry>()).first { $0.title == "from her phone" }
        #expect(phone?.deletedAt == nil && today.deletedAt == nil)
    }

    /// UI expert 3: a second sample adds to what's kept; nothing of the first is lost.
    @Test func aSecondSampleAddsToTheFirst() {
        let a = UUID(), b = UUID(), c = UUID()
        #expect(Commands.addingSample([b, c], to: [a, b]) == [a, b, c])
        #expect(Commands.addingSample([a], to: nil) == [a])
    }
}
#endif
