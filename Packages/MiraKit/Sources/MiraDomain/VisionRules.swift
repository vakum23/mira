import Foundation
import SwiftData
import MiraCore
import MiraModel

// Vision's shared rules (feature review 05, Dec 19): what "in focus" and "reached" mean, the
// next step, area groups and the days a habit was met. Every screen reads these, so the project
// page, Calendar, Ask, the Watch and the widget agree.

extension Project {
    /// In focus: she put it in focus and it's active. A paused, someday or finished project
    /// left with the flag on is not in focus anywhere.
    public var isInFocus: Bool { isFocus && status == .active && deletedAt == nil }
}

extension Entry {
    /// Its milestone, unless that milestone is in Trash (a deleted milestone keeps its tasks
    /// linked so restoring it puts them back; until then they're loose steps).
    public var liveMilestone: Milestone? {
        guard let m = milestone, m.deletedAt == nil else { return nil }
        return m
    }
}

/// How the projects split into areas, keyed by the area's id so two areas with the same name (made
/// on two devices before they synced) or an area called "Done" can't clash with each other.
public struct AreaGroup: Identifiable {
    /// The area's id, or `AreaGroup.noAreaID` for projects with no area.
    public let id: String
    public let name: String
    /// The areas merged into this group: more than one when two share a name.
    public let areas: [Area]
    public let projects: [Project]

    public init(id: String, name: String, areas: [Area], projects: [Project]) {
        self.id = id; self.name = name; self.areas = areas; self.projects = projects
    }

    public static let noAreaID = "no-area"
    /// What projects with no area are called, in every view.
    public static let noAreaName = "No area"
    public var area: Area? { areas.first }
}

extension Queries {
    /// The area with this id, if it is still there and not archived.
    public func area(id: String) -> Area? {
        areas().first { $0.id.uuidString == id }
    }

    // MARK: Focus

    /// Projects in focus: active and marked in focus. Vision's In focus, Calendar's focus card,
    /// the Watch's next steps and the project widget all read this.
    public func focusProjects() -> [Project] {
        projects().filter(\.isInFocus)
    }

    // MARK: Milestones

    /// A milestone is reached when she marked it so, or when it has tasks and every one is done.
    public func isReached(_ milestone: Milestone) -> Bool {
        if milestone.isDone { return true }
        let tasks = (milestone.entries ?? []).filter { $0.deletedAt == nil && $0.kind == .task && $0.status != .letGo }
        return !tasks.isEmpty && tasks.allSatisfy(\.isDone)
    }

    /// "1 of 4 reached".
    public func milestoneProgress(of project: Project) -> (reached: Int, total: Int) {
        let ms = project.orderedMilestones
        return (ms.filter { isReached($0) }.count, ms.count)
    }

    /// A project's live tasks in the one order every screen uses: milestone order, then the
    /// order they were made (sortOrder, then createdAt for ones made in the same instant).
    public func orderedTasks(of project: Project) -> [Entry] {
        let order = Dictionary(uniqueKeysWithValues: project.orderedMilestones.enumerated().map { ($1.id, $0) })
        return tasks(of: project).sorted { a, b in
            let ma = a.liveMilestone.flatMap { order[$0.id] } ?? .max
            let mb = b.liveMilestone.flatMap { order[$0.id] } ?? .max
            if ma != mb { return ma < mb }
            if a.sortOrder != b.sortOrder { return a.sortOrder < b.sortOrder }
            return a.createdAt < b.createdAt
        }
    }

    // MARK: Areas

