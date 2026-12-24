import SwiftUI
import MiraCore
import MiraDesign

/// What the one + adds (build 10, astrid on Dec 21): the page says where it is (`AddSpot`), this
/// map says what that means, and the shell draws the button (`FloatingAdd`; on the Mac, the title
/// bar's Add) and opens the form. One page, one +: nothing else on a page adds the same thing.
public enum AddTarget: Equatable, Sendable {
    /// EventForm on a day.
    case event(LocalDay)
    /// The add sheet as a task: on a day (Today's To do), or in a project (inside one).
    case task(day: LocalDay?, project: UUID?)
    case habit, routine
    /// New project, in an area when the + is on the area's page.
    case project(area: String?)
    case area
    /// Anytime: the add sheet with no day.
    case anytime
    /// Library's Notebook and Notes: a new page or note, as their buttons did.
    case page, note
    case collection, item
    /// People; on a person, a task about them, or on their Notes, a note.
    case person, personTask, personNote
    /// Library › Collections: a list (build 13; held, the + offers a collection too).
    case list
    /// An open list: the cursor to its next line.
    case line
    /// Add anything: say it, snap it or write it (`AddAnythingSheet`).
    case anything

    /// What the + says to VoiceOver, and the Mac's Add button: "New project", "New event".
    public var label: String {
        switch self {
        case .event: return "New event"
        case .task, .anytime, .personTask: return "New task"
        case .habit: return "New habit"
        case .routine: return "New routine"
        case .project: return "New project"
        case .area: return "New area"
        case .page: return "New page"
        case .note, .personNote: return "New note"
        case .collection: return "New collection"
        case .item: return "New item"
        case .person: return "New person"
        case .list: return "New list"
        case .line: return "New line"
        case .anything: return "Add anything"
        }
    }

    /// The shell opens these itself; the rest need the page's own state (its sheet, its card).
    public var shellOpens: Bool {
        switch self {
        case .event, .task, .habit, .project, .area, .anytime, .anything: return true
        case .routine, .page, .note, .collection, .item, .person, .personTask, .personNote, .list, .line: return false
        }
    }

    /// The page → + map. A spot that doesn't belong to the place is ignored. Nil: no + at all,
    /// on Ask (its own field is there), the notebook (the pencil is the way in), an open note or
    /// page, Search and Settings.
    public static func `for`(place: Place, spot: AddSpot?) -> AddTarget? {
        if spot == .hidden { return nil }
        switch place {
        case .notebook, .ask, .search, .settings: return nil
        case .inbox: return .anything
        case .today:
            switch spot {
            case .today(.day, let d)?: return .event(d)
            case .today(.todo, let d)?: return .task(day: d, project: nil)
            case .today(.habits, _)?: return .habit
            default: return .anything
            }
        case .calendar:
            switch spot {
            case .calendar(let d)?: return .event(d)
            default: return .anything
            }
        case .vision:
            switch spot {
            case .vision(.projects)?: return .project(area: nil)
            case .vision(.areas)?: return .area
            case .vision(.habits)?: return .habit
            case .vision(.routines)?: return .routine
            case .vision(.anytime)?: return .anytime
            case .project(let id)?: return .task(day: nil, project: id)
            case .area(let a)?: return .project(area: a)
            default: return .anything
            }
        case .library:
            switch spot {
            case .notebook?: return .page
            case .notes?: return .note
            case .collections?: return .list
            case .list?: return .line
            case .collection?: return .item
            case .people?: return .person
            case .person?: return .personTask
            case .personNotes?: return .personNote
            default: return .anything
            }
        }
    }

    /// The Mac's Add and ⌘N: the page's own, with "New page" on the Notebook (build 14, 5.85: it
    /// said "Add anything"); else Add anything. Inbox keeps Add anything.
    public static func mac(place: Place, spot: AddSpot?) -> AddTarget {
        if place == .notebook { return .page }
        return self.for(place: place, spot: spot) ?? .anything
    }

    /// What the held + offers first on this page, before everything there is to add: on
    /// Collections, where the + makes a list, a list and a collection (build 13).
    public var heldFirst: [AddTarget] {
        self == .list ? [.list, .collection] : []
    }

