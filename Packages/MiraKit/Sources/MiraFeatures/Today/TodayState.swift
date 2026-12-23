import SwiftUI
import MiraCore
import MiraModel
import MiraServices

/// What's open and half-typed on Today, held above the layouts. Turning the iPad (or resizing
/// the Mac window past 900 pt) builds Today's cards again in another arrangement; with the sheets
/// and the typing kept here, an open sheet stays open and a half-written line stays written.
@MainActor @Observable
final class TodayState {
    var routine: Routine?
    var event: CalendarEvent?
    var mood: Tracker?
    var amount: Tracker?
    var stopping: Tracker?
    /// A book or show to ask "Mark as finished?" about, from the widget's Finished button.
    var finishing: Tracker?
    var findingNext: Tracker?
    /// A countdown gone by, getting a new date.
    var redating: Tracker?
    /// A tracker opened in its editor from the tile's long-press menu (build 13, spec 2.11).
    var editingTracker: Tracker?
    var opened: CollectionItem?
    var library = false
    /// The Start the day and Close out lines, as typed so far.
    var lines: [String: String] = [:]
    var anytimeOpen = false

    func line(_ key: String) -> Binding<String> {
        Binding(get: { self.lines[key, default: ""] }, set: { self.lines[key] = $0 })
    }
}