    /// Projects grouped by area, in area order, with "No area" last. Areas that share a name
    /// are one group. Empty areas are kept when `includeEmpty` (the Areas list offers "add a
    /// project" there). Finished projects come last inside each group.
    public func areaGroups(_ projects: [Project], includeEmpty: Bool = false) -> [AreaGroup] {
        var byName: [String: [Area]] = [:]
        var names: [String] = []
        for a in areas() {
            let key = a.name.lowercased()
            if byName[key] == nil { names.append(key) }
            byName[key, default: []].append(a)
        }
        func doneLast(_ ps: [Project]) -> [Project] { ps.filter { $0.status != .done } + ps.filter { $0.status == .done } }
        var out: [AreaGroup] = names.compactMap { key in
            let group = byName[key] ?? []
            let ids = Set(group.map(\.id))
            let ps = projects.filter { $0.area.map { ids.contains($0.id) } ?? false }
            guard includeEmpty || !ps.isEmpty, let first = group.first else { return nil }
            return AreaGroup(id: first.id.uuidString, name: first.name, areas: group, projects: doneLast(ps))
        }
        let live = Set(out.flatMap(\.areas).map(\.id))
        let loose = projects.filter { $0.area == nil || !live.contains($0.area!.id) }
        if !loose.isEmpty {
            out.append(AreaGroup(id: AreaGroup.noAreaID, name: AreaGroup.noAreaName, areas: [], projects: doneLast(loose)))
        }
        return out
    }

    // MARK: Habits

    /// The days in `range` a habit was met: its day's goal reached, on a day it was due, from the
    /// day it started. The Habits list's Week and Month and the habit page all read this.
    public func metDays(of habit: Habit, in range: ClosedRange<LocalDay>) -> Set<LocalDay> {
        let values = habit.valuesByDay
        let goal = habit.rhythm.dailyGoal
        let start = habit.startedOn ?? values.keys.min() ?? range.upperBound
        var out: Set<LocalDay> = []
        var d = range.lowerBound
        while d <= range.upperBound {
            if d >= start, habit.rhythm.isScheduled(on: d), (values[d] ?? 0) >= goal { out.insert(d) }
            d = d.adding(days: 1)
        }
        return out
    }
}

/// What happens to a project's tasks when it's deleted.
public enum ProjectTasksOnDelete: Sendable {
    /// They stay where they are, no longer in a project.
    case keep
    /// They go to Trash with the project, and come back with it.
    case delete
}

extension Commands {
    /// Deletes a project, asking first what happens to its tasks. Keep: every item filed to it
    /// stays, no longer showing the project's name. Delete: its tasks go to Trash with it (same
    /// moment, so restoring the project brings them back); its notes and plans stay, unlinked.
    public func delete(_ project: Project, tasks: ProjectTasksOnDelete) -> Undo {
        let now = Date()
        let live = (project.entries ?? []).filter { $0.deletedAt == nil }
        let trashed = tasks == .delete ? live.filter { $0.kind == .task } : []
        let unlinked = live.filter { e in !trashed.contains { $0 === e } }
        let milestones = unlinked.map { ($0, $0.milestone, $0.area) }
        project.deletedAt = now
        for e in trashed { e.deletedAt = now }
        for e in unlinked { e.project = nil; e.milestone = nil }
        try? context.save()
        let message = tasks == .delete && !trashed.isEmpty
            ? DeletedToast.words(project.title, with: DeletedToast.count(trashed.count, "task", "tasks"))
            : DeletedToast.words(project.title)
        return Undo(message) { [self] in
            project.deletedAt = nil
            for e in trashed { e.deletedAt = nil }
            // Only what still points nowhere: a task moved elsewhere before Undo stays where it went.
            for (e, m, a) in milestones where e.project == nil && e.area == a && e.deletedAt == nil {
                e.project = project; e.milestone = m
            }
            try? self.context.save()
        }
    }

    /// Puts a project in focus or takes it out. One path for the project page and the weekly reset.
    public func setFocus(_ project: Project, _ focus: Bool) -> Undo {
        let undo = update(project) { $0.isFocus = focus }
        return Undo(focus ? "\(project.title) · in focus" : "\(project.title) · not in focus", revert: undo.revert)
    }

    /// A new project with everything the sheet asks for. `newArea` makes (or reuses) an area by
    /// that name as part of the same save, so Cancel never leaves one behind and one Undo covers both.
    public func addProject(title: String, why: String = "", doneMeans: String, links: [String],
                           deadline: LocalDay? = nil, deadlineKind: DeadlineKind? = nil,
                           area: Area? = nil, newArea: String? = nil) throws -> (Project, Undo) {
        var parts: [Undo] = []
        var chosen = area
        if let newArea, let (a, made) = addArea(newArea) { chosen = a; parts.append(made) }
        let (p, added) = try addProject(title: title, why: why, deadline: deadline, deadlineKind: deadlineKind, area: chosen)
        p.doneMeans = doneMeans.trimmingCharacters(in: .whitespacesAndNewlines)
        p.links = links
        try? context.save()
        parts.insert(added, at: 0)
        return (p, Undo.combined("Project added", parts))
    }

