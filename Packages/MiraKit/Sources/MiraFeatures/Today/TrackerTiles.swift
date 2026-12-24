import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// A tracker she made: drawn by what it is. A daily check answers with faces, 1 to 5, yes or
/// no, or a count; a number shows progress, a total, days since or until, a Health value or a
/// count of calendar events. Every number is read fresh, never stored.
struct CustomTile: View {
    let tracker: Tracker
    let today: LocalDay
    /// Today's value: what Health read, or what was logged.
    let value: Double
    /// For calendar counts, read by the grid.
    let count: Int?
    let pickFace: () -> Void
    let askAmount: () -> Void
    @Environment(MiraSession.self) private var session

    private var c: TrackerConfig { tracker.config }
    private var tint: Color { MiraTheme.accent }

    var body: some View {
        switch c.resolvedMode {
        case .check: check
        case .number, .thing: number
        case .words: WordsTile(tracker: tracker).modifier(OpensTracker(tracker: tracker))
        case .place: PlaceTile(tracker: tracker, today: today).modifier(OpensTracker(tracker: tracker))
        }
    }

    // MARK: Daily check

    @ViewBuilder
    private var check: some View {
        let latest = tracker.latest(on: today)
        switch c.check ?? .yesNo {
        case .faces:
            FaceTile(name: tracker.name, color: tint, mood: Mood.forLabel(latest?.label), action: pickFace)
        case .scale:
            TrackerShell(stacked: true) {
                TileKicker(tracker.name, color: tint)
                HStack(spacing: 6) {
                    ForEach(1...5, id: \.self) { n in
                        let on = latest.map { Int($0.value) == n } ?? false
                        Button { answer(Double(n)) } label: {
                            Text("\(n)").font(MiraTheme.Fonts.serif(17)).foregroundStyle(on ? .white : MiraTheme.ink)
                                .frame(width: 32, height: 32)
                                .background(on ? tint : MiraTheme.paper2, in: Circle())
                        }
                        .buttonStyle(PressScale())
                        .accessibilityLabel("\(n) of 5")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.top, 6)
                if c.scaleLow != nil || c.scaleHigh != nil {
                    HStack { Text(c.scaleLow ?? ""); Spacer(minLength: 8); Text(c.scaleHigh ?? "") }
                        .font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.faint).lineLimit(1).frame(maxWidth: 190)
                }
            }
        case .yesNo:
            TrackerShell(stacked: true) {
                TileKicker(tracker.name, color: tint)
                HStack(spacing: 8) {
                    ForEach([(1.0, "Yes"), (0.0, "No")], id: \.0) { v, label in
                        let on = latest?.value == v
                        Button { answer(v) } label: {
                            Text(label).font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(on ? .white : MiraTheme.ink)
                                .lineLimit(1).fixedSize()
                                .padding(.horizontal, 16).frame(height: 32)
                                .background(on ? tint : MiraTheme.paper2, in: Capsule())
                        }
                        .buttonStyle(PressScale())
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.top, 8)
            }
        case .count:
            let goal = tracker.goal
            TrackerShell {
                VStack(alignment: .leading, spacing: 3) {
                    TileKicker(tracker.name, color: tint)
                    // The number opens the day's total, to put it right (spec 1.9).
                    Button(action: askAmount) {
                        BigValue(Labels.number(value), small: goal.map { " of \(Labels.number($0))\(tracker.unit.map { " \($0)" } ?? "")" } ?? tracker.unit.map { " \($0)" } ?? "")
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Sets the day’s total")
                    TileButton("+1", color: tint) { log(1) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .health:
            healthTile
        }
    }

    // MARK: Number

    @ViewBuilder
    private var number: some View {
        switch c.resolvedFrom {
        case .calendar:
            TrackerShell {
                VStack(alignment: .leading, spacing: 3) {
                    TileKicker(tracker.name, color: tint)
                    Text(count.map(String.init) ?? "—").font(MiraTheme.Fonts.serif(40)).foregroundStyle(MiraTheme.ink).monospacedDigit()
                    if count == nil {
                        SourceNote(source: .calendar)
                    } else {
                        Text("\(c.resolvedPeriod.label)\(tracker.goal.map { " · goal \(Labels.number($0))" } ?? "")")
                            .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .health:
            healthTile
        case .typed:
            switch c.number ?? .total {
            case .since, .until:
                let words = DayCount.words(c.day ?? tracker.targetDay, since: c.number == .since, today: today)
                TrackerShell {
                    VStack(alignment: .leading, spacing: 3) {
                        TileKicker(tracker.name, color: tint)
                        Text(words.big).font(MiraTheme.Fonts.serif(40)).foregroundStyle(MiraTheme.ink).monospacedDigit()
                        // One word ("Passed", "Today", a number): it shrinks to fit, never breaks (F3).
                        .lineLimit(1).minimumScaleFactor(0.45).allowsTightening(true)
                        Text(words.line)
                            .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                        if c.number == .until, DayCount.hasPassed(c.day ?? tracker.targetDay, today: today) { PassedActions(tracker: tracker) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            case .goal, .total:
                let total = session.queries.shownValue(of: tracker, on: today)
                let goal = c.number == .goal ? tracker.goal : nil
                TrackerShell {
                    VStack(alignment: .leading, spacing: 3) {
                        TileKicker(tracker.name, color: tint)
                        Button(action: askAmount) {
                            BigValue(Labels.number(total), small: (goal.map { " of \(Labels.number($0))" } ?? "") + (tracker.unit.map { " \($0)" } ?? ""))
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Sets the day’s total")
                        if let goal, goal > 0 {
                            GeometryReader { g in
                                Capsule().fill(tint.opacity(0.18))
                                    .overlay(alignment: .leading) { Capsule().fill(tint).frame(width: g.size.width * min(1, total / goal)) }
                            }
                            .frame(height: 5).padding(.vertical, 3)
                        }
                        // The usual amount in one tap; Set amount types the day's total, to add
                        // or to put a wrong number right (UX review W6; build 13, spec 1.9).
                        let step = session.queries.quickStep(for: tracker)
                        FlowLayout(spacing: 6) {
                            TileButton(TrackerWords.step(step), color: tint) { log(step) }
                            TileButton("Set amount", color: tint, quiet: true, action: askAmount)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var healthTile: some View {
        let metric = HealthMetric(config: c, kind: tracker.kind)
        let shown = metric?.shown(value) ?? value
        let unit = metric?.shownUnit ?? tracker.unit ?? ""
        return TrackerShell {
            VStack(alignment: .leading, spacing: 3) {
                TileKicker(tracker.name, color: tint)
                BigValue(value > 0 ? Labels.number((shown * 10).rounded() / 10) : "—",
                         small: (tracker.goal.map { " of \(Labels.number($0))" } ?? "") + " \(unit)")
                SourceNote(source: .health, empty: value == 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// One answer a day: the chosen one again does nothing; another replaces it.
    private func answer(_ v: Double) {
        if let u = session.commands.answer(tracker, on: today, value: v) { session.show(u); session.changed() }
    }

    private func log(_ v: Double) {
        session.perform { $0.add(v, to: tracker, on: today) }
    }
}

/// "How much today?": pages or episodes typed in, for a book or show. Every other number uses
/// the shared `DayTotalSheet`, which sets the day's total.
struct AmountSheet: View {
    let tracker: Tracker
    let add: (Double) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var failed = false
    @FocusState private var focused: Bool
    var body: some View {
        let unit = tracker.unit ?? ThingUnit.of(tracker.config.itemType ?? .other).unit
        VStack(alignment: .leading, spacing: 14) {
            // The title on top; Cancel and Save pinned in the footer (build 14, 5.10).
            FormSheetTitle(tracker.name.capitalizedFirst)
            HStack(spacing: 10) {
                NumberField(placeholder: tracker.kind == .sleep ? "Hours slept" : "How much to add", text: $text, failed: failed)
                    .focused($focused)
                    .onChange(of: text) { failed = false }
                if let unit { Text(unit).font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub) }
            }
            // Says whether it adds to today or to the running total.
            if tracker.kind != .sleep {
                let now = session.queries.shownValue(of: tracker, on: session.today)
                Text(session.queries.runsOn(tracker) ? "Adds to your total of \(Labels.number(now))." : "Adds to today’s \(Labels.number(now)).")
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .formButtonBar { FormFooter(onCard: true, save: save) }
        .miraSheet(.small)
        // Focused once the sheet is up: set while it's still coming in, the keyboard never showed.
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            focused = true
        }
    }

    /// Empty or 0 is refused with the shake, never saved as if it worked.
    private func save() {
        guard let v = Double(text.replacingOccurrences(of: ",", with: ".")), v != 0 else { failed = true; return }
        add(v)
        dismiss()
    }
}

/// Asked once, at the end of a book or show, in the tile: so the tracker and the library agree.
/// Either answer stops the asking; yes moves the item to its last status.
struct FinishAsk: View {
    let tracker: Tracker
    let color: Color
    @Environment(MiraSession.self) private var session
    var body: some View {
        let item = session.queries.item(of: tracker)
        // Wraps in a narrow tile, so the question and its answers are never squeezed.
        FlowLayout(spacing: 8) {
            Text("Mark as finished?").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.ink)
            TileButton("Yes", color: color) {
                session.perform { $0.answerFinish(tracker, finished: true) }
            }
            Button("Not yet") {
                // Nothing changes but the asking, so no toast.
                _ = session.commands.answerFinish(tracker, finished: false)
                session.changed()
            }
            .buttonStyle(MiraButtonStyle(kind: .link, small: true))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mark \(item?.title ?? tracker.name) as finished?")
    }
}

/// A words or place tile opens its own tracker's sheet, where its words or place are changed (2.3).
struct OpensTracker: ViewModifier {
    let tracker: Tracker
    @Environment(TodayState.self) private var ui
    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .onTapGesture { ui.editingTracker = tracker }
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { ui.editingTracker = tracker }
            .accessibilityHint("Opens it")
    }
}
