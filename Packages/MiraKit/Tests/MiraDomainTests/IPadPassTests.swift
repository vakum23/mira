#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// QA iPad pass, Dec 21: Q2 (an area's colour is its own), Q10 (one way a delete toast reads),
/// Q13 (an empty project shows no progress), Q14 (a reached milestone can be reopened), Q16.
@MainActor
@Suite("iPad pass: colours, delete toasts, milestones")
struct IPadPassTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    @Test func deletingAnAreaRecoloursNoOther() throws {
        for n in ["one", "two", "three"] { context.insert(Area(name: n)) }
        try context.save()
        let before = queries.areaTones()
        let gone = try #require(queries.areas().first)
        _ = commands.delete([gone])
        let after = queries.areaTones()
        for a in queries.areas() { #expect(after[a.id] == before[a.id]) }
        _ = commands.archive([try #require(queries.areas().first)])
        for a in queries.areas() { #expect(queries.areaTones()[a.id] == before[a.id]) }
    }

    @Test func tonesAreTheirOwnAndSpreadOut() {
        let ids = (0..<8).map { _ in UUID() }
        let all = StableTones.assign(ids, count: 8)
        #expect(Set(all.values).count == 8)
        // Leaving one out moves no one whose slot was free to begin with.
        let fewer = StableTones.assign(Array(ids.dropFirst()), count: 8)
        for id in ids.dropFirst() where StableTones.slot(id, count: 8) == all[id] { #expect(fewer[id] == all[id]) }
        #expect(StableTones.slot(ids[0], count: 8) == StableTones.slot(ids[0], count: 8))
    }

    @Test func deleteToastsReadOneWay() throws {
        #expect(DeletedToast.words("Writing") == "Deleted Writing · in Trash")
        #expect(DeletedToast.words("mira app", with: DeletedToast.count(3, "task", "tasks")) == "Deleted mira app and 3 tasks · in Trash")
        #expect(DeletedToast.words("scraps", inTrash: false) == "Deleted scraps")
        let area = Area(name: "Writing")
        context.insert(area)
        try context.save()
        #expect(commands.delete([area]).message == "Deleted Writing · in Trash")
        let ama = Person(name: "🌿 ama")
        context.insert(ama)
        try context.save()
        #expect(commands.delete(ama).message == "Deleted ama · in Trash")
        let p = Project(title: "garden")
        context.insert(p)
        try context.save()
        #expect(commands.delete(p, tasks: .keep).message == "Deleted garden · in Trash")
    }

    @Test func anEmptyProjectHasNoProgressToShow() throws {
        let p = Project(title: "learn to sail", status: .someday)
        context.insert(p)
        try context.save()
        #expect(queries.progress(of: p).isEmpty)
        _ = try commands.addMilestone("first lesson", to: p)
        #expect(!queries.progress(of: p).isEmpty)
    }

    @Test func aMilestoneReachedByItsTasksCanBeReopened() throws {
        let p = Project(title: "shed")
        context.insert(p)
        try context.save()
        let (m, _) = try commands.addMilestone("walls", to: p)
        _ = try commands.addTask("frame", to: p, milestone: m)
        let task = try #require(queries.tasks(of: p).first)
        _ = commands.toggleDone(task)
        #expect(queries.isReached(m))
        let undo = commands.toggleReached(m)
        #expect(undo.message == "walls not reached")
        #expect(!queries.isReached(m))
        try undo.revert()
        #expect(queries.isReached(m))
    }

    @Test func aMarkedMilestoneCanBeReopenedToo() throws {
        let p = Project(title: "shed")
        context.insert(p)
        try context.save()
        let (m, _) = try commands.addMilestone("roof", to: p)
        #expect(commands.toggleReached(m).message == "roof reached")
        #expect(queries.isReached(m))
        let undo = commands.toggleReached(m)
        #expect(!queries.isReached(m))
        try undo.revert()
        #expect(queries.isReached(m))
    }

    @Test func aTitlesEmojiStaysWithItsFirstWord() {
        #expect("🏡 garden shed".emojiHeld == "🏡\u{00A0}garden shed")
        #expect("garden shed".emojiHeld == "garden shed")
    }

    /// Build 13, 3.7: "Must be done by" / "Aim for", not hard and soft.
    @Test func deadlinesReadOneWay() {
        let due = today.adding(days: 9)
        let date = "\(Labels.shortMonthName(due.month)) \(due.day)"
        #expect(DeadlineWords.line(due: due, hard: true, today: today) == "Must be done by \(date) · 9 days")
        // A soft one shows no words, only its date and dashed mark; VoiceOver still names it.
        #expect(DeadlineWords.line(due: due, hard: false, today: today) == date)
        #expect(DeadlineWords.kind(hard: true) == "must be done by then")
        #expect(DeadlineWords.kind(hard: false) == nil)
        #expect(DeadlineWords.spokenKind(hard: false) == "aim for then")
        #expect(DeadlineWords.spoken(due: due, hard: false, today: today) == "Aim for \(date)")
        #expect(DeadlineWords.spoken(due: due, hard: true, today: today) == "Must be done by \(date), 9 days")
        #expect(DeadlineWords.hardWords == "Must be done by" && DeadlineWords.softWords == "Aim for")
    }

    @Test func linesAreReadOneAtATime() {
        #expect(SpokenLines.read("supper clubs before\nask her about thursdays") == "supper clubs before. ask her about thursdays.")
        #expect(SpokenLines.read("one?\n\n two") == "one? two.")
        #expect(SpokenLines.read("") == "")
    }
}
#endif