    /// Makes the project and people named in the item editor's "New project…" and "New person…"
    /// (build 13, 3.17), when the item is saved, so Cancel leaves nothing behind. Blank names and
    /// people already there are skipped. One Undo takes them away again.
    public func makeLinks(project name: String?, people names: [String]) throws -> (project: Project?, people: [Person], undo: Undo) {
        var parts: [Undo] = []
        var project: Project?
        if let t = name?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty {
            let (p, u) = try addProject(title: t)
            project = p; parts.append(u)
        }
        let have = (try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil }))) ?? []
        var people: [Person] = [], madeNames: [String] = project.map { [$0.title] } ?? []
        for n in names {
            let t = n.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { continue }
            if let p = (have + people).first(where: { $0.name.caseInsensitiveCompare(t) == .orderedSame }) {
                if !people.contains(where: { $0 === p }) { people.append(p) }
                continue
            }
            let (p, u) = try addPerson(name: t)
            people.append(p); parts.append(u); madeNames.append(p.name)
        }
        return (project, people, Undo.combined("Added " + ListFormatter.localizedString(byJoining: madeNames), parts))
    }

    /// Sets or takes off just the deadline, from the project page's deadline pill (build 13, 3.10:
    /// it opened the whole project editor). "Deadline Mar 31", "No deadline".
    public func setDeadline(_ project: Project, to day: LocalDay?, kind: DeadlineKind) -> Undo {
        let saved = update(project) { p in
            p.deadline = day
            p.deadlineKind = day == nil ? nil : kind
        }
        let words = day.map { "Deadline \(Labels.shortMonthName($0.month)) \($0.day)" } ?? "No deadline"
        return Undo(words, revert: saved.revert)
    }

    /// Saves the project sheet's fields. `newArea` as in `addProject`.
    public func update(_ project: Project, title: String, why: String, doneMeans: String, links: [String],
                       deadline: LocalDay?, deadlineKind: DeadlineKind?, area: Area?, newArea: String? = nil) throws -> Undo {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw DomainError.emptyTitle }
        var parts: [Undo] = []
        var chosen = area
        if let newArea, let (a, made) = addArea(newArea) { chosen = a; parts.append(made) }
        let saved = update(project) { p in
            p.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            p.why = why
            p.deadline = deadline
            p.deadlineKind = deadline == nil ? nil : (deadlineKind ?? .soft)
            p.area = chosen
            p.doneMeans = doneMeans.trimmingCharacters(in: .whitespacesAndNewlines)
            p.links = links
        }
        return Undo.combined("Saved", [saved] + parts)
    }

    /// Files a project under an area, or under none, as dragging it onto an area card does.
    public func setArea(_ project: Project, to area: Area?) -> Undo {
        let saved = update(project) { $0.area = area }
        return Undo("\(project.title) · moved to \(area?.name ?? AreaGroup.noAreaName)", revert: saved.revert)
    }

    /// Moves one area to sit just before another (or last, with nil), as dragging an area card does.
    public func moveArea(_ area: Area, before target: Area?) -> Undo {
        var order = Queries(context).areas().filter { $0.id != area.id }
        let at = target.flatMap { t in order.firstIndex { $0.id == t.id } } ?? order.count
        order.insert(area, at: at)
        let before = order.map { ($0, $0.sortOrder) }
        for (i, a) in order.enumerated() { a.sortOrder = Double(i + 1) }
        try? context.save()
        return Undo("\(area.name) · moved") { [self] in
            for (a, o) in before { a.sortOrder = o }
            try? self.context.save()
        }
    }
}

// MARK: - The habit check (build 13, spec 1.10 and 1.6)

