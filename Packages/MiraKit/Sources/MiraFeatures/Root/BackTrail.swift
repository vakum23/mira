import Foundation

/// Where the back link on Search, Inbox and Settings goes (final recheck F10): one link, naming
/// the place she actually came from, the notebook included. Opening a search result keeps the
/// way back to Search, and coming back to Search from a result still names where Search was
/// opened from, not the result.
public struct BackTrail: Equatable, Sendable {
    /// The places behind the one she's on, oldest first. Only tools (Search, Inbox, Settings)
    /// have somewhere to go back to.
    public private(set) var trail: [Place] = []
    /// She opened a search result: the page shows "‹ Search" instead.
    public private(set) var fromSearch = false

    public init() {}

    /// The place the back link names.
    public var previous: Place { trail.last ?? .today }

    /// Moves from `place` to `to`. `forResult`: Search is opening one of its results.
    public mutating func go(from place: Place, to: Place, forResult: Bool = false) {
        guard to != place else { return }
        let leavingSearchForResult = place == .search && forResult && !Place.tools.contains(to)
        if Place.tools.contains(to) {
            if let i = trail.firstIndex(of: to) {
                trail.removeSubrange(i...)          // back to a tool already behind her
            } else if Place.tools.contains(place) {
                trail.append(place)                 // Inbox › Search: back goes to Inbox
            } else {
                trail = [place]                     // Notebook › Search: back goes to Notebook
            }
            fromSearch = false
        } else if leavingSearchForResult {
            fromSearch = true                       // the trail stays for when she comes back
        } else {
            trail = []
            fromSearch = false
        }
    }

    /// The back link: returns the place to show.
    public mutating func back() -> Place {
        fromSearch = false
        return trail.popLast() ?? .today
    }

    /// "‹ Search" from a result: Search again, with its own back link as it was.
    public mutating func backToSearch() -> Place {
        fromSearch = false
        return .search
    }
}
