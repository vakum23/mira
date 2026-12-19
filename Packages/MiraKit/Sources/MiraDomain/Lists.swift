import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Queries {
    /// Master lists on Year › Lists, in the user's order.
    public func masterLists() -> [MasterList] {
        (try? context.fetch(FetchDescriptor<MasterList>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
    }

    /// Device calendars the user has hidden in Mira.
    public func hiddenCalendarIDs() -> Set<String> {
        let links = (try? context.fetch(FetchDescriptor<CalendarLink>(predicate: #Predicate { $0.isHidden == true }))) ?? []
        return Set(links.map(\.ekIdentifier))
    }
}

extension Commands {
    private func commit() { try? context.save() }

    // MARK: Master lists

    public func addList(_ title: String) throws -> (MasterList, Undo) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let list = MasterList(title: t)
        list.sortOrder = (Queries(context).masterLists().map(\.sortOrder).max() ?? 0) + 1
        context.insert(list)
        commit()
        return (list, Undo("List added") { [self] in
            self.context.delete(list)
            self.commit()
        })
    }

    public func rename(_ list: MasterList, to title: String) throws -> Undo {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let before = list.title
        list.title = t
        commit()
        return Undo("Renamed") { [self] in
            list.title = before
            self.commit()
        }
    }

    public func delete(_ list: MasterList) -> Undo {
        list.deletedAt = Date()
        commit()
        return Undo("List deleted · in Trash") { [self] in
            list.deletedAt = nil
            self.commit()
        }
    }

    public func addLine(_ text: String, to list: MasterList) throws -> Undo {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let before = list.lines
        list.lines.append(t)
        commit()
        return Undo("Added") { [self] in
            list.lines = before
            self.commit()
        }
    }

    public func editLine(at index: Int, of list: MasterList, to text: String) throws -> Undo {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        guard list.lines.indices.contains(index) else { throw DomainError.notFound }
        let before = list.lines
        list.lines[index] = t
        commit()
        return Undo("Saved") { [self] in
            list.lines = before
            self.commit()
        }
    }

    public func deleteLine(at index: Int, of list: MasterList) throws -> Undo {
        guard list.lines.indices.contains(index) else { throw DomainError.notFound }
        let before = list.lines
        list.lines.remove(at: index)
        commit()
        return Undo("Line removed") { [self] in
            list.lines = before
            self.commit()
        }
    }

    /// Turns a list line into an Anytime task. The line stays on the list.
    public func sendToAnytime(lineAt index: Int, of list: MasterList) throws -> Undo {
        guard list.lines.indices.contains(index) else { throw DomainError.emptyTitle }
        let line = list.lines[index]
        let (_, undo) = try add(EntryDraft(title: line, isAnytime: true))
        return Undo("\(line) · sent to Anytime", revert: undo.revert)
    }

    // MARK: Calendars

    /// A first welcome brings no calendar until you switch it on (astrid, Dec 19): every calendar
    /// Mira hasn't seen before starts hidden. Ones you already chose keep your choice.
    public func startCalendarsOff(_ calendars: [(id: String, title: String)]) -> Undo {
        let known = Set(((try? context.fetch(FetchDescriptor<CalendarLink>())) ?? []).map(\.ekIdentifier))
        var added: [CalendarLink] = []
        for c in calendars where !known.contains(c.id) {
            let link = CalendarLink(ekIdentifier: c.id, title: c.title)
            link.isHidden = true
            context.insert(link)
            added.append(link)
        }
        commit()
        return Undo("Calendars off") { [self] in
            for link in added { self.context.delete(link) }
            self.commit()
        }
    }

    /// Hides or shows a device calendar everywhere in Mira.
    public func setHidden(_ hidden: Bool, calendarID: String, title: String) -> Undo {
        let existing = try? context.fetch(FetchDescriptor<CalendarLink>(predicate: #Predicate { $0.ekIdentifier == calendarID })).first
        let link = existing ?? CalendarLink(ekIdentifier: calendarID, title: title)
        if existing == nil { context.insert(link) }
        let before = link.isHidden
        link.isHidden = hidden
        commit()
        return Undo(hidden ? "Calendar hidden" : "Calendar shown") { [self] in
            link.isHidden = before
            self.commit()
        }
    }
}