/// What a habit's circle is on one day, the same on every page: one rule for when it is a circle
/// you can press and what pressing it does. Derived each time from the logs, never stored.
public enum HabitMark: Equatable, Sendable {
    /// A circle to press: `progress` is how far the ring is filled (0 to 1).
    case open(progress: Double)
    /// Met that day. Pressing a check takes it back; pressing an amount adds one more step.
    case done
    /// Not due that day (a habit set for some weekdays): no circle, a flat dash, and "next Fri".
    case rest(next: LocalDay?)
    /// A day still to come: flat, nothing to press yet.
    case future
    /// Apple Health fills it: a ring that shows the day, never one she ticks. Pressing it opens the habit.
    case health(progress: Double, met: Bool)

    /// True when a tap logs something (the circle is a toggle).
    public var logs: Bool {
        switch self { case .open, .done: return true; default: return false }
    }

    /// True when it is drawn as a circle at all (rest days and days to come are flat).
    public var isCircle: Bool {
        switch self { case .rest, .future: return false; default: return true }
    }
}

extension Queries {
    /// The habit's circle on `day`. `today` decides what's still to come.
    public func mark(of habit: Habit, on day: LocalDay, today: LocalDay, weekStart: Weekday = .monday) -> HabitMark {
        if day > today { return .future }
        let rhythm = habit.rhythm
        if !rhythm.isScheduled(on: day) {
            let next = (1...7).map { day.adding(days: $0) }.first { rhythm.isScheduled(on: $0) }
            return .rest(next: next)
        }
        let met = isMet(habit, on: day)
        let progress: Double = {
            if met { return 1 }
            if day == today { return stats(for: habit, today: today, weekStart: weekStart).progress }
            if case .timesPerWeek = rhythm { return 0 }
            return min(1, (habit.valuesByDay[day] ?? 0) / max(1, rhythm.dailyGoal))
        }()
        if habit.source == .health { return .health(progress: progress, met: met) }
        return met ? .done : .open(progress: progress)
    }

    /// When the day's last log was made: "done at 7:07 PM" under a ticked habit. Nil when nothing
    /// was logged that day.
    public func doneAt(_ habit: Habit, on day: LocalDay) -> Date? {
        (habit.logs ?? []).filter { $0.dayISO == day.iso && $0.deletedAt == nil }.map(\.createdAt).max()
    }

    /// The day's total for an amount habit (or 1 / 0 for a check).
    public func total(of habit: Habit, on day: LocalDay) -> Double {
        habit.valuesByDay[day] ?? 0
    }
}

/// The words a habit tap shows in its toast, the same on every page: "Read · done", "Read · not
/// done", "Water · +4 glasses", and for another day "Read · logged for Mon".
public enum HabitTapWords {
    /// "Mon" within the week before `today`, else "Dec 12"; "" for today.
    public static func dayWord(_ day: LocalDay, today: LocalDay) -> String {
        if day == today { return "" }
        let back = day.days(until: today)
        return back > 0 && back < 7 ? day.weekday.short : Labels.monthDay(day)
    }

    /// - Parameters:
    ///   - done: the check is now met (ignored for an amount).
    ///   - added: the amount just added, with its unit ("+4 glasses"); nil for a check.
    public static func message(title: String, done: Bool, added: String? = nil, day: LocalDay, today: LocalDay) -> String {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let when = dayWord(day, today: today)
        if let added {
            return "\(name) · \(added)\(when.isEmpty ? "" : " for \(when)")"
        }
        if when.isEmpty { return "\(name) · \(done ? "done" : "not done")" }
        return "\(name) · \(done ? "logged" : "not done") for \(when)"
    }

    /// "+4 glasses" for a step of 4 with the unit "glasses".
    public static func added(_ amount: Double, unit: String?) -> String {
        "+\(number(amount)) \(unit ?? "")".trimmingCharacters(in: .whitespaces)
    }

    /// 10,000 or 2.5: whole numbers grouped as everywhere else in Mira.
    public static func number(_ v: Double) -> String {
        v.rounded() == v && abs(v) < 1e12 ? Int(v).formatted() : Labels.number(v)
    }

    /// "Water · 6 glasses for Mon", after the day's total was set.
    public static func total(title: String, total: Double, unit: String?, day: LocalDay, today: LocalDay) -> String {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let when = dayWord(day, today: today)
        let amount = "\(number(total)) \(unit ?? "")".trimmingCharacters(in: .whitespaces)
        return "\(name) · \(amount) \(when.isEmpty ? "today" : "for \(when)")"
    }
}
