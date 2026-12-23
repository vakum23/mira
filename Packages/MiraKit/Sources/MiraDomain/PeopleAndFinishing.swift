import Foundation
import SwiftData
import MiraCore
import MiraModel

// UX review, Dec 21: a person's page left out the "Check in with …" task that was there for them
// (B3) and couldn't say when she last checked in (P16); finishing a project was hidden (W10).

/// When she last checked in with someone, and when the next one is due.
public struct CheckInPace: Equatable, Sendable {
    public var last: LocalDay?
    public var next: LocalDay?
}

extension Queries {
    /// Every task about a person, newest first: the ones tagged with them, and the ones that name
    /// them ("Check in with zoya").
    public func tasks(about person: Person) -> [Entry] {
        let tasks = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate {
            $0.deletedAt == nil && $0.kindRaw == "task" && $0.stateRaw == "filed"
        }))) ?? []
        let tagged = Set((person.entries ?? []).map(\.id))
        return tasks.filter { tagged.contains($0.id) || NameMatch.mentions($0.title, name: person.name) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    /// The last day a check-in with them was done, and the next one, from how often she wants to
    /// (her note on them). Nothing is stored: done check-in tasks are the record.
    public func checkInPace(with person: Person, today: LocalDay) -> CheckInPace {
        var last: LocalDay?
        for e in tasks(about: person) where CheckInTitle.isCheckIn(e.title) {
            let days: [LocalDay] = e.isRepeating
                ? (e.occurrences ?? []).filter { $0.status == .done }.compactMap(\.day)
                : (e.isDone ? [e.day ?? e.doneAt.map { LocalDay($0) }].compactMap { $0 } : [])
            for d in days where d <= today && (last.map { d > $0 } ?? true) { last = d }
        }
        guard let every = PersonAbout(person.about).checkInDays else { return CheckInPace(last: last, next: nil) }
        return CheckInPace(last: last, next: last.map { $0.adding(days: every) } ?? today)
    }
}

extension Commands {
    /// Ties a "Check in with zoya" task to zoya, when it names one person she has.
    func linkCheckIn(_ entry: Entry) {
        guard entry.kind == .task, (entry.people ?? []).isEmpty, CheckInTitle.isCheckIn(entry.title) else { return }
        let people = Queries(context).people()
        guard let name = CheckInTitle.person(in: entry.title, among: people.map(\.name)),
              let person = people.first(where: { $0.name == name }) else { return }
        entry.people = [person]
    }

    /// "I checked in": ticks the check-in with them due today, or notes one as done today.
    public func checkedIn(with person: Person, on day: LocalDay) throws -> Undo {
        let due = Queries(context).items(on: day).first { item in
            item.kind == .task && !item.isDone && CheckInTitle.isCheckIn(item.title)
                && ((item.entry.people ?? []).contains { $0 === person } || NameMatch.mentions(item.title, name: person.name))
        }
        let name = person.name.withoutLeadingEmoji
        if let due {
            let undo = toggleDone(due.entry, on: day)
            return Undo("Checked in with \(name)", revert: undo.revert)
        }
        let entry = try makeEntry(EntryDraft(kind: .task, title: "Check in with \(name)", day: day, people: [person]))
        entry.status = .done
        entry.doneAt = Date()
        try? context.save()
        return Undo("Checked in with \(name)") { [self] in
            context.delete(entry)
            try? context.save()
        }
    }

    /// Finishes a project. `deleteOpen`: its open tasks go to Trash too ("Delete them too");
    /// otherwise they stay open where they are ("Keep them"). Build 13, 1.5: no more "let go".
    public func finish(_ project: Project, deleteOpen: Bool) -> Undo {
        let before = (project.status, project.finishedAt)
        let open = deleteOpen ? Queries(context).tasks(of: project).filter { $0.status == .open } : []
        let now = Date()
        project.status = .done
        project.finishedAt = now
        for e in open { e.deletedAt = now }
        try? context.save()
        // Says where the open tasks went (recheck N8).
        return Undo(FinishWordsProject.toast(project.title.withoutDoneMark, deleted: open.count)) { [self] in
            project.status = before.0
            project.finishedAt = before.1
            for e in open { e.deletedAt = nil }
            try? context.save()
        }
    }
}

extension Commands {
    /// Puts a task let go before build 13 back as open, from Trash's "Let go earlier" list or a
    /// project's fold.
    public func bringBack(_ entry: Entry) -> Undo {
        let was = entry.status
        entry.status = .open
        try? context.save()
        return Undo("Put back \(entry.title.withoutDoneMark)") { [self] in
            entry.status = was
            try? context.save()
        }
    }
}

extension Queries {
    /// What's still open in a project, for "Finish project": milestones not reached, tasks not done.
    public func stillOpen(in project: Project) -> (milestones: Int, tasks: Int) {
        (project.orderedMilestones.filter { !isReached($0) }.count, tasks(of: project).filter { $0.status == .open }.count)
    }
}

/// "2 milestones and 5 tasks are still open."
public enum FinishWordsProject {
    public static func stillOpen(milestones: Int, tasks: Int) -> String? {
        var parts: [String] = []
        if milestones > 0 { parts.append("\(milestones) \(milestones == 1 ? "milestone" : "milestones")") }
        if tasks > 0 { parts.append("\(tasks) \(tasks == 1 ? "task" : "tasks")") }
        guard !parts.isEmpty else { return nil }
        return "\(parts.joined(separator: " and ")) \(milestones + tasks == 1 ? "is" : "are") still open."
    }

    /// The finish sheet's message: what's open, and where the tasks go for each choice (recheck N8).
    public static func sheet(milestones: Int, tasks: Int) -> String? {
        guard let open = stillOpen(milestones: milestones, tasks: tasks) else { return nil }
        guard tasks > 0 else { return open }
        let them = tasks == 1 ? "it" : "them", they = tasks == 1 ? "it goes" : "they go"
        return open + " Delete \(them) too and \(they) to Trash. "
            + "Keep \(them) and \(tasks == 1 ? "it stays" : "they stay") where \(tasks == 1 ? "it is" : "they are"), on \(tasks == 1 ? "its day" : "their days") or in Anytime."
    }

    /// "Finished garden", or "Finished garden · 3 tasks in Trash".
    public static func toast(_ title: String, deleted n: Int) -> String {
        n == 0 ? "Finished \(title)" : "Finished \(title) · \(n) \(n == 1 ? "task" : "tasks") in Trash"
    }

    /// The finish sheet's two answers when tasks are open (build 13, 1.5).
    public static let deleteThemToo = "Delete them too"
    public static let keepThem = "Keep them"
}

extension Commands {
    /// Ticks every step of a routine not done on `day`, habits with them, as one Undo.
    public func logRoutine(_ routine: Routine, on day: LocalDay) -> Undo {
        let done = Set(Queries(context).dayRecord(on: day)?.doneStepIDs ?? [])
        let undos = routine.steps.filter { !done.contains($0.id.uuidString) }.map { toggleStep($0, on: day) }
        return Undo("\(routine.title) logged") {
            for u in undos.reversed() { try u.revert() }
        }
    }
}
