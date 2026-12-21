#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
@testable import MiraModel
@testable import MiraDomain
import MiraPreviewData
@testable import MiraFeatures

@MainActor
@Suite(.serialized)
struct SettingsBuild8DomainTests {
    /// A context doesn't keep its container alive, so the suite does.
    private static var containers: [ModelContainer] = []
    func store() -> ModelContext {
        let container = PreviewWorld.makeContainer()
        Self.containers.append(container)
        return container.mainContext
    }

    // MARK: Q18, one time per ritual

    @Test func theCardAndTheNotificationShareOneTime() {
        var p = Preferences()
        p.startAt = 8 * 60
        p.closeAt = 20 * 60
        var s = NudgeSettings.standard
        s.closeOutMinute = 22 * 60   // an older build's own time no longer counts
        let used = NudgePreferences.effective(s, p)
        #expect(used.startDayMinute == p.startAt && used.closeOutMinute == p.closeAt)
        #expect(p.startCardDue(minute: 8 * 60) && !p.startCardDue(minute: 7 * 60 + 59) && !p.startCardDue(minute: 13 * 60))
    }

    @Test func olderTimesCarryOver() {
        var p = Preferences()
        #expect(p.carryingRitualTimes(from: nil).closeAt == 21 * 60)
        var s = NudgeSettings.standard
        s.startDayMinute = 6 * 60
        s.closeOutMinute = 22 * 60
        #expect(p.carryingRitualTimes(from: s).startAt == 6 * 60)
        #expect(p.carryingRitualTimes(from: s).closeAt == 22 * 60)
        p.closeFrom = 19 * 60
        #expect(p.carryingRitualTimes(from: s).closeAt == 19 * 60, "the time she set in Planner wins")
        p.closeAt = 20 * 60
        #expect(p.carryingRitualTimes(from: s).closeAt == 20 * 60, "her new choice is never replaced")
    }

    @Test func carryingOverNeverTurnsNotificationsOn() {
        let d = PreferencesTests.fresh("b8.rituals")
        var s = NudgeSettings.standard
        s.startDayOn = false
        s.closeOutOn = false
        NudgePreferences.save(s, d)
        var p = Preferences()
        p.closeRitual = false
        p.save(d)
        let read = Preferences.load(d)
        #expect(read.startRitual && !read.closeRitual, "switches as she left them")
        #expect(NudgePreferences.load(d).notifiedRituals(read) == (false, false))
        s.setNotifiesRituals(true)
        #expect(s.notifiedRituals(read) == (true, false), "a ritual that's off never notifies")
        #expect(s.ritualNotifyLine(read) == "Start the day at \(Labels.time(minute: read.startAt))")
    }

    // MARK: Q22, remove what came from Nebula

    func imported() throws -> (ModelContext, Commands, NebulaImporter, Area) {
        let ctx = store()
        let c = PreviewWorld.commands(ctx)
        // Hers before the import, and matched by name, so it's given a Nebula id too.
        let (home, _) = try #require(c.addArea("🏡 Home"))
        let importer = NebulaImporter(backup: try NebulaBackup.read(Data(NebulaImportTests.fixture.utf8)), commands: c, today: NebulaImportTests.today)
        _ = try importer.run(Set(NebulaGroup.allCases.filter(\.onByDefault)))
        return (ctx, c, importer, home)
    }

    @Test func removalTakesTheImportAndKeepsHers() throws {
        let (ctx, c, importer, home) = try imported()
        #expect(home.nebulaID != nil)
        let (mine, _) = try c.add(EntryDraft(kind: .task, title: "my own task"))
        let q = Queries(ctx)
        #expect(q.hasNebulaImport())
        let plan = q.nebulaRemoval(made: importer.madeIDs)
        #expect(plan.count > 0 && plan.kept >= 1)
        #expect(plan.words.contains("Things you added yourself stay."))
        #expect(plan.words.contains("You can undo this right after."))

        let undo = c.removeNebulaImport(made: importer.madeIDs)
        #expect(mine.deletedAt == nil)
        #expect(home.deletedAt == nil, "she had it before the import")
        let left = try ctx.fetch(FetchDescriptor<Entry>()).filter { $0.nebulaID != nil && $0.deletedAt == nil }
        #expect(left.isEmpty)
        #expect(q.nebulaRemoval(made: importer.madeIDs).isEmpty)

        try undo.revert()
        #expect(q.nebulaRemoval(made: importer.madeIDs).count == plan.count, "undo brings all of it back")
        #expect(mine.deletedAt == nil)
    }

    @Test func aProjectHoldingHerTaskStays() throws {
        let (ctx, c, importer, _) = try imported()
        let project = try #require(Queries(ctx).nebulaRemoval(made: importer.madeIDs).projects.first)
        let (mine, _) = try c.add(EntryDraft(kind: .task, title: "my step"))
        mine.project = project
        try ctx.save()
        _ = c.removeNebulaImport(made: importer.madeIDs)
        #expect(project.deletedAt == nil && mine.project === project)
        if let area = project.area { #expect(area.deletedAt == nil) }
    }

    @Test func withoutKeptIDsOnlyCertainThingsGo() throws {
        let (ctx, _, importer, home) = try imported()
        let plan = Queries(ctx).nebulaRemoval(made: nil)
        #expect(!plan.entries.isEmpty)
        #expect(plan.areas.isEmpty && plan.people.isEmpty && plan.lists.isEmpty && plan.trackers.isEmpty)
        #expect(!plan.areas.contains { $0 === home })
        #expect(plan.kept > Queries(ctx).nebulaRemoval(made: importer.madeIDs).kept)
    }

    @Test func aPageSheWroteOnStays() throws {
        let (ctx, c, _, _) = try imported()
        let page = Page(day: LocalDay(iso: "2026-12-19")!)
        page.nebulaID = "N-page"
        page.updatedAt = page.createdAt.addingTimeInterval(60)
        ctx.insert(page)
        try ctx.save()
        _ = c.removeNebulaImport(made: nil)
        #expect(page.deletedAt == nil)
    }

    // MARK: Q27, what the Watch heard

    @Test func heardShowsEachThingThenFilesThemInOneUndo() throws {
        let ctx = store()
        let c = PreviewWorld.commands(ctx)
        let before = try ctx.fetch(FetchDescriptor<Entry>()).filter { $0.deletedAt == nil }.count
        let things = Queries(ctx).heard("pick up cat food on the walk, and call mom friday at 6pm", today: c.today())
        #expect(things.count == 2)
        #expect(things.allSatisfy { !$0.title.isEmpty && !$0.guess.isEmpty })
        #expect(try ctx.fetch(FetchDescriptor<Entry>()).filter { $0.deletedAt == nil }.count == before, "nothing filed yet")
        let undo = c.file(heard: things)
        #expect(try ctx.fetch(FetchDescriptor<Entry>()).filter { $0.deletedAt == nil }.count == before + 2)
        try undo.revert()
        #expect(try ctx.fetch(FetchDescriptor<Entry>()).filter { $0.deletedAt == nil }.count == before)
        #expect(Queries(ctx).heard("  ", today: c.today()).isEmpty)
    }

    // MARK: Q31, ⌘1 to ⌘4

    @Test func numbersFollowThePrototype() {
        #expect([Place.today, .calendar, .vision, .library].map(\.shortcut.label) == ["⌘1", "⌘2", "⌘3", "⌘4"])
        #expect(Set(Place.menu.map(\.shortcut.label)).count == Place.menu.count, "no two places share a shortcut")
        #expect(Place.bar.allSatisfy(Place.menu.contains))
    }
}
#endif
