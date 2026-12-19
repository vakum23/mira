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

    /// Device calendars Mira knows and that are off. A calendar Mira hasn't seen is off too, but
    /// isn't listed here: read `shownCalendarIDs()` to decide what shows.
    public func hiddenCalendarIDs() -> Set<String> {
        let links = (try? context.fetch(FetchDescriptor<CalendarLink>(predicate: #Predicate { $0.isShown == false }))) ?? []
        return Set(links.map(\.ekIdentifier))
    }

    /// Device calendars she switched on. Only these show anywhere in Mira (astrid, Dec 19).
    public func shownCalendarIDs() -> Set<String> {
        let links = (try? context.fetch(FetchDescriptor<CalendarLink>(predicate: #Predicate { $0.isShown == true }))) ?? []
        return Set(links.map(\.ekIdentifier))
    }

    /// How many of these device calendars are switched on ("N shown", "N calendars").
    public func shownCalendarCount(among ids: [String]) -> Int {
        let on = shownCalendarIDs()
        return Set(ids).filter(on.contains).count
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

    /// A device calendar as Mira sees it, to file a choice under.
    public struct SeenCalendar: Sendable, Equatable {
        public var id: String
        public var title: String
        public var account: String?
        public init(id: String, title: String, account: String? = nil) {
            self.id = id; self.title = title; self.account = account
        }
    }

    /// Every calendar Mira hasn't seen before is filed off (astrid, Dec 19: she picks which
    /// calendars come in, all start off), whichever button gave access: the welcome, Settings,
    /// the Calendar, iOS Settings, a calendar added later, or after Delete everything. One she
    /// chose on another device (same title and account; identifiers differ per device) keeps
    /// that choice. Right after the V6 upgrade, the calendars this device showed stay on, once.
    /// Calendars already known keep her choice. Run whenever Mira reads the device's calendars.
    /// `startOn` is for the sample day only, whose calendars show from the start.
    @discardableResult
    public func adoptCalendars(_ calendars: [SeenCalendar], startOn: Bool = false) -> Undo {
        let links = (try? context.fetch(FetchDescriptor<CalendarLink>())) ?? []
        let byID = Dictionary(links.map { ($0.ekIdentifier, $0) }, uniquingKeysWith: { a, _ in a })
        let upgraded = CalendarUpgrade.pending
        let keepOn = upgraded || startOn
        var added: [CalendarLink] = []
        var filled: [(CalendarLink, String?)] = []
        for c in calendars {
            if let known = byID[c.id] {
                if known.account == nil, let a = c.account, !a.isEmpty { filled.append((known, known.account)); known.account = a }
                continue
            }
            let elsewhere = links.first { $0.ekIdentifier != c.id && $0.title == c.title && ($0.account ?? "") == (c.account ?? "") }
            let link = CalendarLink(ekIdentifier: c.id, title: c.title, account: c.account,
                                    isShown: keepOn || (elsewhere?.isShown ?? false))
            context.insert(link)
            added.append(link)
        }
        if upgraded { CalendarUpgrade.done() }
        if !added.isEmpty || !filled.isEmpty { commit() }
        return Undo("Calendars off") { [self] in
            for link in added { self.context.delete(link) }
            for (link, account) in filled { link.account = account }
            self.commit()
        }
    }

    /// The welcome's first yes: the same rule as everywhere else.
    public func startCalendarsOff(_ calendars: [(id: String, title: String)]) -> Undo {
        adoptCalendars(calendars.map { SeenCalendar(id: $0.id, title: $0.title) })
    }

    /// Switches a device calendar on or off everywhere in Mira.
    public func setShown(_ shown: Bool, calendarID: String, title: String, account: String? = nil) -> Undo {
        let existing = try? context.fetch(FetchDescriptor<CalendarLink>(predicate: #Predicate { $0.ekIdentifier == calendarID })).first
        let link = existing ?? CalendarLink(ekIdentifier: calendarID, title: title, account: account)
        if existing == nil { context.insert(link) }
        let before = link.isShown
        link.isShown = shown
        link.isHidden = !shown
        commit()
        return Undo(shown ? "Calendar shown" : "Calendar hidden") { [self] in
            if existing == nil {
                self.context.delete(link)
            } else {
                link.isShown = before
                link.isHidden = !before
            }
            self.commit()
        }
    }

    /// Hides or shows a device calendar everywhere in Mira.
    public func setHidden(_ hidden: Bool, calendarID: String, title: String) -> Undo {
        setShown(!hidden, calendarID: calendarID, title: title)
    }
}
