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
        let lines = steps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        let r = try makeRoutine(title: title, timeMinute: timeMinute, steps: lines.map { RoutineStep(title: $0) })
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
        // A step keeps its identity (today's tick, its habit) when its words are unchanged, or when
        // it's reworded in place: the step at the same position that no other line claimed.
        var used = Set<UUID>()
        var steps: [RoutineStep] = lines.map { line in
            guard let same = old.first(where: { $0.title == line && !used.contains($0.id) }) else { return RoutineStep(title: line) }
            used.insert(same.id)
            return same
        }
        for i in steps.indices where !old.contains(where: { $0.id == steps[i].id }) {
            if i < old.count, !used.contains(old[i].id), !lines.contains(old[i].title) {
                var kept = old[i]
                kept.title = steps[i].title
                steps[i] = kept
                used.insert(kept.id)
            }
        }
        routine.steps = steps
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
        return Undo(DeletedToast.words(routine.title)) { [self] in
            routine.deletedAt = nil
            commitVision()
        }
    }

    // MARK: Habits

    public func addHabit(title: String, rhythm: HabitRhythm, unit: String? = nil) throws -> (Habit, Undo) {
        let h = try makeHabit(title: title, rhythm: rhythm, unit: unit)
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

    /// Sets a day's total for a habit (spec 1.9): the day's logs are replaced by one log of
    /// `total`, or none for 0, so a wrong number can be corrected after the toast has gone.
    /// Undo brings the old logs back. Nil when the total is already that, or the habit is
    /// filled by Apple Health. A negative total is refused.
    public func setTotal(_ habit: Habit, on day: LocalDay, to total: Double) throws -> Undo? {
        guard total >= 0, total.isFinite else { throw DomainError.invalidAmount }
        guard habit.source == .manual else { return nil }
        let old = (habit.logs ?? []).filter { $0.dayISO == day.iso && $0.deletedAt == nil }
        guard old.reduce(0, { $0 + $1.value }) != total else { return nil }
        let now = Date()
        for l in old { l.deletedAt = now }
        var made: HabitLog?
        if total > 0 {
            let log = HabitLog(day: day, value: total, habit: habit)
            context.insert(log)
            made = log
        }
        commitVision()
        return Undo("Total set") { [self] in
            if let made { self.context.delete(made) }
            for l in old { l.deletedAt = nil }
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
        // Its name and the header's word, "reached" (recheck N17).
        return Undo(MilestoneWords.toast(milestone.title, reached: milestone.isDone)) { [self] in
            milestone.isDone.toggle()
            commitVision()
        }
    }

    /// The milestone's circle: reaches it, or un-reaches it (QA Q14). One reached because every
    /// task is done is un-reached by reopening the task done last, so it reads as open again.
    public func toggleReached(_ milestone: Milestone) -> Undo {
        let queries = Queries(context)
        guard queries.isReached(milestone) else { return toggleDone(milestone) }
        let wasMarked = milestone.isDone
        milestone.isDone = false
        var reopened: Undo?
        if queries.isReached(milestone) {
            let last = (milestone.entries ?? [])
                .filter { $0.deletedAt == nil && $0.kind == .task && $0.status != .letGo && $0.isDone && !$0.isRepeating }
                .max { ($0.doneAt ?? .distantPast) < ($1.doneAt ?? .distantPast) }
            if let last { reopened = toggleDone(last) }
        }
        commitVision()
        return Undo(MilestoneWords.toast(milestone.title, reached: false)) { [self] in
            try reopened?.revert()
            milestone.isDone = wasMarked
            commitVision()
        }
    }

    /// Deletes a milestone to Trash. Its tasks stay in the project as loose steps, still linked
    /// to it, so restoring the milestone from Trash puts them back under it.
    public func delete(_ milestone: Milestone) -> Undo {
        milestone.deletedAt = Date()
        commitVision()
        return Undo(DeletedToast.words(milestone.title)) { [self] in
            milestone.deletedAt = nil
            commitVision()
        }
    }

    /// Adds a task to a project, under a milestone if given.
    public func addTask(_ title: String, to project: Project, milestone: Milestone? = nil) throws -> Undo {
        let (_, undo) = try add(EntryDraft(title: title, project: project, milestone: milestone))
        return undo
    }
}

/// "Walls reached", "Walls not reached".
public enum MilestoneWords {
    public static func toast(_ title: String, reached: Bool) -> String {
        let t = title.withoutDoneMark.trimmingCharacters(in: .whitespaces)
        return "\(t.isEmpty ? "Milestone" : t) \(reached ? "reached" : "not reached")"
    }
}
