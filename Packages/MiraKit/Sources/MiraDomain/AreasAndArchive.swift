import Foundation
import SwiftData
import MiraCore
import MiraModel

// Managing areas and archived habits (questions 8 and 9, Dec 21). Areas that share a name show as
// one (`AreaGroup`), so every command here takes all the areas behind the one she sees.

public enum AreaError: Error, Equatable {
    /// Another area already has this name; renaming to it would quietly merge the two.
    case nameTaken
}

extension Project {
    /// Its area, unless that area is archived or deleted: then it shows under "No area" everywhere.
    public var liveArea: Area? {
        guard let a = area, a.archivedAt == nil, a.deletedAt == nil else { return nil }
        return a
    }
}

extension Queries {
    /// Archived areas, latest first, ones that share a name together.
    public func archivedAreas() -> [AreaGroup] {
        let all = ((try? context.fetch(FetchDescriptor<Area>(predicate: #Predicate { $0.deletedAt == nil && $0.archivedAt != nil }))) ?? [])
            .sorted { ($0.archivedAt ?? .distantPast) > ($1.archivedAt ?? .distantPast) }
        var names: [String] = []
        var byName: [String: [Area]] = [:]
        for a in all {
            let key = a.name.lowercased()
            if byName[key] == nil { names.append(key) }
            byName[key, default: []].append(a)
        }
        return names.compactMap { key in
            guard let group = byName[key], let first = group.first else { return nil }
            return AreaGroup(id: first.id.uuidString, name: first.name, areas: group, projects: [])
        }
    }

    /// Archived habits, latest first.
    public func archivedHabits() -> [Habit] {
        habits(includeArchived: true).filter { $0.archivedAt != nil }
            .sorted { ($0.archivedAt ?? .distantPast) > ($1.archivedAt ?? .distantPast) }
    }
}

extension Commands {
    private func commitAreas() { try? context.save() }

    // MARK: Areas

    /// Renames an area. An empty name, or one another area has, is refused.
    public func rename(_ areas: [Area], to name: String) throws -> Undo {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let ids = Set(areas.map(\.id))
        if Queries(context).areas().contains(where: { !ids.contains($0.id) && $0.name.lowercased() == t.lowercased() }) {
            throw AreaError.nameTaken
        }
        let before = areas.map { ($0, $0.name) }
        for a in areas { a.name = t }
        commitAreas()
        return Undo("Renamed to \(t)") { [self] in
            for (a, n) in before { a.name = n }
            commitAreas()
        }
    }

    /// Archives an area. Its projects keep it, so unarchiving puts them back; until then they
    /// show under "No area".
    public func archive(_ areas: [Area]) -> Undo { setArchived(areas, Date()) }

    public func unarchive(_ areas: [Area]) -> Undo { setArchived(areas, nil) }

    private func setArchived(_ areas: [Area], _ date: Date?) -> Undo {
        let before = areas.map { ($0, $0.archivedAt) }
        for a in areas { a.archivedAt = date }
        commitAreas()
        return Undo("\(areas.first?.name ?? "Area") · \(date == nil ? "unarchived" : "archived")") { [self] in
            for (a, d) in before { a.archivedAt = d }
            commitAreas()
        }
    }

    /// Deletes an area to Trash. Its projects and everything filed under it stay; they only lose
    /// the area. Undo puts them back, except ones she has given another area since.
    public func delete(_ areas: [Area]) -> Undo {
        let projects = areas.flatMap { a in (a.projects ?? []).map { ($0, a) } }
        let entries = areas.flatMap { a in (a.entries ?? []).map { ($0, a) } }
        let now = Date()
        for (p, _) in projects { p.area = nil }
        for (e, _) in entries { e.area = nil }
        for a in areas { a.deletedAt = now }
        commitAreas()
        return Undo(DeletedToast.words(areas.map(\.name).joined(separator: ", "))) { [self] in
            for a in areas { a.deletedAt = nil }
            for (p, a) in projects where p.area == nil { p.area = a }
            for (e, a) in entries where e.area == nil { e.area = a }
            commitAreas()
        }
    }

    // MARK: Habits

    /// Brings an archived habit back, with its history.
    public func unarchive(_ habit: Habit) -> Undo {
        let was = habit.archivedAt
        habit.archivedAt = nil
        commitAreas()
        return Undo("\(habit.title) · unarchived") { [self] in
            habit.archivedAt = was
            commitAreas()
        }
    }

    /// Deletes a habit to Trash. Its days stay with it, so Undo or Trash brings back its history.
    public func delete(_ habit: Habit) -> Undo {
        habit.deletedAt = Date()
        commitAreas()
        return Undo(DeletedToast.words(habit.title)) { [self] in
            habit.deletedAt = nil
            commitAreas()
        }
    }
}
