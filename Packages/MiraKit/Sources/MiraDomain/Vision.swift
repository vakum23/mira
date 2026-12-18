import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Commands {
    private func commitVision() { try? context.save() }

    // MARK: Subtasks

    /// Ticks or unticks one subtask of a task.
    public func toggleSubtask(_ id: UUID, of entry: Entry) -> Undo {
        let before = entry.subtasks
        var subs = before
        guard let i = subs.firstIndex(where: { $0.id == id }) else { return Undo("") {} }
        subs[i].isDone.toggle()
        entry.subtasks = subs
        entry.updatedAt = Date()
        commitVision()
        return Undo(subs[i].isDone ? "Done" : "Not done") { [self] in
            entry.subtasks = before
            commitVision()
        }
    }

    // MARK: Routines

    /// A new routine with its steps; blank steps are dropped. An empty name is refused.
    public func addRoutine(title: String, timeMinute: Int?, steps: [String]) throws -> (Routine, Undo) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let lines = steps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let r = Routine(title: t, timeMinute: timeMinute, steps: lines.map { RoutineStep(title: $0) })
        r.sortOrder = (Queries(context).routines().map(\.sortOrder).max() ?? 0) + 1
        context.insert(r)
        commitVision()
        return (r, Undo("Routine added") { [self] in
            context.delete(r)
            commitVision()
        })
    }

    /// Renames a routine, moves its time, and rewrites its steps. Steps keep their identity (and
    /// today's ticks) when their wording is unchanged.
    public func update(_ routine: Routine, title: String, timeMinute: Int?, steps: [String]) throws -> Undo {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let before = (routine.title, routine.timeMinute, routine.steps)
        let old = routine.steps
        let lines = steps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        routine.title = t
        routine.timeMinute = timeMinute
        routine.steps = lines.map { line in old.first { $0.title == line } ?? RoutineStep(title: line) }
        commitVision()
        return Undo("Routine saved") { [self] in
            routine.title = before.0
            routine.timeMinute = before.1
            routine.steps = before.2
            commitVision()
        }
    }

    /// Deletes a routine (soft, so Undo brings it back).
    public func delete(_ routine: Routine) -> Undo {
        routine.deletedAt = Date()
        commitVision()
        return Undo("Routine deleted") { [self] in
            routine.deletedAt = nil
            commitVision()
        }
    }

    // MARK: Habits

    public func addHabit(title: String, rhythm: HabitRhythm, unit: String? = nil) throws -> (Habit, Undo) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let h = Habit(title: t, rhythm: rhythm, unit: unit)
        h.startedOn = today()
        h.sortOrder = (Queries(context).habits(includeArchived: true).map(\.sortOrder).max() ?? 0) + 1
        context.insert(h)
        commitVision()
        return (h, Undo("Habit added") { [self] in
            context.delete(h)
            commitVision()
        })
    }

    /// Renames a habit or changes its rhythm. An empty name is refused.
    public func update(_ habit: Habit, title: String, rhythm: HabitRhythm, unit: String?) throws -> Undo {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let before = (habit.title, habit.rhythm, habit.unit)
        habit.title = t
        habit.rhythm = rhythm
        habit.unit = unit
        commitVision()
        return Undo("Habit saved") { [self] in
            habit.title = before.0
            habit.rhythm = before.1
            habit.unit = before.2
            commitVision()
        }
    }

    /// Removes the day's log for a habit (the ring back to empty).
    public func clearLog(_ habit: Habit, on day: LocalDay) -> Undo {
        let logs = (habit.logs ?? []).filter { $0.dayISO == day.iso && $0.deletedAt == nil }
        for log in logs { log.deletedAt = Date() }
        commitVision()
        return Undo("Cleared") { [self] in
            for log in logs { log.deletedAt = nil }
            commitVision()
        }
    }

    // MARK: Milestones

    public func update(_ milestone: Milestone, title: String, day: LocalDay?) throws -> Undo {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let before = (milestone.title, milestone.dayISO)
        milestone.title = t
        milestone.dayISO = day?.iso
        commitVision()
        return Undo("Milestone saved") { [self] in
            milestone.title = before.0
            milestone.dayISO = before.1
            commitVision()
        }
    }

    public func toggleDone(_ milestone: Milestone) -> Undo {
        milestone.isDone.toggle()
        commitVision()
        return Undo(milestone.isDone ? "Milestone done" : "Milestone reopened") { [self] in
            milestone.isDone.toggle()
            commitVision()
        }
    }

    /// Deletes a milestone. Its tasks stay in the project, without a milestone.
    public func delete(_ milestone: Milestone) -> Undo {
        let tasks = milestone.entries ?? []
        milestone.deletedAt = Date()
        for t in tasks { t.milestone = nil }
        commitVision()
        return Undo("Milestone deleted") { [self] in
            milestone.deletedAt = nil
            for t in tasks { t.milestone = milestone }
            commitVision()
        }
    }

    /// Adds a task to a project, under a milestone if given.
    public func addTask(_ title: String, to project: Project, milestone: Milestone? = nil) throws -> Undo {
        let (_, undo) = try add(EntryDraft(title: title, project: project, milestone: milestone))
        return undo
    }
}
