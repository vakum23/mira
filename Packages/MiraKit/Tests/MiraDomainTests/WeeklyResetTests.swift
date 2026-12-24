#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

@MainActor
@Suite("Weekly reset")
struct WeeklyResetTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today   // Thu Dec 17

    @Test func openThisWeekIsUndoneTasksFromMondayToToday() throws {
        var mon = EntryDraft(day: today.adding(days: -3)); mon.title = "file taxes"; mon.kind = .task
        var next = EntryDraft(day: today.adding(days: 2)); next.title = "later thing"; next.kind = .task
        var last = EntryDraft(day: today.adding(days: -5)); last.title = "last week thing"; last.kind = .task
        let (taxes, _) = try commands.add(mon)
        _ = try commands.add(next)
        _ = try commands.add(last)
        let open = queries.openThisWeek(today: today)
        #expect(open.contains { $0 === taxes })
        #expect(!open.contains { $0.title == "later thing" || $0.title == "last week thing" })
        #expect(open.allSatisfy { !$0.isDone && !$0.isRepeating && $0.kind == .task })
        // Moving it to next week takes it off the list; Undo brings it back.
        let undo = commands.move(taxes, to: .day(today.startOfWeek().adding(days: 7)))
        #expect(!queries.openThisWeek(today: today).contains { $0 === taxes })
        try undo.revert()
        #expect(queries.openThisWeek(today: today).contains { $0 === taxes })
        _ = commands.letGo(taxes)
        #expect(!queries.openThisWeek(today: today).contains { $0 === taxes })
    }

    @Test func lookBackCountsTheWeekSoFar() throws {
        let before = queries.lookBack(today: today)
        var d = EntryDraft(day: today); d.title = "quick win"; d.kind = .task
        let (e, _) = try commands.add(d)
        _ = commands.toggleDone(e, on: today)
        let after = queries.lookBack(today: today)
        #expect(after.done == before.done + 1)
        #expect(after.moods.contains { $0.day == today && $0.label == "calm" })
        #expect(after.moods.allSatisfy { $0.day >= today.startOfWeek() && $0.day <= today })
    }

    @Test func focusAndTheLookBackNoteHaveUndo() throws {
        let p = try #require(queries.projects(status: .active).first { !$0.isFocus })
        let u = commands.setFocus(p, true)
        #expect(p.isFocus)
        #expect(u.message == "\(p.title) · in focus")
        try u.revert()
        #expect(!p.isFocus)

        let week = today.startOfWeek()
        let kept = try commands.keepLookBack("mornings worked, evenings didn't", week: week)
        #expect(kept.message == "Kept in Notes · Week of Dec 14")
        #expect(queries.notes().contains { $0.topic == "Weekly reset" && $0.body == "mornings worked, evenings didn't" })
        try kept.revert()
        #expect(!queries.notes().contains { $0.topic == "Weekly reset" })
    }
}
#endif

#if canImport(SwiftData)
@MainActor
@Suite("Ahead from the sample world")
struct AheadQueryTests {
    let container = PreviewWorld.makeContainer()

    @Test func birthdaysAndDeadlinesAreOnTheTimeline() {
        let q = Queries(container.mainContext)
        let items = q.ahead(today: PreviewWorld.today)
        let mom = items.first { $0.title == "Mom’s birthday" }
        #expect(mom?.day.iso == "2027-01-09")
        #expect(mom?.kind == .birthday)
        // Each birthday once in the window, not twice.
        #expect(items.filter { $0.title == "Mom’s birthday" }.count == 1)
        #expect(items.contains { $0.kind == .hard || $0.kind == .soft })
        #expect(items.allSatisfy { $0.day >= PreviewWorld.today })
    }

    /// UI review 16: a soft deadline's kind isn't printed under every row; "must be done by then"
    /// is (build 13, 3.7: was "hard deadline").
    @Test func onlyHardDeadlinesSaySo() {
        let items = Queries(container.mainContext).ahead(today: PreviewWorld.today)
        #expect(items.filter { $0.kind == .soft }.allSatisfy { !$0.detail.contains("aim for") && !$0.detail.contains("soft") })
        #expect(items.filter { $0.kind == .hard }.allSatisfy { $0.detail.hasPrefix("must be done by then") })
    }
}
#endif
