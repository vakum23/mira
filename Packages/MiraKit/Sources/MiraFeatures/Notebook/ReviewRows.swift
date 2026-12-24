import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraParse
import MiraDesign

/// The rows she checks before anything is added, the same after Parse, a voice note and a photo
/// of paper: a tick, the words (editable), what it is, and its day and project.
struct ReviewRows: View {
    @Binding var rows: [ReviewLine]
    /// Written lines show in her hand; spoken ones are typed.
    var inHand = true
    /// How this place reads a line again after she changes its words.
    let read: (String) -> ParsedLine?
    @Environment(MiraSession.self) private var session
    @State private var details: EventFormTarget?

    var body: some View {
        VStack(spacing: 0) {
            ForEach($rows) { $row in rowView($row) }
        }
        .sheet(item: $details) { EventForm(mode: $0.mode, today: session.today) }
    }

    /// The row's times, and the event form for the rest. Done there comes back here.
    private func eventLine(_ row: Binding<ReviewLine>) -> some View {
        let e = EventDraft(row.wrappedValue, today: session.today)
        return FlowLayout(spacing: 10) {
            Text("\(Labels.time(minute: e.startMinute)) to \(Labels.time(minute: e.endMinute))")
                .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub).lineLimit(1).fixedSize()
            Button("Edit details") {
                details = EventFormTarget(mode: .review(e) { row.wrappedValue.take($0) })
            }
            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
        }
    }

    private func rowView(_ row: Binding<ReviewLine>) -> some View {
        let r = row.wrappedValue
        let projects = session.queries.projects().filter { $0.status != .done }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                IncludeBox(isOn: r.include, words: r.text) { row.wrappedValue.toggle() }
                words(row)
                    .lineLimit(1...4)
                    .submitLabel(.return)
                    .opacity(r.include ? 1 : 0.45)
                    .accessibilityLabel("What Mira read")
            }
            if r.sameAsAbove {
                Text(r.include ? "Same words as a line above. Both will be added."
                               : "Same words as a line above, so it's left out. Tick it to add it too.")
                    .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                    .padding(.leading, 32)
            }
            if r.include {
                FlowLayout(spacing: 6) {
                    ForEach(r.choices, id: \.self) { c in
                        ChipButton(c.rawValue, isOn: r.choice == c) { row.wrappedValue.choose(c) }
                    }
                }
                .padding(.leading, 32)
                if r.choice == .task || r.choice == .event {
                    // When: the shared day picker, with Anytime as no day (the dates rule).
                    labelled("When") {
                        DayPicker(day: Binding(get: { r.day }, set: { row.wrappedValue.pick(day: $0) }),
                                  today: session.today, noneLabel: r.canBeAnytime ? "Anytime" : nil, weekStart: session.weekStart)
                    }
                    // The time it will be filed at, and hers to change ("friday at 6pm" is 6 PM).
                    if r.day != nil {
                        labelled("Time") {
                            MiraTimePicker(minute: Binding(get: { r.startMinute }, set: { row.wrappedValue.pick(time: $0) }),
                                           noneLabel: "No time", style: .compact)
                        }
                    }
                }
                if r.choice == .event { labelled("Time") { eventLine(row) } }
                if !projects.isEmpty && r.choice != .inbox && r.choice != .habit {
                    labelled("Project") {
                        MiraDropdown("Pick a project", options: projects.map { .init(id: $0.title, label: $0.title) },
                                     selection: Binding(get: { r.project }, set: { row.wrappedValue.pick(project: $0) }),
                                     noneLabel: "No project")
                    }
                }
            }
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
        .animation(MiraTheme.Motion.ease, value: r.include)
    }

    @ViewBuilder
    private func words(_ row: Binding<ReviewLine>) -> some View {
        let text = Binding(get: { row.wrappedValue.text }, set: { row.wrappedValue.reword($0, read: read) })
        if inHand {
            TextField("", text: text, axis: .vertical)
                .font(MiraTheme.Fonts.hand(21)).wholeLetters().foregroundStyle(MiraTheme.handInk)
        } else {
            TextField("", text: text, axis: .vertical)
                .font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.ink)
        }
    }

    private func labelled<C: View>(_ label: String, @ViewBuilder content: () -> C) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Text(label.uppercased())
                .font(MiraTheme.Fonts.inter(10.5).weight(.bold))
                .tracking(1.4).foregroundStyle(MiraTheme.faint)
                .lineLimit(1).fixedSize()
                .frame(minWidth: 58, alignment: .leading)
            content()
        }
        .padding(.leading, 32)
    }
}
