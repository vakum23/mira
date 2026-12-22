import Foundation
import SwiftData
import MiraCore
import MiraModel

// astrid, Dec 21: "I should be able to reorder anything." One way to write an order, for every
// list she makes, with one Undo: a `sortOrder: Double` (midpoints, so nothing else moves), an
// `Int` order (renumbered), or an array kept on its owner (moved within it).

extension Commands {
    /// Moves `item` to just before `target` in `items` (her order now), or last when `target` is
    /// nil, by writing a Double order field. Only the moved item changes, set to the midpoint of
    /// its new neighbours; the list is renumbered only when two of them share a value.
    public func reorder<T: AnyObject>(_ items: [T], moving item: T, before target: T?,
                                      order: ReferenceWritableKeyPath<T, Double>, message: String) -> Undo {
        let before = items.map { ($0, $0[keyPath: order]) }
        var rest = items.filter { $0 !== item }
        let at = target.flatMap { t in rest.firstIndex { $0 === t } } ?? rest.count
        let prev = at > 0 ? rest[at - 1][keyPath: order] : nil
        let next = at < rest.count ? rest[at][keyPath: order] : nil
        switch (prev, next) {
        case let (p?, n?) where p < n: item[keyPath: order] = (p + n) / 2
        case let (p?, nil): item[keyPath: order] = p + 1
        case let (nil, n?): item[keyPath: order] = n - 1
        case (nil, nil): item[keyPath: order] = 1
        default:
            // Neighbours share a value (all 0 when never ordered): number them all.
            rest.insert(item, at: at)
            for (i, x) in rest.enumerated() { x[keyPath: order] = Double(i + 1) }
        }
        try? context.save()
        return Undo(message) { [self] in
            for (x, o) in before { x[keyPath: order] = o }
            try? self.context.save()
        }
    }

    /// The same for an `Int` order field (a milestone's): renumbered 0, 1, 2…
    public func reorder<T: AnyObject>(_ items: [T], moving item: T, before target: T?,
                                      order: ReferenceWritableKeyPath<T, Int>, message: String) -> Undo {
        let before = items.map { ($0, $0[keyPath: order]) }
        var rest = items.filter { $0 !== item }
        let at = target.flatMap { t in rest.firstIndex { $0 === t } } ?? rest.count
        rest.insert(item, at: at)
        for (i, x) in rest.enumerated() { x[keyPath: order] = i }
        try? context.save()
        return Undo(message) { [self] in
            for (x, o) in before { x[keyPath: order] = o }
            try? self.context.save()
        }
    }

    /// The same for an array kept on its owner (a routine's steps, a list's lines): the element
    /// at `from` goes to just before the one now at `before` (or last when nil).
    public func reorder<Owner: AnyObject, Element>(_ owner: Owner, _ array: ReferenceWritableKeyPath<Owner, [Element]>,
                                                   from: Int, before: Int?, message: String) -> Undo {
        let was = owner[keyPath: array]
        guard was.indices.contains(from) else { return Undo("") {} }
        var now = was
        let x = now.remove(at: from)
        let at = before.map { $0 > from ? $0 - 1 : $0 } ?? now.count
        now.insert(x, at: min(max(0, at), now.count))
        owner[keyPath: array] = now
        try? context.save()
        return Undo(message) { [self] in
            owner[keyPath: array] = was
            try? self.context.save()
        }
    }

    /// Move up (-1) or down (+1) one place: the target `before` for `reorder`, or nil when the
    /// move would leave the list (and "" for no target at all, last place).
    public static func neighbour<T: AnyObject>(_ items: [T], of item: T, by step: Int) -> (ok: Bool, before: T?) {
        guard let i = items.firstIndex(where: { $0 === item }) else { return (false, nil) }
        let j = i + step
        guard j >= 0, j < items.count, step != 0 else { return (false, nil) }
        return (true, step < 0 ? items[j] : (j + 1 < items.count ? items[j + 1] : nil))
    }

    // MARK: Her lists, each through the one reorder

    /// A project among others (in an area, or in Projects).
    public func moveProject(_ project: Project, in list: [Project], before target: Project?) -> Undo {
        reorder(list, moving: project, before: target, order: \.sortOrder, message: "\(project.title.withoutDoneMark) · moved")
    }

    /// Projects is one list (astrid, Dec 21: "pull them out of the area headings"), so their order
    /// is one order across areas. Until now each area numbered its own, so values repeat across
    /// areas: number them once, area by area in the Areas order, each area's in its own order, with
    /// no area last. Nothing to do (nil) once every live project has its own place.
    public func flattenProjectOrder() -> Undo? {
        let q = Queries(context)
        let all = q.projects().filter { $0.deletedAt == nil }
        guard Set(all.map(\.sortOrder)).count < all.count else { return nil }
        let inOrder = q.areaGroups(all.sorted { $0.sortOrder < $1.sortOrder }).flatMap(\.projects)
        let before = inOrder.map { ($0, $0.sortOrder) }
        for (i, p) in inOrder.enumerated() { p.sortOrder = Double(i + 1) }
        try? context.save()
        return Undo("Projects · one order") { [self] in
            for (p, o) in before { p.sortOrder = o }
            try? self.context.save()
        }
    }

    public func moveHabit(_ habit: Habit, in list: [Habit], before target: Habit?) -> Undo {
        reorder(list, moving: habit, before: target, order: \.sortOrder, message: "\(habit.title) · moved")
    }

    public func moveRoutine(_ routine: Routine, in list: [Routine], before target: Routine?) -> Undo {
        reorder(list, moving: routine, before: target, order: \.sortOrder, message: "\(routine.title) · moved")
    }

    /// An Anytime thing among the others.
    public func moveAnytime(_ entry: Entry, in list: [Entry], before target: Entry?) -> Undo {
        reorder(list, moving: entry, before: target, order: \.sortOrder, message: "\(entry.title.withoutDoneMark) · moved")
    }

    /// A routine's step, by its place in the routine.
    public func moveStep(of routine: Routine, from: Int, before: Int?) -> Undo {
        reorder(routine, \.steps, from: from, before: before, message: "\(routine.title) · step moved")
    }
}
