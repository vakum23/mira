import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Under a countdown whose day has gone by: a new date, or delete it (UX review W5); "Delete
/// tracker", the one word for it everywhere (build 13, house rule 4).
struct PassedActions: View {
    let tracker: Tracker
    @Environment(MiraSession.self) private var session
    @Environment(TodayState.self) private var ui

    var body: some View {
        FlowLayout(spacing: 8) {
            TileButton("New date", color: MiraTheme.accent) { ui.redating = tracker }
            Button("Delete tracker") { session.perform { $0.remove(tracker) } }
                .buttonStyle(MiraButtonStyle(kind: .link, small: true))
        }
    }
}

/// "A new date": the shared day picker, then Save, with Undo.
struct NewDateSheet: View {
    let tracker: Tracker
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var day: LocalDay?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
                Spacer()
                Text(tracker.name.capitalizedFirst).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                Spacer()
                Button("Save") {
                    if let day { session.perform { $0.setDay(tracker, to: day) } }
                    dismiss()
                }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                .disabled(day == nil)
                .keyboardShortcut(.defaultAction)
            }
            Text("Count down to").font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink)
            DayPicker(day: $day, today: today, noneLabel: nil, weekStart: session.weekStart)
        }
        .miraSheet(.small)
    }
}

extension View {
    /// Units are words like "glasses" and "km": no capital letter forced on the first one.
    func lowercaseInput() -> some View {
        #if os(iOS)
        textInputAutocapitalization(.never)
        #else
        self
        #endif
    }
}
