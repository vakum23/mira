import SwiftUI
import MiraCore
import MiraModel
import MiraDomain

/// "Set a day's total" (build 13, spec 1.9): one sheet for an amount habit and a number tracker.
/// The day (the shared themed date picker, starting on the day on screen), the day's total typed
/// in, and quick + buttons that add to it. Saving replaces the day's total through one Command
/// with its Undo, so a wrong number can be put right after the toast has gone. A total Apple
/// Health fills is shown, marked "From Apple Health", and can't be changed here.
public struct DayTotalSheet: View {
    public enum Target {
        case habit(Habit)
    }

    let target: Target
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var day: LocalDay?
    @State private var text = ""
    @State private var failed = false
    @State private var loadedFor: LocalDay?
    @FocusState private var focused: Bool

    public init(habit: Habit, day: LocalDay) {
        self.target = .habit(habit)
        self._day = State(initialValue: day)
    }

    // MARK: What it's for

    var name: String {
        switch target {
        case .habit(let h): return h.title
        }
    }

    var unit: String? {
        switch target {
        case .habit(let h): return h.unit
        }
    }

    /// Apple Health fills it: read only.
    var fromHealth: Bool {
        switch target {
        case .habit(let h): return h.source == .health
        }
    }

    /// The + buttons: a habit's quick step; a tracker's own steps.
    var steps: [Double] {
        switch target {
        case .habit(let h): return h.rhythm.quickStep.map { [$0] } ?? [1]
        }
    }

    func total(on d: LocalDay) -> Double {
        switch target {
        case .habit(let h): return session.queries.total(of: h, on: d)
        }
    }

    // MARK: Body

    public var body: some View {
        let today = session.today
        let shownDay = day ?? today
        VStack(alignment: .leading, spacing: 14) {
            // The tracker sheets' one bar: Cancel | name | Save.
            HStack {
                Button(fromHealth ? "Close" : "Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
                Spacer()
                Text(name).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                Spacer()
                if !fromHealth {
                    Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark, small: true)).keyboardShortcut(.defaultAction)
                }
            }
            FieldLabel("Day")
            DayPicker(day: $day, today: today, noneLabel: nil, weekStart: session.weekStart)
            FieldLabel("Total")
            if fromHealth {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(HabitTapWords.number(total(on: shownDay))).font(MiraTheme.Fonts.serif(28)).foregroundStyle(MiraTheme.ink)
                    if let unit { Text(unit).font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub) }
                }
                Text("From Apple Health").font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
            } else {
                HStack(spacing: 10) {
                    TextField("0", text: Binding(get: { text }, set: { new in
                        text = String(new.filter { $0.isNumber || $0 == "." || $0 == "," })
                        failed = false
                    }))
                    .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                    .textFieldStyle(.plain)
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                    .focused($focused)
                    .padding(.horizontal, 12)
                    .frame(height: MiraTheme.Metrics.controlHeight)
                    .frame(maxWidth: 160)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
                    .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).stroke(failed ? MiraTheme.danger : MiraTheme.line))
                    .shake(when: failed)
                    .onSubmit(save)
                    .accessibilityLabel("Total for \(Labels.dayInSentence(shownDay, today: today))")
                    if let unit { Text(unit).font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub) }
                }
                FlowLayout(spacing: 8) {
                    ForEach(steps, id: \.self) { step in
                        Button { text = HabitTapWords.number((value ?? 0) + step) } label: {
                            Text(HabitTapWords.added(step, unit: nil)).hitArea(minHeight: HitSize.chip)
                        }
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                        .accessibilityLabel("Add \(HabitTapWords.number(step))")
                    }
                }
                Text(failed ? "Type a number, 0 or more." : "Replaces the total for \(Labels.dayInSentence(shownDay, today: today)).")
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(failed ? MiraTheme.danger : MiraTheme.sub)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .miraSheet(.small)
        .onChange(of: day, initial: true) { _, d in
            let d = d ?? today
            guard loadedFor != d else { return }
            loadedFor = d
            let v = total(on: d)
            text = v == 0 ? "" : Labels.number(v)
        }
        .task {
            guard !fromHealth else { return }
            try? await Task.sleep(for: .milliseconds(350))
            focused = true
        }
    }

    /// The typed total, read as she'd write it ("2,5" is 2.5). Empty is 0.
    var value: Double? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return 0 }
        return Double(t.replacingOccurrences(of: ",", with: "."))
    }

    private func save() {
        guard let v = value, v >= 0 else { failed = true; return }
        let d = day ?? session.today
        do {
            let undo: Undo?
            switch target {
            case .habit(let h): undo = try session.commands.setTotal(h, on: d, to: v)
            }
            if let undo {
                session.show(Undo(HabitTapWords.total(title: name, total: v, unit: unit, day: d, today: session.today), revert: undo.revert))
            }
            dismiss()
        } catch {
            failed = true
        }
    }
}
