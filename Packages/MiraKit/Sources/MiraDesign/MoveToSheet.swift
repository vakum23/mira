import SwiftUI
import MiraCore
import MiraDomain

/// The one Move to sheet, used everywhere: days, Anytime, a time, a duration.
public struct MoveToSheet: View {
    let title: String
    let today: LocalDay
    let current: LocalDay?
    let startMinute: Int?
    let durationMinutes: Int?
    let move: (MoveTarget) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var day: LocalDay?
    @State private var minute: Int?
    @State private var duration: Int?

    public init(title: String, today: LocalDay, current: LocalDay?, startMinute: Int?, durationMinutes: Int?,
                move: @escaping (MoveTarget) -> Void) {
        self.title = title
        self.today = today
        self.current = current
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.move = move
        self._day = State(initialValue: current)
        self._minute = State(initialValue: startMinute)
        self._duration = State(initialValue: durationMinutes)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Move to").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                    Text(title).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub).lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 6) {
                    FieldLabel("Day")
                    DayPicker(day: $day, today: today, noneLabel: "Anytime")
                }
                if day != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        FieldLabel("Time")
                        TimePicker(minute: $minute)
                    }
                    if minute != nil {
                        VStack(alignment: .leading, spacing: 6) {
                            FieldLabel("Duration")
                            DurationPicker(minutes: $duration)
                        }
                    }
                }
                HStack {
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .buttonStyle(MiraButtonStyle(kind: .ghost))
                        .keyboardShortcut(.cancelAction)
                    Button("Move") {
                        if let day {
                            move(.day(day,
                                      startMinute: minute == startMinute ? .none : .some(minute),
                                      durationMinutes: duration == durationMinutes ? .none : .some(duration)))
                        } else {
                            move(.anytime)
                        }
                        dismiss()
                    }
                    .buttonStyle(MiraButtonStyle(kind: .dark))
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
        }
        .background(MiraTheme.paper)
        .presentationDetents([.medium, .large])
    }
}
