#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraPreviewData

@MainActor
struct ProjectFinishedTests {
    /// Dec 19: a version 4 store opens as version 5. Done projects keep the day they showed as
    /// finished (their last edit); the rest have none, and every other record comes through.
    @Test func versionFourDoneProjectsKeepTheirDay() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "mira-v4-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let edited = Date(timeIntervalSince1970: 1_790_000_000)
        do {
            let schema = Schema(versionedSchema: MiraSchemaV4.self)
            let c = try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self,
                                       configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
            let ctx = ModelContext(c)
            let done = MiraSchemaV4.Project(); done.title = "Wedding site"; done.statusRaw = "done"; done.updatedAt = edited
            let open = MiraSchemaV4.Project(); open.title = "Pottery"
            let task = MiraSchemaV4.Entry(); task.title = "glaze test"; task.project = open
            ctx.insert(done); ctx.insert(open); ctx.insert(task)
            try ctx.save()
        }
        let schema = Schema(versionedSchema: MiraSchemaCurrent.self)
        let c = try ModelContainer(for: schema, migrationPlan: MiraMigrationPlan.self,
                                   configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
        let ctx = ModelContext(c)
        let projects = try ctx.fetch(FetchDescriptor<Project>())
        #expect(projects.first { $0.title == "Wedding site" }?.finishedAt == edited)
        #expect(projects.first { $0.title == "Pottery" }?.finishedAt == nil)
        let entries = try ctx.fetch(FetchDescriptor<Entry>())
        #expect(entries.first?.project?.title == "Pottery")
    }

    /// Marking done keeps today; editing later doesn't move it; picking it back up clears it,
    /// and Undo puts it back.
    @Test func finishingKeepsItsDay() throws {
        let container = PreviewWorld.makeContainer()
        let context = container.mainContext
        let c = PreviewWorld.commands(context)
        let (p, _) = try c.addProject(title: "Quilt")
        #expect(p.finishedAt == nil)
        _ = c.update(p) { $0.status = .done }
        let day = try #require(p.finishedAt)
        _ = c.update(p) { $0.why = "for gran" }
        #expect(p.finishedAt == day)
        let undo = c.update(p) { $0.status = .active }
        #expect(p.finishedAt == nil)
        try undo.revert()
        #expect(p.finishedAt == day && p.status == .done)
    }
}
#endif
