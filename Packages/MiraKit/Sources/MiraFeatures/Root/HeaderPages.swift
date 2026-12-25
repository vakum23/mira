import MiraCore
import MiraDesign

/// Every section page's header as a value (build 10): what its one control is, if any. The pages
/// build their controls from these lists, so what is checked here is what is drawn.
enum HeaderPage: CaseIterable {
    case projects, areas, habits, anytime, notebook, notes, collections, people

    var control: HeaderControl {
        switch self {
        case .projects: return .segment(Self.projectFilters.map(\.1), counted: true)
        case .areas, .collections, .people: return .none
        case .habits: return .segment(Self.habitFilters.map(\.1), counted: false)
        case .anytime: return .segment(AnytimeList.Sort.allCases.map(\.rawValue), counted: false)
        // The field alone: the pencil beside it was a second black button next to the floating +
        // (build 14, 5.47). A page's row opens it; + starts a new one.
        case .notebook: return .search(button: nil)
        case .notes: return .segment(Self.notesOrders.map(\.1), counted: false)
        }
    }

    /// The tab words the page sits under, on a phone and on iPad and Mac.
    func tabs(compact: Bool) -> [String] {
        switch self {
        case .projects, .areas, .habits, .anytime:
            // The same four on every device (build 11): Areas replaced iPad's Focus | Areas switch.
            return VisionView.tabs.map(\.1)
        case .notebook, .notes, .collections, .people:
            return ["Notebook", "Notes", "Collections", "People"]
        }
    }

    /// All, then each status.
    static let projectFilters: [(ProjectStatus?, String)] = [(nil, "All")] + ProjectStatus.allCases.map { ($0, $0.label) }
    /// "All | Routines": the first shows habits and routines together, so "Habits" said less than
    /// it showed (build 14 review, Z).
    static let habitFilters: [(HabitsList.PhoneFilter, String)] = [(.all, "All"), (.routines, "Routines")]
    static let notesOrders: [(Bool, String)] = [(true, "By topic"), (false, "By date")]
}
