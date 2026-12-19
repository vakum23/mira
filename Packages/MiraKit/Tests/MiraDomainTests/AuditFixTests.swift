#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData
import MiraParse

/// Fixes from the soundness audit (Design/audit/soundness-audit-2026-12-18.md).
@MainActor
struct AuditFixTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }

    func count<T: PersistentModel>(_ t: T.Type) -> Int { (try? context.fetchCount(FetchDescriptor<T>())) ?? -1 }

    /// Delete everything kept what Mira learned and "Mira did".
    @Test func deleteEverythingLeavesNothingOfAnyKind() throws {
        context.insert(FilingRule(words: "vet", example: "call the vet"))
        context.insert(MiraAction(.filed, what: "call the vet", why: "a task", targetID: nil))
        try context.save()
        #expect(count(FilingRule.self) > 0)
        PreviewWorld.commands(context).deleteEverything()
        for model in MiraSchemaCurrent.models {
            #expect(count(model) == 0, "\(model) left behind")
        }
    }

    /// Audit, Dec 18: "finished writing" marked a book called "It" finished.
    @Test func finishedMatchesWholeTitlesAndTheLongest() throws {
        let c = PreviewWorld.commands(context)
        let (shelf, _) = try c.addCollection(title: "Shelf", style: .shelf)
        context.insert(CollectionItem(title: "It", status: "want to", collection: shelf))
        context.insert(CollectionItem(title: "The IT Crowd", status: "want to", collection: shelf))
        try context.save()
        #expect(c.finishedItem("finished writing the speech") == nil)
        #expect(c.finishedItem("finished it")?.title == "It")
        #expect(c.finishedItem("finished the it crowd!!")?.title == "The IT Crowd")
    }

    /// Audit, Dec 18: Undo after Edit collection left the new catalogue in place.
    @Test func undoingAnEditTakesBackTheCatalogue() throws {
        let c = PreviewWorld.commands(context)
        let (col, _) = try c.addCollection(title: "Reading", source: .openLibrary, type: .book)
        let undo = try c.update(col, title: "Watching", style: col.style, tags: col.tags, startTag: col.startTag,
                                finishTag: col.finishTag, lookup: (.tmdb, .film))
        #expect(col.source == .tmdb)
        #expect(col.itemType == .film)
        try undo.revert()
        #expect(col.title == "Reading")
        #expect(col.source == .openLibrary)
        #expect(col.itemType == .book)
    }

    /// Deleted pages, projects, collections, people and lists had only the toast's Undo: now
    /// they wait in Trash with Restore, and Empty Trash deletes them for good.
    @Test func everyKindOfDeleteWaitsInTrash() throws {
        let c = PreviewWorld.commands(context)
        let q = Queries(context)
        let page = Page(day: PreviewWorld.today)
        context.insert(page)
        let (project, _) = try c.addProject(title: "Wedding")
        let (shelf, _) = try c.addCollection(title: "Shelf", style: .shelf)
        let (person, _) = try c.addPerson(name: "Zoya")
        let list = MasterList(title: "Packing")
        context.insert(list)
        try context.save()
        let before = q.trashAll().count

        _ = c.delete(page, deleteItems: true)
        _ = c.delete(project, tasks: .keep)
        _ = c.delete(shelf)
        _ = c.delete(person)
        _ = c.delete(list)
        let trash = q.trashAll()
        #expect(trash.count == before + 5)
        #expect(Set(trash.compactMap(\.what)).isSuperset(of: ["project", "collection", "person", "list"]))

        let restoring = try #require(trash.first { if case .project = $0 { true } else { false } })
        let undo = c.restore(restoring)
        #expect(project.deletedAt == nil)
        try undo.revert()
        #expect(project.deletedAt != nil)

        let empty = c.emptyAllTrash()
        #expect(q.trashAll().isEmpty)
        try empty.revert()
        #expect(q.trashAll().count == before + 5, "Undo after Empty Trash lost something")
        _ = c.emptyAllTrash()
        c.commitPendingPurge()
        #expect(q.trashAll().isEmpty)
        #expect((try context.fetch(FetchDescriptor<Project>())).allSatisfy { $0.title != "Wedding" })
        #expect((try context.fetch(FetchDescriptor<MasterList>())).allSatisfy { $0.title != "Packing" })
    }

    /// A page deleted with its items comes back with them.
    @Test func restoringAPageBringsBackItsItems() throws {
        let c = PreviewWorld.commands(context)
        let page = Page(day: PreviewWorld.today)
        context.insert(page)
        let ctx = ParseContext(pageDay: PreviewWorld.today)
        _ = c.file([LineToFile(parsed: RuleParser.parse("call the vet tomorrow", context: ctx))], on: page)
        let entry = try #require((page.lines ?? []).compactMap(\.entry).first)
        _ = c.delete(page, deleteItems: true)
        #expect(entry.deletedAt != nil)
        let thing = try #require(Queries(context).trashAll().first { if case .page = $0 { true } else { false } })
        _ = c.restore(thing)
        #expect(page.deletedAt == nil)
        #expect(entry.deletedAt == nil, "The page came back without its task")
    }
}
#endif
