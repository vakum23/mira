import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraParse

// How Vision's long lists fold (astrid, Dec 21: 244 Anytime things in one list, areas that listed
// every project). Every count and order is made here, so a header and its rows can't disagree.

/// Anytime's things under one project, or under none.
public struct AnytimeGroup: Identifiable {
    public static let looseID = "none"
    public let id: String
    public let title: String
    public let project: Project?
    public let entries: [Entry]
}

/// Habits under one heading: a routine, "Due today" or "Other days".
public struct HabitGroup: Identifiable {
    public let id: String
    public let title: String
    public let habits: [Habit]
    /// The routine these belong to, for "Log the whole routine".
    public var routine: Routine? = nil
}

/// What an area's card says under its name.
public enum AreaCount {
    /// "3 projects · 12 open tasks", finished projects left out. A part that is zero is left out; an
    /// area with nothing says so.
    public static func line(projects: Int, open: Int) -> String {
        var parts: [String] = []
        if projects > 0 { parts.append("\(projects) \(projects == 1 ? "project" : "projects")") }
        if open > 0 { parts.append("\(open) open \(open == 1 ? "task" : "tasks")") }
        return parts.isEmpty ? "No projects yet" : parts.joined(separator: " · ")
    }
}

extension Queries {
    /// Anytime things whose title or project has these words, capitals and accents ignored. No
    /// words gives them all.
    public func matching(_ entries: [Entry], _ text: String) -> [Entry] {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return entries }
        return entries.filter { e in
            e.title.localizedStandardContains(q) || (liveProject(of: e)?.title.localizedStandardContains(q) ?? false)
        }
    }

    /// Anytime's things by project, "No project" last, each keeping the order it came in. Projects
    /// go by name, or, in Mira's order, by where their first thing comes.
    public func anytimeGroups(_ entries: [Entry], byName: Bool) -> [AnytimeGroup] {
        var order: [UUID] = []
        var byProject: [UUID: (project: Project, entries: [Entry])] = [:]
        var loose: [Entry] = []
        for e in entries {
            guard let p = liveProject(of: e) else { loose.append(e); continue }
            if byProject[p.id] == nil { order.append(p.id) }
            byProject[p.id, default: (p, [])].entries.append(e)
        }
        var out = order.compactMap { id in
            byProject[id].map { AnytimeGroup(id: id.uuidString, title: $0.project.title, project: $0.project, entries: $0.entries) }
        }
        if byName {
            out.sort { $0.title.withoutLeadingEmoji.localizedStandardCompare($1.title.withoutLeadingEmoji) == .orderedAscending }
        }
        if !loose.isEmpty { out.append(AnytimeGroup(id: AnytimeGroup.looseID, title: "No project", project: nil, entries: loose)) }
        return out
    }

    /// Anytime things she wrote "this week" about, made this week (build 14, 5.8): the line or
    /// the title says it, so the list keeps the promise the welcome made. Once the week is over
    /// they sit with the rest. Read from her words each time, never stored.
    public func anytimeThisWeek(_ entries: [Entry], today: LocalDay, weekStart: Weekday) -> [Entry] {
        let start = today.startOfWeek(weekStart)
        return entries.filter { e in
            guard e.isAnytime, e.day == nil else { return false }
            let made = LocalDay(e.createdAt)
            guard made >= start, made <= today else { return false }
            return RuleParser.saysThisWeek(e.sourceLine?.text ?? e.title)
        }
    }

    private func liveProject(of e: Entry) -> Project? {
        guard let p = e.project, p.deletedAt == nil else { return nil }
        return p
    }

    /// The open tasks in each area group, by the group's id: tasks of its projects, and tasks filed
    /// straight under it. A finished project's leftovers don't count.
    public func openTasks(in groups: [AreaGroup]) -> [String: Int] {
        let open = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate {
            $0.deletedAt == nil && $0.kindRaw == "task" && $0.stateRaw == "filed" && $0.statusRaw == "open"
        }))) ?? []
        var groupOf: [UUID: String] = [:]
        for g in groups {
            for a in g.areas { groupOf[a.id] = g.id }
            for p in g.projects where p.status != .done { groupOf[p.id] = g.id }
        }
        var out: [String: Int] = [:]
        for e in open {
            // Its project says where it belongs; its own area only when it has no project.
            let id = liveProject(of: e).map { groupOf[$0.id] } ?? e.area.flatMap { groupOf[$0.id] }
            if let id { out[id, default: 0] += 1 }
        }
        return out
    }

    /// Each area's colour slot, its own for good (QA Q2).
    public func areaTones() -> [UUID: Int] {
        // Every area there is, archived and in Trash too: one leaving moves no one's colour.
        let all = ((try? context.fetch(FetchDescriptor<Area>())) ?? []).map(\.id).sorted { $0.uuidString < $1.uuidString }
        return StableTones.assign(all, count: AreaToneCount.count)
    }

    /// How a long list of habits folds: each routine's, then the ones due on `day`, then the rest.
    /// Nil for a dozen or fewer, which read best as one list.
    public func habitGroups(_ habits: [Habit], on day: LocalDay, over limit: Int = 12) -> [HabitGroup]? {
        guard habits.count > limit else { return nil }
        let routines = routines()
        let live = Set(routines.map(\.id))
        let due = Set(habitsDue(on: day).map(\.id))
        func routine(of h: Habit) -> UUID? {
            if let r = h.routine, live.contains(r.id) { return r.id }
            return routines.first { $0.steps.contains { $0.habitID == h.id } }?.id
        }
        let home = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, routine(of: $0)) })
        var out = routines.map { r in
            HabitGroup(id: r.id.uuidString, title: r.title, habits: habits.filter { home[$0.id] == .some(r.id) }, routine: r)
        }
        let rest = habits.filter { home[$0.id] == .some(nil) }
        out.append(HabitGroup(id: "due", title: "Due today", habits: rest.filter { due.contains($0.id) }))
        out.append(HabitGroup(id: "other", title: "Other days", habits: rest.filter { !due.contains($0.id) }))
        return out.filter { !$0.habits.isEmpty }
    }

    /// The tag more than half of a collection has ("finished"): its grid leaves it out, so a tag on
    /// a cover means something. Nil in a small collection, where every tag shows.
    public func usualTag(in collection: LibraryCollection) -> String? {
        let n = (collection.items ?? []).filter { $0.deletedAt == nil }.count
        guard n > 3, let top = tagCounts(in: collection).max(by: { ($0.value, $1.key) < ($1.value, $0.key) }) else { return nil }
        return top.value * 2 > n ? top.key : nil
    }
}

/// How many area colours there are (`AreaTone` in Vision).
public enum AreaToneCount { public static let count = 8 }
