import Foundation
import SwiftData
import MiraCore
import MiraModel

extension Queries {
    /// Her lists, in Library › Collections, in her order.
    public func masterLists() -> [MasterList] {
        (try? context.fetch(FetchDescriptor<MasterList>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.sortOrder)]))) ?? []
    }

    /// How many of a list's lines are ticked, out of all of them ("4 of 9 done").
    public func linesLeft(in list: MasterList) -> ListLeft {
        let ticks = list.ticks
        return ListLeft(left: ticks.filter { !$0 }.count, total: ticks.count)
    }

    /// A list by its id, if it isn't deleted.
    public func masterList(id: UUID) -> MasterList? {
        try? context.fetch(FetchDescriptor<MasterList>(predicate: #Predicate { $0.id == id && $0.deletedAt == nil })).first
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

/// What a list says under its name, counting what's done as projects do (build 14, 5.31):
/// "1 of 12 done", "12 lines" with nothing ticked yet, "All done", and nothing for a list with no
/// lines. The list's page, its Collections row and VoiceOver all say these words.
public struct ListLeft: Equatable, Sendable {
    public var left: Int
    public var total: Int
    public init(left: Int, total: Int) { self.left = left; self.total = total }

    /// Lines ticked.
    public var done: Int { total - left }

    public var words: String {
        if total == 0 { return "" }
        if left == 0 { return "All done" }
        if done == 0 { return total == 1 ? "1 line" : "\(total) lines" }
        return "\(done) of \(total) done"
    }
}

extension Commands {
    private func commit() { try? context.save() }

    // MARK: Master lists

    public func addList(_ title: String) throws -> (MasterList, Undo) {
        let list = try makeList(title)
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
        return Undo(DeletedToast.words(list.title)) { [self] in
            list.deletedAt = nil
            self.commit()
        }
    }

    /// Puts back a list's lines and ticks as they were, for an Undo.
    private func restore(_ list: MasterList, _ was: (lines: [String], ticks: [Bool])) {
        list.lines = was.lines
        list.lineDone = was.ticks
        commit()
    }

    private func snapshot(_ list: MasterList) -> (lines: [String], ticks: [Bool]) { (list.lines, list.lineDone) }

    public func addLine(_ text: String, to list: MasterList) throws -> Undo {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        let was = snapshot(list)
        let ticks = list.ticks
        list.lines.append(t)
        list.lineDone = ticks + [false]
        commit()
        return Undo("Added") { [self] in self.restore(list, was) }
    }

    /// New words for a line; its tick stays.
    public func editLine(at index: Int, of list: MasterList, to text: String) throws -> Undo {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw DomainError.emptyTitle }
        guard list.lines.indices.contains(index) else { throw DomainError.notFound }
        let was = snapshot(list)
        let ticks = list.ticks
        list.lines[index] = t
        list.lineDone = ticks
        commit()
        return Undo("Saved") { [self] in self.restore(list, was) }
    }

    public func deleteLine(at index: Int, of list: MasterList) throws -> Undo {
        guard list.lines.indices.contains(index) else { throw DomainError.notFound }
        let was = snapshot(list)
        var ticks = list.ticks
        list.lines.remove(at: index)
        ticks.remove(at: index)
        list.lineDone = ticks
        commit()
        return Undo("Line removed") { [self] in self.restore(list, was) }
    }

    /// Ticks a line, or unticks a ticked one. It stays where it is.
    public func toggleLine(at index: Int, of list: MasterList) throws -> Undo {
        guard list.lines.indices.contains(index) else { throw DomainError.notFound }
        let was = snapshot(list)
        var ticks = list.ticks
        ticks[index].toggle()
        list.lineDone = ticks
        commit()
        let words = list.lines[index].trimmingCharacters(in: .whitespacesAndNewlines)
        return Undo("\(words) · \(ticks[index] ? "done" : "not done")") { [self] in self.restore(list, was) }
    }

    /// Takes every ticked line off the list, as a shopping list after the shop.
    public func clearTicked(of list: MasterList) -> Undo {
        let was = snapshot(list)
        let ticks = list.ticks
        let n = ticks.filter { $0 }.count
        guard n > 0 else { return Undo("Nothing ticked") {} }
        list.lines = zip(list.lines, ticks).filter { !$0.1 }.map(\.0)
        list.lineDone = Array(repeating: false, count: list.lines.count)
        commit()
        return Undo(n == 1 ? "1 ticked line cleared" : "\(n) ticked lines cleared") { [self] in self.restore(list, was) }
    }

    /// Unticks every line, keeping them all, as a packing list to use again.
    public func untickAll(of list: MasterList) -> Undo {
        let was = snapshot(list)
        guard list.ticks.contains(true) else { return Undo("Nothing ticked") {} }
        list.lineDone = Array(repeating: false, count: list.lines.count)
        commit()
        return Undo("All unticked") { [self] in self.restore(list, was) }
    }

    /// A line of a list, by its place in the list; its tick goes with it.
    public func moveLine(of list: MasterList, from: Int, before: Int?) -> Undo {
        guard list.lines.indices.contains(from) else { return Undo("") {} }
        let was = snapshot(list)
        var lines = list.lines, ticks = list.ticks
        let line = lines.remove(at: from), tick = ticks.remove(at: from)
        let at = min(max(0, before.map { $0 > from ? $0 - 1 : $0 } ?? lines.count), lines.count)
        lines.insert(line, at: at)
        ticks.insert(tick, at: at)
        list.lines = lines
        list.lineDone = ticks
        commit()
        return Undo("\(list.title) · line moved") { [self] in self.restore(list, was) }
    }

    /// "Make it a task": a new Anytime task with the line's words. The line stays on the list,
    /// with its tick, and the toast says where the task went (build 14, 5.25).
    public func makeTask(fromLineAt index: Int, of list: MasterList) throws -> (Entry, Undo) {
        guard list.lines.indices.contains(index) else { throw DomainError.notFound }
        let line = list.lines[index]
        let (task, undo) = try add(EntryDraft(title: line, isAnytime: true))
        return (task, Undo(Self.taskMadeWords, revert: undo.revert))
    }

    /// The toast after "Make it a task".
    public static let taskMadeWords = "Task made, in Anytime"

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
