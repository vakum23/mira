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
    /// The days on screen, as one-tap chips: from the week's tray a move is one tap, not four
    /// (UX review W9). Empty elsewhere, where a date is "None" or a date (Dec 19).
    let quickDays: [LocalDay]
    let weekStart: Weekday
    /// Whether "Anytime" is offered. An event has no Anytime, so it is hidden for one (build 13, 2.7).
    let anytime: Bool
    /// Whether the month calendar shows at once: Anytime's "Pick a day" is there to pick a day
    /// (review V).
    let opensCalendar: Bool
    @Environment(\.dismiss) private var dismiss

    @State private var day: LocalDay?
    @State private var minute: Int?
    @State private var duration: Int?

    public init(title: String, today: LocalDay, current: LocalDay?, startMinute: Int?, durationMinutes: Int?,
                quickDays: [LocalDay] = [], weekStart: Weekday = .monday, anytime: Bool = true,
                opensCalendar: Bool = false, move: @escaping (MoveTarget) -> Void) {
        self.quickDays = quickDays
        self.anytime = anytime
        self.opensCalendar = opensCalendar
        self.weekStart = weekStart
        self.title = title
        self.today = today
        self.current = current
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.move = move
        // Without Anytime there is always a day: the one it's on, or today.
        self._day = State(initialValue: current ?? (anytime ? nil : today))
        self._minute = State(initialValue: startMinute)
        self._duration = State(initialValue: durationMinutes)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Move to").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                    Text(title).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub).ownWords()
                }
                if !quickDays.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        FieldLabel(TrayDays.title(quickDays, today: today, weekStart: weekStart))
                        FlowLayout(spacing: 6, rowSpacing: 6) {
                            ForEach(quickDays, id: \.self) { d in
                                ChipButton(TrayDays.chip(d, today: today), isOn: false) {
                                    move(.day(d)); dismiss()
                                }
                                .accessibilityHint("Moves it there now")
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    FieldLabel(quickDays.isEmpty ? "Day" : "Another day")
                    DayPicker(day: Binding(get: { day }, set: { if $0 != nil || anytime { day = $0 } }),
                              today: today, noneLabel: Self.noneLabel(anytime: anytime), weekStart: weekStart,
                              startsOpen: opensCalendar)
                }
                // Lined up with the title on the left, calendar open or shut (build 14 review).
                .frame(maxWidth: .infinity, alignment: .leading)
                if day != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        FieldLabel("Time")
                        MiraTimePicker(minute: $minute)
                    }
                    if minute != nil {
                        VStack(alignment: .leading, spacing: 6) {
                            FieldLabel("Duration")
                            DurationPicker(minutes: $duration, start: minute)
                        }
                    }
                }
            }
            .padding(24)
        }
        // Move and Cancel stay in sight when the month opens (UX review W9); on a Mac below the
        // form, where a click reaches them (5.82).
        .formButtonBar {
            // Side by side where they fit; with large text on a small phone, Move above Cancel
            // so neither runs past the edge (component tests, build 11).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    cancelButton
                    moveButton
                }
                VStack(alignment: .trailing, spacing: 10) {
                    moveButton
                    cancelButton
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
            .background(MiraTheme.paper)
        }
        .background(MiraTheme.paper)
        .miraDetents([.medium, .large])
    }

    /// The day picker's "no day" chip: "Anytime", or none for an event.
    public static func noneLabel(anytime: Bool) -> String? { anytime ? "Anytime" : nil }

    private var cancelButton: some View {
        Button("Cancel") { dismiss() }
            .buttonStyle(MiraButtonStyle(kind: .ghost))
            .fixedSize()
            .accessibilityIdentifier(FormFooter.cancelID)
            .miraShortcut(.cancelAction)
    }

    private var moveButton: some View {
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
        .fixedSize()
        .accessibilityIdentifier(FormFooter.saveID)
        .miraShortcut(.defaultAction)
    }
}