    /// Calendar's Week and Year: today when it's in view, else the first day shown.
    public static func day(today: LocalDay, shown: ClosedRange<LocalDay>) -> LocalDay {
        shown.contains(today) ? today : shown.lowerBound
    }
}

/// Where on its page she is, as the page reports it to the shell: only the facts the map reads.
public enum AddSpot: Equatable, Sendable {
    public enum TodayTab: Equatable, Sendable { case day, todo, habits }
    public enum VisionTab: Equatable, Sendable { case projects, areas, habits, routines, anytime }
    /// Today, on its Day, To do or Habits (the iPhone's tabs; elsewhere Today is all Day).
    case today(TodayTab, LocalDay)
    /// Calendar, and the day a new event goes on.
    case calendar(LocalDay)
    /// An open list in Library › Collections.
    case list
    /// A Vision list: Projects, Areas, Habits (or the iPhone's Routines filter), Anytime.
    case vision(VisionTab)
    /// Inside a project; inside an area (its id, nil for "No area").
    case project(UUID), area(String?)
    /// Library's tabs, and a collection or a person open (on their Notes tab).
    case notebook, notes, collections, collection, people, person, personNotes
    /// An open note or notebook page: no +.
    case hidden
    /// A page with no form of its own (a habit's page): Add anything.
    case other
}

/// The press-and-hold menu on the + (its VoiceOver actions too, and right-click on the Mac's Add):
/// everything there is to add, whatever the page. "Say or write anything" keeps Add anything,
/// with voice and photo, one hold away everywhere.
public enum AddMenuItem: String, CaseIterable, Sendable {
    case anything, note, habit, project, task, event

    public var label: String {
        switch self {
        case .anything: return "Say or write anything"
        case .note: return "Note"
        case .habit: return "Habit"
        case .project: return "Project"
        case .task: return "Task"
        case .event: return "Event"
        }
    }
}

/// A page's offer: where it is, and what to do when the + is tapped there for something only
/// the page can open. Equal by spot, so the shell hears again only when the page moves.
struct AddOffer: Equatable, Sendable {
    let spot: AddSpot
    let act: @MainActor @Sendable (AddTarget) -> Void
    static func == (a: AddOffer, b: AddOffer) -> Bool { a.spot == b.spot }
}

/// The innermost page's offer wins: a page sets it only where nothing inside it has.
struct AddOfferKey: PreferenceKey {
    static var defaultValue: AddOffer? { nil }
    static func reduce(value: inout AddOffer?, nextValue: () -> AddOffer?) { value = value ?? nextValue() }
}

/// Room a page keeps clear under the + (Calendar's floating Anytime tray).
struct AddLiftKey: PreferenceKey {
    static var defaultValue: CGFloat { 0 }
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension View {
    /// Tells the shell's + where this page is, and how to add what only the page can. A page
    /// inside this one that says where it is is the one heard. Nil says nothing, keeping the
    /// view's structure the same either way.
    func offersAdd(_ spot: AddSpot?, act: @escaping @MainActor @Sendable (AddTarget) -> Void = { _ in }) -> some View {
        transformPreference(AddOfferKey.self) { v in
            if v == nil, let spot { v = AddOffer(spot: spot, act: act) }
        }
    }
}

/// What the shell opens for the + itself, one sheet at a time. Each opening is its own sheet, so
/// switching Today's event form to a task (and back) shows the other form.
enum AddSheetTarget: Identifiable {
    case event(EventDraft, taskSwitch: Bool)
    case anything(kind: AddAnythingSheet.AddKind? = nil, day: LocalDay? = nil, project: UUID? = nil,
                  anytime: Bool = false, text: String = "", eventSwitch: Bool = false)
    case habit, area
    case project(area: String?)

    var id: String {
        switch self {
        case .event(let d, _): return "event-\(d.startDay.iso)-\(d.title)"
        case .anything(let k, let day, let p, let a, let t, _):
            return "anything-\(k?.rawValue ?? "")-\(day?.iso ?? "")-\(p?.uuidString ?? "")-\(a)-\(t)"
        case .habit: return "habit"
        case .area: return "area"
        case .project(let a): return "project-\(a ?? "")"
        }
    }
}
