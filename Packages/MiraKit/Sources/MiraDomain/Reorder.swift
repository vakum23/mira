import Foundation
import SwiftData
import MiraCore
import MiraModel

// astrid, Dec 21: "I can't reorder milestones." Milestones and a project's tasks move by drag
// or by Move up / Move down / Move to milestone, each one step with its Undo. The order lives in
// `Milestone.order` and `Entry.sortOrder`, which were already there.

extension Commands {
    /// Puts a milestone just before `target`, or last when `target` is nil.
    public func moveMilestone(_ milestone: Milestone, before target: Milestone?) -> Undo {
        guard let project = milestone.project else { return Undo("") {} }
        return reorder(project.orderedMilestones, moving: milestone, before: target, order: \.order,
                       message: "\(milestone.title.withoutDoneMark) · moved")
    }

    /// Move up (-1) or down (+1) one place among the project's milestones.
    public func moveMilestone(_ milestone: Milestone, by step: Int) -> Undo {
        let all = milestone.project?.orderedMilestones ?? []
        guard let i = all.firstIndex(where: { $0.id == milestone.id }) else { return Undo("") {} }
        let j = i + step
        guard j >= 0, j < all.count else { return Undo("") {} }
        // Up: before the one at j. Down: before the one after j, or last.
        let target = step < 0 ? all[j] : (j + 1 < all.count ? all[j + 1] : nil)
        return moveMilestone(milestone, before: target)
    }

    /// Puts a task under `milestone` (nil: the project's other steps), just before `target`
    /// there, or last when `target` is nil.
    public func moveTask(_ task: Entry, to milestone: Milestone?, before target: Entry?) -> Undo {
        guard let project = task.project else { return Undo("") {} }
        let all = Queries(context).orderedTasks(of: project)
        let before = all.map { ($0, $0.sortOrder, $0.milestone) }
        let from = task.liveMilestone
        var there = all.filter { $0.id != task.id && $0.liveMilestone?.id == milestone?.id }
        let at = target.flatMap { t in there.firstIndex { $0.id == t.id } } ?? there.count
        there.insert(task, at: at)
        task.milestone = milestone
        for (i, e) in there.enumerated() { e.sortOrder = Double(i + 1) }
        try? context.save()
        let title = task.title.withoutDoneMark
        let message = from?.id == milestone?.id ? "\(title) · moved"
            : "\(title) · moved to \(milestone?.title.withoutDoneMark ?? "Other steps")"
        return Undo(message) { [self] in
            for (e, o, m) in before { e.sortOrder = o; e.milestone = m }
            try? self.context.save()
        }
    }

    /// Move up (-1) or down (+1) one place within its milestone.
    public func moveTask(_ task: Entry, by step: Int) -> Undo {
        guard let project = task.project else { return Undo("") {} }
        let mine = Queries(context).orderedTasks(of: project).filter { $0.liveMilestone?.id == task.liveMilestone?.id }
        guard let i = mine.firstIndex(where: { $0.id == task.id }) else { return Undo("") {} }
        let j = i + step
        guard j >= 0, j < mine.count else { return Undo("") {} }
        let target = step < 0 ? mine[j] : (j + 1 < mine.count ? mine[j + 1] : nil)
        return moveTask(task, to: task.liveMilestone, before: target)
    }

    /// "Set date: Dec 31?" on a task with no date whose title names a month. Only on her tap.
    public func dateFromTitle(_ task: Entry, today: LocalDay) -> Undo? {
        guard task.day == nil, !task.isRepeating, let d = MonthInTitle.suggestion(for: task.title, today: today) else { return nil }
        return move(task, to: .day(d))
    }
}
