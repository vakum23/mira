#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// The Library, Notebook, Inbox and Ask sweep (Design/audit/sweep-2026-12-19.md).
@MainActor
struct LibrarySweepTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    let today = PreviewWorld.today

    /// Sweep 3: a page whose only change was erasing counts as read once Parse finds nothing,
    /// so "not parsed" doesn't wait forever; Undo brings the mark back.
    @Test func parsingNothingNewMarksThePageRead() throws {
        let c = PreviewWorld.commands(context)
        let page = Page(day: today)
        page.typedText = "call the vet"
        context.insert(page)
        page.parsedAt = Date(timeIntervalSinceNow: -60)
        page.updatedAt = Date()
        #expect(page.hasUnparsedChanges)
        let undo = c.markRead(page)
        #expect(!page.hasUnparsedChanges)
        try undo.revert()
        #expect(page.hasUnparsedChanges)
    }

    /// Sweep 9: "Pick a day…" keeps the As and Project chosen in the drawer.
    @Test func pickingADayKeepsKindAndProject() throws {
        let c = PreviewWorld.commands(context)
        let (entry, _) = try c.add(EntryDraft(kind: .task, title: "plan the party", state: .inbox))
        let (project, _) = try c.addProject(title: "social club")
        let target = today.adding(days: 3)
        let moved = c.move(entry, to: .day(target))
        let filed = try c.fileAs(entry, kind: .event, when: nil, project: project, weekStart: .monday)
        #expect(entry.kind == .event)
        #expect(entry.project?.id == project.id)
        #expect(entry.day == target)
        #expect(entry.state == .filed)
        try Undo.combined("Moved", [moved, filed]).revert()
        #expect(entry.kind == .task)
        #expect(entry.state == .inbox)
    }
}
#endif
