#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Feature review 05 (Vision), Dec 19: one meaning for "in focus", "reached" and "next step",
/// project and milestone deletes that keep their promises, and the habit numbers in MiraCore.
@MainActor
@Suite("Vision review")
struct VisionReviewTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    // MARK: Milestones

    /// Architect 1: every task done but never ticked is reached everywhere, Calendar and Ask too.
    @Test func aMilestoneWithEveryTaskDoneIsReachedEverywhere() throws {
        let c = commands
        let (p, _) = try c.addProject(title: "launch zine")
        let (m, _) = try c.addMilestone("print run", to: p, day: today.adding(days: 3))
        _ = try c.addTask("proof pages", to: p, milestone: m)
        _ = try c.addTask("send files", to: p, milestone: m)
        #expect(!queries.isReached(m))
        #expect(queries.deadlines(in: today...today.adding(days: 7)).contains { $0.milestone === m })
        for t in queries.tasks(of: p) { _ = c.toggleDone(t) }
        #expect(m.isDone == false)
        #expect(queries.isReached(m))
        #expect(queries.milestoneProgress(of: p) == (1, 1))
        #expect(!queries.deadlines(in: today...today.adding(days: 7)).contains { $0.milestone === m })
        // An empty milestone isn't reached until she ticks it.
        let (empty, _) = try c.addMilestone("party", to: p)
        #expect(!queries.isReached(empty))
        _ = c.toggleDone(empty)
        #expect(queries.isReached(empty))
    }

    /// Architect 4: two steps made in the same instant; every "next" names the same one.
    @Test func everyNextStepNamesTheSameTask() throws {
        let c = commands
        let (p, _) = try c.addProject(title: "garden")
        let (a, _) = try c.add(EntryDraft(title: "buy soil", project: p))
        let (b, _) = try c.add(EntryDraft(title: "dig bed", project: p))
        b.sortOrder = a.sortOrder
        b.createdAt = a.createdAt.addingTimeInterval(1)
        #expect(queries.nextTask(of: p)?.title == "buy soil")
        #expect(queries.progress(of: p).nextStep == queries.nextTask(of: p)?.title)
        // A reached milestone's open steps are skipped by both.
        let (m, _) = try c.addMilestone("first", to: p)
        a.milestone = m
        _ = c.toggleDone(m)
        #expect(queries.nextTask(of: p)?.title == "dig bed")
        #expect(queries.progress(of: p).nextStep == "dig bed")
    }

    /// Architect 7: a deleted milestone goes to Trash; restoring it puts its tasks back under it.
    @Test func aDeletedMilestoneIsInTrashAndComesBackWithItsTasks() throws {
        let c = commands
        let (p, _) = try c.addProject(title: "zine")
        let (m, _) = try c.addMilestone("draft", to: p)
        _ = try c.addTask("write intro", to: p, milestone: m)
        let task = try #require(queries.tasks(of: p).first)
        _ = c.delete(m)
        #expect(task.liveMilestone == nil)
        #expect(!p.orderedMilestones.contains { $0 === m })
        let trashed = try #require(queries.trashAll().first { if case .milestone(let x) = $0 { x === m } else { false } })
        #expect(trashed.what == "milestone")
        _ = c.restore(trashed)
        #expect(m.deletedAt == nil)
        #expect(task.liveMilestone === m)
    }

    /// Architect 7: a deleted routine is in Trash and can be restored after the toast.
    @Test func aDeletedRoutineIsInTrash() throws {
        let c = commands
        let (r, _) = try c.addRoutine(title: "wind down", timeMinute: 21 * 60, steps: ["tea", "read"])
        _ = c.delete(r)
        #expect(!queries.routines().contains { $0 === r })
        let trashed = try #require(queries.trashAll().first { if case .routine(let x) = $0 { x === r } else { false } })
        _ = c.restore(trashed)
        #expect(queries.routines().contains { $0 === r })
    }

    /// Architect 12: rewording a step keeps it (and the habit it logs); only new lines are new.
    @Test func rewordingARoutineStepKeepsItsHabit() throws {
        let c = commands
        let habit = UUID()
        let (r, _) = try c.addRoutine(title: "morning", timeMinute: nil, steps: ["water", "vitamins"])
        var steps = r.steps
        steps[1].habitID = habit
        r.steps = steps
        let ids = r.steps.map(\.id)
        _ = try c.update(r, title: "morning", timeMinute: nil, steps: ["water", "vitamins + fish oil", "stretch"])
        #expect(r.steps.count == 3)
        #expect(r.steps[0].id == ids[0])
        #expect(r.steps[1].id == ids[1])
        #expect(r.steps[1].habitID == habit)
        #expect(r.steps[1].title == "vitamins + fish oil")
        #expect(!ids.contains(r.steps[2].id))
    }

    // MARK: Projects

    /// Architect 2: Keep its tasks leaves them in place with no project name on them; Undo puts it back.
    @Test func deletingAProjectAndKeepingItsTasksTakesItsNameOffThem() throws {
        let c = commands
        let (p, _) = try c.addProject(title: "book club")
        let (t, _) = try c.add(EntryDraft(title: "pick a book", day: today, project: p))
        let undo = c.delete(p, tasks: .keep)
        #expect(p.deletedAt != nil)
        #expect(t.deletedAt == nil)
        #expect(t.project == nil)
        #expect(queries.items(on: today).contains { $0.entry === t })
        try undo.revert()
        #expect(p.deletedAt == nil)
        #expect(t.project === p)
    }

    /// Architect 2: Delete them too sends its tasks to Trash with it; restoring the project brings
    /// them back; its notes stay, unlinked.
    @Test func deletingAProjectWithItsTasksAndRestoringIt() throws {
        let c = commands
        let (p, _) = try c.addProject(title: "book club")
        let (t, _) = try c.add(EntryDraft(title: "pick a book", day: today, project: p))
        let (n, _) = try c.add(EntryDraft(kind: .note, title: "ideas", project: p))
        let undo = c.delete(p, tasks: .delete)
        #expect(undo.message.contains("1 task"))
        #expect(t.deletedAt == p.deletedAt)
        #expect(n.deletedAt == nil && n.project == nil)
        #expect(!queries.items(on: today).contains { $0.entry === t })
        let trashed = try #require(queries.trashAll().first { if case .project(let x) = $0 { x === p } else { false } })
        _ = c.restore(trashed)
        #expect(p.deletedAt == nil)
        #expect(t.deletedAt == nil)
        #expect(t.project === p)
    }

    /// Architect 3: in focus means active and marked; a paused project with the flag isn't.
    @Test func inFocusMeansActiveAndMarked() throws {
        let c = commands
        let (p, _) = try c.addProject(title: "quilt")
        _ = c.setFocus(p, true)
        #expect(queries.focusProjects().contains { $0 === p })
        _ = c.update(p) { $0.status = .paused }
        #expect(p.isFocus)
        #expect(!p.isInFocus)
        #expect(!queries.focusProjects().contains { $0 === p })
        #expect(queries.focusProjects().allSatisfy { $0.isFocus && $0.status == .active })
    }

    /// Architect 8: New project saves done means, links and a new area in one Undo.
    @Test func newProjectSavesEverythingAndANewAreaInOneUndo() throws {
        let c = commands
        let areasBefore = queries.areas().count
        let (p, undo) = try c.addProject(title: "kiln", why: "make bowls", doneMeans: "six bowls", links: ["https://example.com"],
                                         newArea: "Making")
        #expect(p.doneMeans == "six bowls")
        #expect(p.links == ["https://example.com"])
        #expect(p.area?.name == "Making")
        #expect(queries.areas().count == areasBefore + 1)
        try undo.revert()
        #expect(queries.areas().count == areasBefore)
        #expect(!queries.projects().contains { $0.title == "kiln" })
    }

    /// Architect 9: two areas with the same name are one group, keyed by id; "No area" is last.
    @Test func areaGroupsMergeSameNamesAndKeyById() throws {
        let c = commands
        let a1 = Area(name: "Done", sortOrder: 50)
        let a2 = Area(name: "done", sortOrder: 51)
        context.insert(a1); context.insert(a2)
        let (p1, _) = try c.addProject(title: "one", area: a1)
        let (p2, _) = try c.addProject(title: "two", area: a2)
        let (p3, _) = try c.addProject(title: "three")
        let groups = queries.areaGroups([p1, p2, p3])
        #expect(groups.filter { $0.name.lowercased() == "done" }.count == 1)
        #expect(groups.first { $0.name.lowercased() == "done" }?.projects.count == 2)
        #expect(groups.last?.id == AreaGroup.noAreaID)
        #expect(groups.last?.name == "No area")
        #expect(Set(groups.map(\.id)).count == groups.count)
        #expect(queries.areaGroups([], includeEmpty: true).count >= 2)
    }

    // MARK: Habits

    /// Architect 5 and UI 6: a day counts as met only when its goal was reached on a due day.
    @Test func metDaysCountOnlyGoalsReachedOnDueDays() throws {
        let c = commands
        let (h, _) = try c.addHabit(title: "water", rhythm: .amountPerDay(8), unit: "glasses")
        h.startedOn = today.adding(days: -6)
        _ = c.log(h, on: today.adding(days: -2), value: 3)
        _ = c.log(h, on: today.adding(days: -1), value: 8)
        _ = c.log(h, on: today.adding(days: -9), value: 8)   // before it started
        let met = queries.metDays(of: h, in: today.adding(days: -27)...today)
        #expect(met == [today.adding(days: -1)])
        let (onDays, _) = try c.addHabit(title: "gym", rhythm: .onDays([.monday]))
        onDays.startedOn = today.adding(days: -10)
        _ = c.log(onDays, on: today, value: 1)   // Thursday: a rest day
        #expect(queries.metDays(of: onDays, in: today.adding(days: -27)...today).isEmpty)
    }

    /// Architect 6: This week's target, met and left come from HabitStats.
    @Test func weekNumbersComeFromHabitStats() {
        let thu = today
        let mon = thu.startOfWeek(.monday)
        // Every day, met Mon and Tue, today open: 2 of 7, 4 left (today and Fri to Sun).
        var s = HabitStats.compute(rhythm: .daily, logs: [mon: 1, mon.adding(days: 1): 1], today: thu, startedOn: mon)
        #expect(s.weekTarget == 7 && s.weekMet == 2 && s.weekLeft == 4)
        // Mon/Wed/Fri, met Wed: 1 of 3, Fri left.
        s = HabitStats.compute(rhythm: .onDays([.monday, .wednesday, .friday]), logs: [mon.adding(days: 2): 1], today: thu, startedOn: mon)
        #expect(s.weekTarget == 3 && s.weekMet == 1 && s.weekLeft == 1)
        // 3 times a week, met Mon, Tue and Wed: nothing left by Thursday (QA, Dec 19).
        s = HabitStats.compute(rhythm: .timesPerWeek(3), logs: [mon: 1, mon.adding(days: 1): 1, mon.adding(days: 2): 1], today: thu, startedOn: mon)
        #expect(s.weekTarget == 3 && s.weekMet == 3 && s.weekLeft == 0)
    }

    /// Designer 14: on-days read "Mon · Wed · Sat".
    @Test func onDaysJoinWithDots() {
        #expect(HabitRhythm.onDays([.monday, .wednesday, .saturday]).label(unit: nil) == "Mon · Wed · Sat")
    }

    /// Architect 14: a passed hard deadline reads "days late", as Ask and the nudges say.
    @Test func aPassedDeadlineReadsLate() {
        #expect(DeadlinePace.count(due: today.adding(days: -3), today: today) == "3 days late")
        #expect(DeadlinePace.count(due: today.adding(days: -1), today: today) == "1 day late")
        #expect(DeadlinePace.count(due: today.adding(days: 104), today: today) == "104 days")
        #expect(DeadlinePace.count(due: today.adding(days: 1), today: today) == "1 day")
    }

    /// Architect 15: pause and archive come back with Undo.
    @Test func pauseAndArchiveAHabitWithUndo() throws {
        let c = commands
        let (h, _) = try c.addHabit(title: "journal", rhythm: .daily)
        let paused = c.setPaused(h, true)
        #expect(!queries.habitsDue(on: today).contains { $0 === h })
        try paused.revert()
        #expect(queries.habitsDue(on: today).contains { $0 === h })
        let archived = c.archive(h)
        #expect(!queries.habits().contains { $0 === h })
        try archived.revert()
        #expect(queries.habits().contains { $0 === h })
    }
}
#endif
