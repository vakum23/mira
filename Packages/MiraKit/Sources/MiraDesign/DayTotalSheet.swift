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
        case tracker(Tracker)
    }

    let target: Target
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var day: LocalDay?
    @State private var text = ""
    @State private var failed = false
    @State private var loadedFor: LocalDay?
    @FocusState private var focused: Bool
    /// False in the component tests, which measure what's inside the sheet at each width.
    var chrome = true

    public init(habit: Habit, day: LocalDay) {
        self.target = .habit(habit)
        self._day = State(initialValue: day)
    }

    public init(tracker: Tracker, day: LocalDay) {
        self.target = .tracker(tracker)
        self._day = State(initialValue: day)
    }

    // MARK: What it's for

    var name: String {
        switch target {
        case .habit(let h): return h.title
        case .tracker(let t): return t.name
        }
    }

    var unit: String? {
        switch target {
        case .habit(let h): return h.unit
        case .tracker(let t): return t.kind == .sleep ? "hours" : t.kind == .water ? "glasses" : t.kind == .mindful ? "minutes" : t.unit
        }
    }

    /// Apple Health fills it: read only.
    var fromHealth: Bool {
        switch target {
        case .habit(let h): return h.source == .health
        case .tracker(let t): return !t.takesManualLogs
        }
    }

    /// Where a read-only value comes from: "From Apple Health", "From your calendar".
    var sourceNote: String {
        if case .tracker(let t) = target, let from = t.readOnlySource { return from.note }
        return "From Apple Health"
    }

    /// The + buttons: a habit's quick step; a tracker's own steps.
    var steps: [Double] {
        switch target {
        case .habit(let h): return h.rhythm.quickStep.map { [$0] } ?? [1]
        case .tracker(let t):
            switch t.kind {
            case .water: return [1]
            case .steps: return [1_500]
            case .mindful: return [2]
            case .sleep: return [0.5]
            default: return [session.queries.quickStep(for: t)]
            }
        }
    }

    func total(on d: LocalDay) -> Double {
        switch target {
        case .habit(let h): return session.queries.total(of: h, on: d)
        case .tracker(let t): return session.queries.dayTotal(of: t, on: d)
        }
    }

    // MARK: Body

    /// Cancel and Save at the top on iPhone and iPad; at the bottom right on the Mac (5.90).
    private var top: Bool { FormButtons.onTop() }

    private var cancelButton: some View {
        Button(fromHealth ? "Close" : "Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .link, small: true))
    }

    @ViewBuilder private var saveButton: some View {
        #if os(watchOS)
        Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        #else
        Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark, small: true)).keyboardShortcut(.defaultAction)
        #endif
    }

    public var body: some View {
        let today = session.today
        let shownDay = day ?? today
        VStack(alignment: .leading, spacing: 14) {
            // The tracker sheets' one bar: Cancel | name | Save. On the Mac the bar is the name
            // alone and the buttons sit at the bottom right (build 14, 5.90).
            HStack {
                if top { cancelButton }
                Spacer()
                Text(name).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                Spacer()
                if top && !fromHealth { saveButton }
            }
            FieldLabel("Day")
            DayPicker(day: $day, today: today, noneLabel: nil, weekStart: session.weekStart, latest: today)
            FieldLabel("Total")
            if fromHealth {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(HabitTapWords.number(total(on: shownDay))).font(MiraTheme.Fonts.serif(28)).foregroundStyle(MiraTheme.ink)
                    if let unit { Text(unit).font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub) }
                }
                Text(sourceNote).font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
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
                Text(failed ? "Type a number, 0 or more." : help(shownDay, today: today))
                    .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(failed ? MiraTheme.danger : MiraTheme.sub)
            }
            if !top {
                FormFoot {
                    cancelButton
                    if !fromHealth { saveButton }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SheetChrome(on: chrome))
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

    /// What saving does, in words: a running total says it's that day's share.
    func help(_ d: LocalDay, today: LocalDay) -> String {
        let when = Labels.dayInSentence(d, today: today)
        if case .tracker(let t) = target, session.queries.runsOn(t) {
            return "Replaces what you added \(when == "today" || when == "yesterday" ? when : "on \(when)"). Your total so far is \(HabitTapWords.number(session.queries.shownValue(of: t, on: today)))."
        }
        return "Replaces the total for \(when)."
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
            case .tracker(let t): undo = try session.commands.setTotal(t, on: d, to: v)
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

private struct SheetChrome: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.miraSheet(.small) } else { content }
    }
}
