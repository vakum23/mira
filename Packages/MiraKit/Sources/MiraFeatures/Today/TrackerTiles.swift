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
        case .words: WordsTile(tracker: tracker)
        case .place: PlaceTile(tracker: tracker, today: today)
        }
    }

    // MARK: Daily check

    @ViewBuilder
    private var check: some View {
        let latest = tracker.latest(on: today)
        switch c.check ?? .yesNo {
        case .faces:
            let mood = Mood.forLabel(latest?.label)
            Button(action: pickFace) {
                TrackerShell {
                    HStack(spacing: 12) {
                        MoodFace(mood ?? Mood.named("calm")!, size: 52).opacity(mood == nil ? 0.45 : 1)
                        VStack(alignment: .leading, spacing: 3) {
                            TileKicker(tracker.name, color: tint)
                            Text(mood?.label ?? "How is it?").font(MiraTheme.Fonts.serif(mood == nil ? 17 : 21)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        }
                    }
                }
            }
            .buttonStyle(PressScale())
        case .scale:
            TrackerShell(stacked: true) {
                TileKicker(tracker.name, color: tint)
                HStack(spacing: 6) {
                    ForEach(1...5, id: \.self) { n in
                        let on = latest.map { Int($0.value) == n } ?? false
                        Button { log(Double(n)) } label: {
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
                    HStack { Text(c.scaleLow ?? ""); Spacer(); Text(c.scaleHigh ?? "") }
                        .font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.faint).frame(width: 190)
                }
            }
        case .yesNo:
            TrackerShell(stacked: true) {
                TileKicker(tracker.name, color: tint)
                HStack(spacing: 8) {
                    ForEach([(1.0, "Yes"), (0.0, "No")], id: \.0) { v, label in
                        let on = latest?.value == v
                        Button { log(v) } label: {
                            Text(label).font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(on ? .white : MiraTheme.ink)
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
                    BigValue(Labels.number(value), small: goal.map { " of \(Labels.number($0))\(tracker.unit.map { " \($0)" } ?? "")" } ?? tracker.unit.map { " \($0)" } ?? "")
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
                    Text(count == nil ? "Connect your calendar to count" : "\(c.resolvedPeriod.label)\(tracker.goal.map { " · goal \(Labels.number($0))" } ?? "")")
                        .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .health:
            healthTile
        case .typed:
            switch c.number ?? .total {
            case .since, .until:
                let d = c.day ?? tracker.targetDay
                let days = d.map { c.number == .since ? $0.days(until: today) : today.days(until: $0) } ?? 0
                TrackerShell {
                    VStack(alignment: .leading, spacing: 3) {
                        TileKicker(tracker.name, color: tint)
                        Text("\(max(0, days))").font(MiraTheme.Fonts.serif(40)).foregroundStyle(MiraTheme.ink).monospacedDigit()
                        Text("\(days == 1 ? "day" : "days") \(c.number == .since ? "since" : "to go")")
                            .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            case .goal, .total:
                let total = (c.start ?? 0) + session.queries.runningTotal(of: tracker, through: today)
                let goal = c.number == .goal ? tracker.goal : nil
                TrackerShell {
                    VStack(alignment: .leading, spacing: 3) {
                        TileKicker(tracker.name, color: tint)
                        BigValue(Labels.number(total), small: (goal.map { " of \(Labels.number($0))" } ?? "") + (tracker.unit.map { " \($0)" } ?? ""))
                        if let goal, goal > 0 {
                            GeometryReader { g in
                                Capsule().fill(tint.opacity(0.18))
                                    .overlay(alignment: .leading) { Capsule().fill(tint).frame(width: g.size.width * min(1, total / goal)) }
                            }
                            .frame(height: 5).padding(.vertical, 3)
                        }
                        TileButton("+ Add", color: tint, action: askAmount)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var healthTile: some View {
        let metric = HealthMetric(config: c, kind: tracker.kind)
        let shown = metric == .sleepMinutes ? value / 60 : value
        let unit = metric == .sleepMinutes ? "hours" : metric?.unit ?? tracker.unit ?? ""
        return TrackerShell {
            VStack(alignment: .leading, spacing: 3) {
                TileKicker(tracker.name, color: tint)
                BigValue(value > 0 ? Labels.number((shown * 10).rounded() / 10) : "—",
                         small: (tracker.goal.map { " of \(Labels.number($0))" } ?? "") + " \(unit)")
                Text("From Apple Health").font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func log(_ v: Double) {
        session.perform { $0.log(tracker, on: today, value: v) }
    }
}

/// "How much today?": a number typed in.
struct AmountSheet: View {
    let tracker: Tracker
    let add: (Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool
    var body: some View {
        let unit = tracker.unit ?? ThingUnit.of(tracker.config.itemType ?? .other).unit
        VStack(alignment: .leading, spacing: 14) {
            Text(tracker.name.capitalizedFirst).font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
            HStack(spacing: 10) {
                NumberField(placeholder: "How much", text: $text)
                    .focused($focused)
                    .onAppear { focused = true }
                if let unit { Text(unit).font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub) }
            }
            HStack(spacing: 10) {
                Button("Add") {
                    if let v = Double(text.replacingOccurrences(of: ",", with: ".")), v != 0 { add(v) }
                    dismiss()
                }
                .buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.small)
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
        HStack(spacing: 8) {
            Text("Mark as finished?").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.ink)
            TileButton("Yes", color: color) {
                session.perform { $0.answerFinish(tracker, finished: true) }
            }
            Button("Not yet") {
                // Nothing changes but the asking, so no toast.
                _ = session.commands.answerFinish(tracker, finished: false)
                session.changed()
            }
            .buttonStyle(.plain)
            .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Mark \(item?.title ?? tracker.name) as finished?")
    }
}
