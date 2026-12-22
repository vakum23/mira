import SwiftUI
import MiraCore

#if !os(watchOS)
/// A day and a time on one row, "Starts  [Fri, Dec 18] [9 AM]", for an event's start and end. Tapping
/// either opens the shared month (with its type-in field) or the shared time wheel under the row.
/// Where the row is too narrow, or the text large, the label sits above.
public struct DayTimeRow: View {
    public enum Part: Hashable, Sendable { case day, time }

    let label: String
    let day: LocalDay
    /// Nil shows no time (an all-day event).
    let minute: Int?
    /// False where only the time can be picked.
    let picksDay: Bool
    let today: LocalDay
    let weekStart: Weekday
    @Binding var open: Part?
    let setDay: (LocalDay) -> Void
    let setMinute: (Int) -> Void
    @State private var month: LocalDay

    public init(_ label: String, day: LocalDay, minute: Int?, picksDay: Bool = true, today: LocalDay, weekStart: Weekday,
                open: Binding<Part?>, setDay: @escaping (LocalDay) -> Void, setMinute: @escaping (Int) -> Void) {
        self.label = label
        self.day = day
        self.minute = minute
        self.picksDay = picksDay
        self.today = today
        self.weekStart = weekStart
        self._open = open
        self.setDay = setDay
        self.setMinute = setMinute
        self._month = State(initialValue: day.firstOfMonth)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Fits {
                HStack(spacing: 8) {
                    name
                    Spacer(minLength: 10)
                    values
                }
            } narrow: {
                VStack(alignment: .leading, spacing: 6) {
                    name
                    FlowLayout(spacing: 8) { values }
                }
            }
            if open == .day && picksDay {
                MonthGrid(month: $month, selection: Binding(get: { day }, set: { if let d = $0 { pick(d) } }),
                          today: today, weekStart: weekStart)
                TypeInField(placeholder: "or type: next fri, jan 9, june…") { text in
                    guard let d = WhenParser.day(text, today: today) else { return false }
                    pick(d)
                    return true
                }
            }
            if open == .time, let minute {
                MiraTimePicker(minute: Binding(get: { minute }, set: { if let m = $0 { setMinute(m) } }), noneLabel: nil)
            }
        }
        .padding(.vertical, 7)
    }

    private var name: some View {
        Text(label).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(1).fixedSize()
    }

    @ViewBuilder private var values: some View {
        if picksDay {
            value(Labels.day(day, today: today), part: .day)
        } else if day != today {
            Text(Labels.day(day, today: today)).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub).lineLimit(1).fixedSize()
        }
        if let minute { value(Labels.time(minute: minute), part: .time) }
    }

    private func value(_ text: String, part: Part) -> some View {
        let on = open == part
        return Button {
            month = day.firstOfMonth
            withAnimation(MiraTheme.Motion.ease) { open = on ? nil : part }
        } label: {
            Text(text)
                .font(MiraTheme.Fonts.body).monospacedDigit()
                .foregroundStyle(on ? MiraTheme.accentInk : MiraTheme.ink)
                .lineLimit(1).fixedSize()
                .padding(.horizontal, 12).frame(minHeight: 36)
                .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
                .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).strokeBorder(on ? MiraTheme.accent : MiraTheme.line))
                .contentShape(Rectangle())
                // Drawn 36 tall; a finger gets 44 (component tests, build 11).
                .hitArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(label), \(part == .day ? "day" : "time")")
        .accessibilityValue(text)
        .accessibilityHint(on ? "Closes the picker" : "Opens the picker")
        .accessibilityIdentifier("event.\(label.lowercased()).\(part == .day ? "day" : "time")")
    }

    private func pick(_ d: LocalDay) {
        month = d.firstOfMonth
        withAnimation(MiraTheme.Motion.ease) { setDay(d); open = nil }
    }
}
#endif
