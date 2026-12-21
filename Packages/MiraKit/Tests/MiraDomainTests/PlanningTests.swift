#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraServices
import MiraPreviewData

/// Phase 3: master lists, habits, milestones and nudges, against the Dec 17 world.
@MainActor
@Suite("Planning")
struct PlanningTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    @Test func subtaskTickAndUndo() throws {
        var d = EntryDraft(title: "visit venues")
        d.subtasks = [Subtask(title: "the loft"), Subtask(title: "garden room")]
        let (e, _) = try commands.add(d)
        let id = e.subtasks[1].id
        let undo = commands.toggleSubtask(id, of: e)
        #expect(e.subtasks.map(\.isDone) == [false, true])
        try undo.revert()
        #expect(e.subtasks.allSatisfy { !$0.isDone })
    }

    @Test func monthsMetCountsDueDaysSinceStart() throws {
        let (h, _) = try commands.addHabit(title: "stretch", rhythm: .daily)
        h.startedOn = today.adding(days: -3)
        _ = commands.log(h, on: today.adding(days: -1))
        _ = commands.log(h, on: today.adding(days: -2))
        let months = queries.monthsMet(of: h, today: today)
        #expect(months.first?.met == 2)
        #expect(months.first?.days == min(4, today.day))
        #expect(months.first?.isCurrent == true)
        #expect(months.count <= 2)
    }

    /// UI recheck R2: a weekly habit's months count weeks, the way Calendar's Month does.
    @Test func aWeeklyHabitsMonthsCountWeeks() throws {
        let (h, _) = try commands.addHabit(title: "long walk", rhythm: .timesPerWeek(1))
        h.startedOn = today.firstOfMonth.adding(months: -1)
        _ = commands.log(h, on: today)
        let months = queries.monthsMet(of: h, today: today, weekStart: .monday)
        let now = try #require(months.first)
        #expect(now.isWeekly && now.unit == "week")
        #expect(now.days == HabitPeriod.weeks(in: today.firstOfMonth, today: today, weekStart: .monday).count)
        #expect(now.met == 1)
        #expect(now.metWeeks.contains(today.startOfWeek(.monday)))
    }

    @Test func routinesAddEditKeepTicksAndUndo() throws {
        let (r, undoAdd) = try commands.addRoutine(title: "  evening wind-down ", timeMinute: 21 * 60, steps: ["tea", " ", "stretch"])
        #expect(r.title == "evening wind-down")
        #expect(r.steps.map(\.title) == ["tea", "stretch"])
        #expect(queries.routines().contains { $0.id == r.id })
        let tea = r.steps[0]
        _ = commands.toggleStep(tea, on: today)
        let undoEdit = try commands.update(r, title: "wind-down", timeMinute: 21 * 60 + 30, steps: ["tea", "read", "stretch"])
        #expect(r.steps.first?.id == tea.id)
        #expect(queries.routineProgress(on: today).first { $0.routine.id == r.id }.map { ($0.done, $0.total) } ?? (0, 0) == (1, 3))
        try undoEdit.revert()
        #expect(r.title == "evening wind-down")
        #expect(r.steps.count == 2)
        #expect(throws: DomainError.emptyTitle) { try commands.update(r, title: " ", timeMinute: nil, steps: []) }
        _ = commands.delete(r)
        #expect(!queries.routines().contains { $0.id == r.id })
        try undoAdd.revert()
    }

    @Test func masterListLinesEditDeleteAndUndo() throws {
        let (list, _) = try commands.addList("Books to read")
        _ = try commands.addLine("Middlemarch", to: list)
        _ = try commands.addLine("Beloved", to: list)
        let edit = try commands.editLine(at: 1, of: list, to: "Song of Solomon")
        #expect(list.lines == ["Middlemarch", "Song of Solomon"])
        try edit.revert()
        #expect(list.lines == ["Middlemarch", "Beloved"])
        let del = try commands.deleteLine(at: 0, of: list)
        #expect(list.lines == ["Beloved"])
        try del.revert()
        #expect(list.lines == ["Middlemarch", "Beloved"])
        #expect(throws: DomainError.emptyTitle) { try commands.addLine("  ", to: list) }
    }

    @Test func sendingALineToAnytimeKeepsTheLine() throws {
        let (list, _) = try commands.addList("Someday")
        _ = try commands.addLine("Learn to sail", to: list)
        let before = queries.anytime().count
        let undo = try commands.sendToAnytime(lineAt: 0, of: list)
        #expect(queries.anytime().count == before + 1)
        #expect(list.lines == ["Learn to sail"])
        try undo.revert()
        #expect(queries.anytime().count == before)
    }

    @Test func newHabitShowsUpAndRefusesAnEmptyName() throws {
        let before = queries.habits().count
        let (h, undo) = try commands.addHabit(title: "Stretch", rhythm: .timesPerWeek(3))
        #expect(queries.habits().count == before + 1)
        #expect(h.startedOn == today)
        #expect(throws: DomainError.emptyTitle) { try commands.update(h, title: " ", rhythm: .daily, unit: nil) }
        #expect(h.title == "Stretch")
        try undo.revert()
        #expect(queries.habits().count == before)
    }

    @Test func clearingALogEmptiesTheRingAndUndoRestoresIt() throws {
        let (h, _) = try commands.addHabit(title: "Read", rhythm: .daily)
        _ = commands.log(h, on: today)
        #expect(queries.stats(for: h, today: today).isDoneToday)
        let undo = commands.clearLog(h, on: today)
        #expect(!queries.stats(for: h, today: today).isDoneToday)
        try undo.revert()
        #expect(queries.stats(for: h, today: today).isDoneToday)
    }

    @Test func deletingAMilestoneKeepsItsTasks() throws {
        let (p, _) = try commands.addProject(title: "Garden")
        let (m, _) = try commands.addMilestone("Beds built", to: p)
        _ = try commands.addTask("Buy timber", to: p, milestone: m)
        let undo = commands.delete(m)
        #expect(queries.tasks(of: p).count == 1)
        // The task keeps its link to the deleted milestone (so restoring it from Trash brings the
        // group back), but nothing shows it under a milestone (review 05, architect 7).
        #expect(queries.tasks(of: p).first?.liveMilestone == nil)
        #expect(queries.nextTask(of: p)?.title == "Buy timber")
        try undo.revert()
        #expect(queries.tasks(of: p).first?.milestone?.id == m.id)
    }

    @Test func nudgeInputsCoverTimedItemsAndAnytime() {
        let inputs = queries.nudgeInputs(today: today)
        #expect(!inputs.timed.isEmpty)
        #expect(inputs.timed.allSatisfy { $0.day >= today })
        #expect(inputs.anytime.count == queries.anytime().count)
    }

    @Test func nudgeButtonsUseTheSameCommands() throws {
        let (e, _) = try commands.add(EntryDraft(title: "Call the bank", day: today, startMinute: 16 * 60))
        let nudges = NudgeCoordinator(commands: commands, scheduler: SilentNudgeScheduler(), minuteNow: { 14 * 60 }, settings: .standard)
        let undo = try #require(nudges.handle(.tomorrow, subjectID: e.id.uuidString, kind: .reminder))
        #expect(e.day == today.adding(days: 1))
        try undo.revert()
        #expect(e.day == today)
        _ = nudges.handle(.done, subjectID: e.id.uuidString, kind: .reminder)
        #expect(e.isDone)
    }

    @Test func hidingACalendarIsRemembered() throws {
        let undo = commands.setHidden(true, calendarID: "work", title: "Work")
        #expect(queries.hiddenCalendarIDs() == ["work"])
        try undo.revert()
        #expect(queries.hiddenCalendarIDs().isEmpty)
    }
}
#endif
