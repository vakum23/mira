import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Commands {
    private func commitVision() { try? context.save() }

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
