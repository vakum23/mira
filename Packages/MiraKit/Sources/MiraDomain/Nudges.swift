import Foundation
import SwiftData
import MiraCore
import MiraModel

/// What the nudge planner needs from the store, as plain values.
public struct NudgeInputs: Sendable {
    public var timed: [TimedItem]
    public var projects: [PacedProject]
    public var anytime: [ResurfaceCandidate]
}

extension Queries {
    /// Timed items for the planner's horizon, projects with deadlines, and Anytime items.
    public func nudgeInputs(today: LocalDay) -> NudgeInputs {
        var timed: [TimedItem] = []
        for offset in 0..<NudgePlanner.horizonDays {
            let day = today.adding(days: offset)
            for item in items(on: day) {
                guard let start = item.startMinute, item.kind != .note, item.status == .open else { continue }
                timed.append(TimedItem(id: item.entry.id.uuidString, title: item.title, day: day,
                                       startMinute: start, isEvent: item.kind == .event, isDone: item.isDone))
            }
        }
        let projects = self.projects().compactMap { p -> PacedProject? in
            guard p.status == .active, let due = p.deadline else { return nil }
            let progress = progress(of: p)
            return PacedProject(id: p.id.uuidString, title: p.title, startDay: LocalDay(p.createdAt), due: due,
                                done: progress.done, total: progress.total, nextStep: progress.nextStep)
        }
        let anytime = self.anytime().map {
            ResurfaceCandidate(id: $0.id.uuidString, title: $0.title, lastTouched: LocalDay($0.updatedAt))
        }
        return NudgeInputs(timed: timed, projects: projects, anytime: anytime)
    }

    /// Today and tomorrow, for "Start your day" and "Close out the day".
    public func ritualInputs(today: LocalDay) -> [DayRitual] {
        (0..<NudgePlanner.horizonDays).map { offset in
            let day = today.adding(days: offset)
            let record = dayRecord(on: day)
            let things = items(on: day).filter { $0.kind != .note && $0.status != .letGo }
            let tasks = things.filter { $0.kind == .task }
            let first = things.filter { !$0.isDone && $0.startMinute != nil }.min { ($0.startMinute ?? 0) < ($1.startMinute ?? 0) }
            return DayRitual(day: day, started: record?.startedAt != nil || record?.dismissedStart == true,
                             closed: record?.closedAt != nil, things: things.count,
                             firstTitle: first?.title, firstMinute: first?.startMinute,
                             done: tasks.filter(\.isDone).count, total: tasks.count)
        }
    }

    /// The entry a nudge is about, if it still exists.
    public func entry(id: String) -> Entry? {
        guard let uuid = UUID(uuidString: id) else { return nil }
        return try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.id == uuid && $0.deletedAt == nil })).first
    }

    public func project(id: String) -> Project? {
        guard let uuid = UUID(uuidString: id) else { return nil }
        return try? context.fetch(FetchDescriptor<Project>(predicate: #Predicate { $0.id == uuid && $0.deletedAt == nil })).first
    }
}
