import SwiftUI
import MiraCore
#if os(iOS)
import UIKit
#endif

// The one set of pickers for date, time, duration and repeat, used everywhere.
// Paper-styled chips for dates, durations and repeats; times use Apple's wheel, themed.

// MARK: - Flow layout

/// How tall a control's tap reaches, for the layout it sits in: a Mira pill on a touch screen
/// says 44 while it draws 34, so `FlowLayout` keeps its rows far enough apart that the taps never
/// overlap. Zero: the tap is what's drawn.
public struct TapReach: LayoutValueKey {
    public static let defaultValue: CGFloat = 0
}

/// Lays chips out in rows, wrapping when a row is full.
public struct FlowLayout: Layout {
    var spacing: CGFloat
    var rowSpacing: CGFloat
    var balanced: Bool

    /// `balanced`: when the chips take more than one row, they are shared out evenly, so the last
    /// row never holds one chip on its own ("Edit" or "Ends…" stranded; UI review 40, 41).
    public init(spacing: CGFloat = 6, rowSpacing: CGFloat = 6, balanced: Bool = true) {
        self.spacing = spacing
        self.rowSpacing = rowSpacing
        self.balanced = balanced
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let sizes = subviews.map { Self.fit($0, width) }
        let rows = Self.rows(widths: sizes.map(\.width), spacing: spacing, width: width, balanced: balanced)
        var maxX: CGFloat = 0, height: CGFloat = 0
        for (k, r) in rows.enumerated() {
            let w = sizes[r].reduce(0) { $0 + $1.width } + spacing * CGFloat(max(r.count - 1, 0))
            maxX = max(maxX, w)
            height += sizes[r].map(\.height).max() ?? 0
            if k > 0 { height += gap(rows[k - 1], r, sizes, subviews) }
        }
        return CGSize(width: proposal.width ?? maxX, height: height)
    }

    /// Room between two rows: the asked spacing, or more when the rows' taps reach past what is
    /// drawn, so no two taps overlap (build 14, 4.2: wrapped pills at least 10 apart).
    private func gap(_ a: Range<Int>, _ b: Range<Int>, _ sizes: [CGSize], _ subviews: Subviews) -> CGFloat {
        func overhang(_ r: Range<Int>) -> CGFloat {
            r.map { max(0, (subviews[$0][TapReach.self] - sizes[$0].height) / 2) }.max() ?? 0
        }
        return max(rowSpacing, overhang(a) + overhang(b))
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { Self.fit($0, bounds.width) }
        var y = bounds.minY
        let rows = Self.rows(widths: sizes.map(\.width), spacing: spacing, width: bounds.width, balanced: balanced)
        for (k, r) in rows.enumerated() {
            if k > 0 { y += gap(rows[k - 1], r, sizes, subviews) }
            var x = bounds.minX
            for i in r {
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sizes[i]))
                x += sizes[i].width + spacing
            }
            y += sizes[r].map(\.height).max() ?? 0
        }
    }

    /// Which chips go on which row. Greedy, then, when `balanced`, the narrowest width that still
    /// needs no more rows, so the rows come out even.
    public static func rows(widths: [CGFloat], spacing: CGFloat, width: CGFloat, balanced: Bool) -> [Range<Int>] {
        let first = greedy(widths, spacing, width)
        guard balanced, first.count > 1, width.isFinite else { return first }
        var lo = widths.max() ?? 0, hi = width
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if greedy(widths, spacing, mid).count <= first.count { hi = mid } else { lo = mid }
        }
        let even = greedy(widths, spacing, hi)
        return even.count <= first.count ? even : first
    }

    private static func greedy(_ widths: [CGFloat], _ spacing: CGFloat, _ width: CGFloat) -> [Range<Int>] {
        var rows: [Range<Int>] = []
        var start = 0, x: CGFloat = 0
        for (i, w) in widths.enumerated() {
            if i > start && x + w > width {
                rows.append(start..<i)
                start = i
                x = 0
            }
            x += w + spacing
        }
        if start < widths.count { rows.append(start..<widths.count) }
        return rows
    }

    /// A chip is never wider than the row: a long project name ends in "…" instead of running off.
    private static func fit(_ v: LayoutSubview, _ width: CGFloat) -> CGSize {
        let ideal = v.sizeThatFits(.unspecified)
        guard width.isFinite, ideal.width > width else { return ideal }
        return v.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }
}

/// A small field label above a picker: "When", "Time", "Repeat".
public struct FieldLabel: View {
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text)
            .font(MiraTheme.Fonts.label)
            .textCase(.uppercase)
            .tracking(0.8)
            .foregroundStyle(MiraTheme.faint)
    }
}

/// The type-in line under a picker: "or type: next fri, jan 9".
struct TypeInField: View {
    let placeholder: String
    let parse: (String) -> Bool
    @State private var text = ""
    @State private var failed = false

    var body: some View {
        TextField(placeholder, text: $text)
            .font(MiraTheme.Fonts.callout)
            .foregroundStyle(MiraTheme.ink)
            .textFieldStyle(.plain)
            .autocorrectionDisabled()
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(failed ? MiraTheme.danger : .clear))
            .shake(when: failed)
            .onSubmit {
                failed = !parse(text)
                if !failed { text = "" }
            }
            .onChange(of: text) { failed = false }
    }
}

// MARK: - Day picker

public struct DayPicker: View {
    @Binding var day: LocalDay?
    let today: LocalDay
    /// A chip for "no day", such as "Anytime". nil hides it.
    let noneLabel: String?
    let weekStart: Weekday
    /// The last day that can be picked (nil: any). Later days can't be tapped or typed.
    let latest: LocalDay?
    @State private var showMonth = false
    @State private var month: LocalDay

    /// `startsOpen`: the month and the type-in field show at once (Calendar's Go to).
    public init(day: Binding<LocalDay?>, today: LocalDay, noneLabel: String? = "Anytime", weekStart: Weekday = .monday,
                startsOpen: Bool = false, latest: LocalDay? = nil) {
        self._day = day
        self.today = today
        self.noneLabel = noneLabel
        self.weekStart = weekStart
        self.latest = latest
        self._month = State(initialValue: (day.wrappedValue ?? today).firstOfMonth)
        self._showMonth = State(initialValue: startsOpen)
    }

    // astrid, Dec 19: a date is "None" or a date, never a row of Today/Tomorrow/weekday chips.
    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Side by side, or the date under "Anytime" when both don't fit (a small phone at
            // the largest text sizes ran the date past the edge; component tests, build 10).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { noneChip; dateButton }
                VStack(alignment: .leading, spacing: 8) { noneChip; dateButton }
            }
            if showMonth {
                MonthGrid(month: $month, selection: Binding(get: { day }, set: { d in
                    day = d
                    withAnimation(MiraTheme.Motion.ease) { showMonth = false }
                }), today: today, weekStart: weekStart, latest: latest)
                    // It slides in, and goes at once (build 13, auditor 5.1): sliding out, the month
                    // passed up over the sheet's Cancel and Save while it faded, unseen but still
                    // taking taps, so Cancel picked Dec 14 and Save Dec 20 and the sheet was stuck.
                    .transition(.inlinePicker)
                TypeInField(placeholder: "or type: next fri, jan 9, june…") { text in
                    guard let d = WhenParser.day(text, today: today), latest.map({ d <= $0 }) ?? true else { return false }
                    day = d
                    month = d.firstOfMonth
                    withAnimation(MiraTheme.Motion.ease) { showMonth = false }
                    return true
                }
            }
        }
    }

    /// The date button with no day picked.
    public static let noDayWords = "Pick a date"

    @ViewBuilder private var noneChip: some View {
        if let noneLabel {
            ChipButton(noneLabel, isOn: day == nil) {
                day = nil
                withAnimation(MiraTheme.Motion.ease) { showMonth = false }
            }
        }
    }

    private var dateButton: some View {
        Button {
            if let day { month = day.firstOfMonth }
            withAnimation(MiraTheme.Motion.spring) { showMonth.toggle() }
        } label: {
            HStack(spacing: 8) {
                LineIcon(.calendar, size: 14).foregroundStyle(MiraTheme.sub)
                // Its words whole: in Move to it showed only "…" with room to spare (build 14 review).
                Text(day.map { Labels.day($0, today: today) } ?? DayPicker.noDayWords)
                    .font(MiraTheme.Fonts.inter(13.5).weight(.medium))
                    .foregroundStyle(day == nil ? MiraTheme.faint : MiraTheme.ink)
                    // Whole, never "…": a second line where the width runs out (largest text on
                    // the smallest phone), never wider than the sheet.
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                LineIcon(.chev, size: 12).foregroundStyle(MiraTheme.sub)
                    .rotationEffect(.degrees(showMonth ? 180 : 0))
            }
            .padding(.horizontal, 13).frame(minHeight: MiraTheme.Metrics.controlHeight)
            .background(MiraTheme.paper2, in: Capsule())
            .overlay(Capsule().strokeBorder(day != nil || showMonth ? MiraTheme.ink.opacity(0.5) : MiraTheme.line))
            .contentShape(Rectangle())
            // Drawn 34 tall; a finger gets 44 (component tests, build 10).
            .hitArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Pick a date")
        .accessibilityValue(day.map { Labels.day($0, today: today) } ?? "None")
    }
}

/// One month of days, with arrows to move between months.
public struct MonthGrid: View {
    @Binding var month: LocalDay
    @Binding var selection: LocalDay?
    let today: LocalDay
    let weekStart: Weekday
    /// The last day that can be picked; later days are shown faint and can't be chosen (a day's
    /// total can't be set for a day still to come). Nil: any day.
    let latest: LocalDay?

    public init(month: Binding<LocalDay>, selection: Binding<LocalDay?>, today: LocalDay, weekStart: Weekday = .monday,
                latest: LocalDay? = nil) {
        self._month = month
        self._selection = selection
        self.today = today
        self.weekStart = weekStart
        self.latest = latest
    }

    @Environment(\.touchSizes) private var touch
    private var cellHeight: CGFloat { touch ? MiraTheme.Metrics.Touch.monthCell : MiraTheme.Metrics.Touch.monthCellMac }

    private var cells: [LocalDay?] {
        let first = month.firstOfMonth
        let lead = (first.weekday.rawValue - weekStart.rawValue + 7) % 7
        let count = LocalDay.daysIn(month: first.month, year: first.year)
        return Array(repeating: nil, count: lead) + (0..<count).map { Optional(first.adding(days: $0)) }
    }

    public var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text("\(Labels.monthName(month.month)) \(String(month.year))")
                    .font(MiraTheme.Fonts.bodyStrong)
                    .foregroundStyle(MiraTheme.ink)
                Spacer()
                Button { month = month.addingClamped(months: -1) } label: { LineIcon(.chevL, size: 15).frame(width: 36, height: 32).contentShape(Rectangle()).hitArea() }
                    .accessibilityLabel("Previous month")
                Button { month = month.addingClamped(months: 1) } label: { LineIcon(.chevR, size: 15).frame(width: 36, height: 32).contentShape(Rectangle()).hitArea() }
                    .accessibilityLabel("Next month")
            }
            .buttonStyle(.plain)
            .foregroundStyle(MiraTheme.sub)

            // On a touch screen each day is a full column wide and 44 tall, rows touching, so
            // every tap lands on one day (build 14, 4.3); the Mac keeps its 30-point cells.
            let gap: CGFloat = touch ? 0 : 2
            let columns = Array(repeating: GridItem(.flexible(), spacing: gap), count: 7)
            LazyVGrid(columns: columns, spacing: gap) {
                ForEach(Weekday.ordered(from: weekStart), id: \.self) { w in
                    Text(w.initial).font(MiraTheme.Fonts.label).foregroundStyle(MiraTheme.faint)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, d in
                    if let d {
                        let late = latest.map { d > $0 } ?? false
                        Button { selection = d } label: {
                            Text("\(d.day)")
                                .font(MiraTheme.Fonts.callout)
                                .foregroundStyle(selection == d ? MiraTheme.paper : late ? MiraTheme.faint.opacity(0.5)
                                                 : d == today ? MiraTheme.accent : MiraTheme.ink)
                                .frame(maxWidth: .infinity, minHeight: cellHeight)
                                // The chosen day's circle: 34 on a touch screen, the cell's height on the Mac.
                                .background {
                                    if selection == d {
                                        Circle().fill(MiraTheme.ink)
                                            .frame(width: touch ? MiraTheme.Metrics.Touch.monthCircle : nil,
                                                   height: touch ? MiraTheme.Metrics.Touch.monthCircle : nil)
                                    }
                                }
                                // The whole cell takes the tap, not just the digit.
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(late)
                        .accessibilityLabel(Labels.day(d, today: today))
                    } else {
                        Color.clear.frame(height: cellHeight)
                    }
                }
            }
        }
        .padding(10)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
    }
}

extension AnyTransition {
    /// How an inline picker (a month, a time wheel) comes and goes: in with a slide, out at once,
    /// so a closing picker never lies unseen over the controls above it, taking their taps.
    public static var inlinePicker: AnyTransition {
        .asymmetric(insertion: .opacity.combined(with: .move(edge: .top)), removal: .identity)
    }
}

// MARK: - Birthday picker

/// A birthday: a month, then its day (Feb 29 allowed), no year needed. Not tied to this week,
/// because a birthday is a date in the year, not a day coming up. It reads as `DayPicker` does: None,
/// or a date that opens the months and days.
public struct BirthdayPicker: View {
    @Binding var birthday: MonthDay?
    @State private var month: Int
    @State private var open = false

    public init(birthday: Binding<MonthDay?>, today: LocalDay) {
        self._birthday = birthday
        self._month = State(initialValue: birthday.wrappedValue?.month ?? today.month)
    }

    private static let maxDays = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Side by side, or the date under None when both don't fit (component tests, build 10).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { noneChip; dateButton }
                VStack(alignment: .leading, spacing: 8) { noneChip; dateButton }
            }
            if open { calendar }
        }
        .sensoryFeedback(.selection, trigger: birthday)
    }

    private var noneChip: some View {
        ChipButton("None", isOn: birthday == nil) {
            birthday = nil
            open = false
        }
    }

    private var dateButton: some View {
        Button {
            if let birthday { month = birthday.month }
            open.toggle()
        } label: {
            HStack(spacing: 8) {
                LineIcon(.calendar, size: 14).foregroundStyle(MiraTheme.sub)
                Text(birthday.map { "\(Labels.monthName($0.month)) \($0.day)" } ?? "Pick a date")
                    .font(MiraTheme.Fonts.body)
                    .foregroundStyle(birthday == nil ? MiraTheme.faint : MiraTheme.ink)
                    .lineLimit(1)
                LineIcon(.chev, size: 12).foregroundStyle(MiraTheme.sub)
                    .rotationEffect(.degrees(open ? 180 : 0))
            }
            .padding(.horizontal, 12).frame(minHeight: 34)
            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
            .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).stroke(birthday != nil || open ? MiraTheme.ink.opacity(0.5) : MiraTheme.line))
            // Drawn 34 tall; a finger gets 44 (component tests, build 10).
            .hitArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Birthday")
        .accessibilityValue(birthday.map { "\(Labels.monthName($0.month)) \($0.day)" } ?? "None")
    }

    private var calendar: some View {
        VStack(alignment: .leading, spacing: 10) {
            let months = Array(repeating: GridItem(.flexible(), spacing: 6), count: 6)
            LazyVGrid(columns: months, spacing: 6) {
                ForEach(1...12, id: \.self) { m in
                    Button { withAnimation(MiraTheme.Motion.ease) { month = m } } label: {
                        Text(String(Labels.monthName(m).prefix(3)))
                            .font(MiraTheme.Fonts.inter(12.5).weight(month == m ? .semibold : .regular))
                            .foregroundStyle(month == m ? MiraTheme.paper : MiraTheme.ink)
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .background(month == m ? MiraTheme.ink : MiraTheme.card, in: Capsule())
                            .overlay(Capsule().strokeBorder(month == m ? .clear : MiraTheme.line))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Labels.monthName(m))
                    .accessibilityAddTraits(month == m ? .isSelected : [])
                }
            }
            let days = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
            LazyVGrid(columns: days, spacing: 2) {
                ForEach(1...Self.maxDays[month - 1], id: \.self) { d in
                    let on = birthday?.month == month && birthday?.day == d
                    Button { birthday = MonthDay(month: month, day: d, year: birthday?.year) } label: {
                        Text("\(d)")
                            .font(MiraTheme.Fonts.callout)
                            .foregroundStyle(on ? MiraTheme.paper : MiraTheme.ink)
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .background(on ? MiraTheme.ink : .clear, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(Labels.monthName(month)) \(d)")
                }
            }
        }
        .padding(12)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
    }
}

// MARK: - Time picker

/// The one way to pick a time: Apple's time wheel, in Mira's colours and on Mira's paper
/// (astrid, Dec 18). Sheets show the wheel inline; settings rows use the compact time button,
/// which opens the same wheel. The Mac uses its own field with steppers, on the same paper well
/// and at the same width. Minutes go in fives on every device: the binding rounds them.
public struct MiraTimePicker: View {
    public enum Style: Sendable { case wheel, compact }

    @Binding var minute: Int?
    let noneLabel: String?
    let style: Style
    @Environment(\.colorScheme) private var scheme

    public init(minute: Binding<Int?>, noneLabel: String? = TimeWords.noSetTime, style: Style = .wheel) {
        self._minute = minute
        self.noneLabel = noneLabel
        self.style = style
        Self.fiveMinuteSteps()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let noneLabel {
                HStack(spacing: 6) {
                    ChipButton(noneLabel, isOn: minute == nil) { withAnimation(MiraTheme.Motion.spring) { minute = nil } }
                    ChipButton(minute.map { Labels.time(minute: $0) } ?? "Pick a time…", isOn: minute != nil) {
                        if minute == nil { withAnimation(MiraTheme.Motion.spring) { minute = Self.nextHalfHour() } }
                    }
                }
            }
            if minute != nil || noneLabel == nil {
                picker.transition(.inlinePicker)
            }
        }
    }

    @ViewBuilder
    private var picker: some View {
        let wheel = DatePicker("Time", selection: date, displayedComponents: .hourAndMinute)
            .labelsHidden()
            .tint(MiraTheme.accent)
            .environment(\.colorScheme, scheme)
        #if os(macOS)
        switch style {
        case .compact:
            // A small field at the row's right edge, as the switches sit (5.96): not a wide bar.
            wheel.datePickerStyle(.stepperField).font(MiraTheme.Fonts.inter(14)).fixedSize()
        case .wheel:
            wheel.datePickerStyle(.stepperField).font(MiraTheme.Fonts.inter(14))
                .padding(.vertical, 10)
                .frame(maxWidth: 320)
                .frame(maxWidth: .infinity)
                .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
        }
        #elseif os(watchOS)
        wheel
        #else
        switch style {
        case .compact:
            // Its own width, so the label and the time share one line when they fit (5.54).
            wheel.datePickerStyle(.compact).fixedSize()
        case .wheel:
            wheel.datePickerStyle(.wheel)
                .frame(maxWidth: 320, maxHeight: 180)
                .clipped()
                .frame(maxWidth: .infinity)
                .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
        }
        #endif
    }

    /// The minute as a time today, for the wheel.
    private var date: Binding<Date> {
        Binding(
            get: {
                let m = minute ?? 9 * 60
                return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
            },
            set: { d in
                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                minute = Self.fives((c.hour ?? 0) * 60 + (c.minute ?? 0), from: minute)
            })
    }

    /// Rounds a picked minute to five, toward where it was going: the Mac's stepper moves one
    /// minute at a time, so 9:00 stepped up lands on 9:05 and stepped down on 8:55, never 9:07.
    /// Across midnight (23:55 up to 0:00) the short way round counts.
    static func fives(_ new: Int, from old: Int?) -> Int {
        guard new % 5 != 0 else { return new }
        let day = 24 * 60
        var delta = new - (old ?? new)
        if delta > day / 2 { delta -= day } else if delta < -day / 2 { delta += day }
        let down = new - new % 5
        let rounded = delta < 0 ? down : delta > 0 ? down + 5 : (new % 5 < 3 ? down : down + 5)
        return (rounded + day) % day
    }

    static func nextHalfHour(_ now: Date = Date()) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        let m = (c.hour ?? 9) * 60 + (c.minute ?? 0)
        return min(((m + 29) / 30) * 30, 23 * 60 + 30)
    }

    /// Fives, like Apple's own alarms and events. Every time wheel in Mira is this one.
    private static func fiveMinuteSteps() {
        #if os(iOS)
        UIDatePicker.appearance().minuteInterval = 5
        #endif
    }
}

// MARK: - Duration picker

public struct DurationPicker: View {
    @Binding var minutes: Int?
    /// When it starts: with it, "Ends at" sets any length by its end time (UX review W15).
    let start: Int?
    @State private var pickingEnd = false
    private static let options = [15, 30, 45, 60, 90, 120, 180, 240]

    public init(minutes: Binding<Int?>, start: Int? = nil) {
        self._minutes = minutes
        self.start = start
    }

    /// The chips offered: the presets, and the length it already has when that isn't one of
    /// them, in order, so a 20-minute task shows "20m" chosen instead of nothing (UI review 39).
    public static func choices(current: Int?) -> [Int] {
        guard let current, current > 0, !options.contains(current) else { return options }
        return (options + [current]).sorted()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FlowLayout {
                ForEach(Self.choices(current: minutes), id: \.self) { m in
                    ChipButton(Labels.duration(minutes: m), isOn: minutes == m) { minutes = m }
                }
            }
            if let start {
                Button {
                    withAnimation(MiraTheme.Motion.ease) { pickingEnd.toggle() }
                } label: {
                    Text(minutes.map { "Ends at " + Labels.time(minute: EndTime.end(start: start, minutes: $0)) } ?? "Pick an end time")
                        .font(MiraTheme.Fonts.inter(13.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                        .hitArea()
                }
                .buttonStyle(.plain)
                if pickingEnd {
                    MiraTimePicker(minute: Binding(get: { minutes.map { EndTime.end(start: start, minutes: $0) } },
                                                   set: { end in minutes = end.map { EndTime.minutes(start: start, end: $0) } }),
                                   noneLabel: nil)
                }
            }
        }
    }
}

// MARK: - Repeat picker

public struct RepeatPicker: View {
    @Binding var rule: RepeatRule?
    let start: LocalDay
    let today: LocalDay
    @State private var showCustom = false
    @State private var showUntil = false

    public init(rule: Binding<RepeatRule?>, start: LocalDay, today: LocalDay) {
        self._rule = rule
        self.start = start
        self.today = today
    }

    private var freq: RepeatRule.Frequency { rule?.freq ?? .none }

    private func preset(_ f: RepeatRule.Frequency) {
        rule = f == .none ? nil : RepeatRule(freq: f, days: f == .weekly ? [start.weekday] : [], until: rule?.until)
        showCustom = false
    }

    private func edit(_ change: (inout RepeatRule) -> Void) {
        var r = rule ?? RepeatRule(freq: .custom, every: 1, unit: .week, days: [start.weekday])
        r.freq = .custom
        change(&r)
        r.days.sort()
        rule = r
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FlowLayout {
                ChipButton("Once", isOn: freq == .none) { preset(.none) }
                ChipButton("Daily", isOn: freq == .daily) { preset(.daily) }
                ChipButton("Weekdays", isOn: freq == .weekdays) { preset(.weekdays) }
                ChipButton("Weekly", isOn: freq == .weekly) { preset(.weekly) }
                ChipButton("Monthly", isOn: freq == .monthly) { preset(.monthly) }
                ChipButton("Custom…", isOn: freq == .custom || showCustom) {
                    withAnimation(MiraTheme.Motion.spring) {
                        showCustom.toggle()
                        if showCustom && freq != .custom { edit { _ in } }
                    }
                }
                // With the choices, not alone on a line under them (UI review 40).
                if freq != .none {
                    ChipButton(rule?.until.map { "Until " + Labels.day($0, today: today) } ?? "Ends…",
                               isOn: rule?.until != nil || showUntil) {
                        withAnimation(MiraTheme.Motion.spring) { showUntil.toggle() }
                    }
                    if rule?.until != nil {
                        ChipButton("Never ends") { rule?.until = nil; showUntil = false }
                    }
                }
            }

            if showCustom || freq == .custom {
                VStack(alignment: .leading, spacing: 8) {
                    // Wraps on a small iPhone or with large text.
                    FlowLayout(spacing: 8) {
                        Text("Every").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                            .frame(minHeight: MiraTheme.Metrics.controlHeight)
                        StepChip(value: rule?.every ?? 1) { n in edit { $0.every = max(1, n) } }
                        ForEach(RepeatRule.Unit.allCases, id: \.self) { u in
                            ChipButton((rule?.every ?? 1) > 1 ? u.rawValue + "s" : u.rawValue,
                                       isOn: rule?.unit == u) { edit { $0.unit = u } }
                        }
                    }
                    if rule?.unit == .week {
                        // "on" beside the days, or above them when the row doesn't fit (component
                        // tests, build 10: the seventh day ran past a small phone's edge).
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 4) { onWord; weekdays }
                            VStack(alignment: .leading, spacing: 4) { onWord; weekdays }
                        }
                    }
                }
                .padding(10)
                .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
            }

            if freq != .none {
                if showUntil {
                    DayPicker(day: Binding(get: { rule?.until }, set: { rule?.until = $0 }),
                              today: today, noneLabel: nil)
                }
            }

            // Only where the chips don't already say it: "Daily" needs no "Every day" under it.
            if rule?.repeats == true, freq == .custom {
                Text(Labels.repeatRule(rule, today: today))
                    .font(MiraTheme.Fonts.caption)
                    .foregroundStyle(MiraTheme.sub)
            }
        }
    }
}

extension RepeatPicker {
    private var onWord: some View { Text("on").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub) }

    private var weekdays: some View {
        HStack(spacing: 4) {
            ForEach(Weekday.allCases, id: \.self) { w in
                let on = rule?.days.contains(w) == true
                Button {
                    edit { r in
                        if on { r.days.removeAll { $0 == w } } else { r.days.append(w) }
                        if r.days.isEmpty { r.days = [start.weekday] }
                    }
                } label: {
                    Text(w.initial)
                        .font(MiraTheme.Fonts.caption)
                        .foregroundStyle(on ? MiraTheme.paper : MiraTheme.chipInk)
                        .frame(width: 26, height: 26)
                        .background(on ? MiraTheme.ink : MiraTheme.chip, in: Circle())
                        // To the next circle each way, and 44 tall.
                        .hitArea(minWidth: 30)
                }
                .buttonStyle(PressScale())
                .accessibilityLabel(w.short)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// A number with minus and plus, built from chips.
struct StepChip: View {
    let value: Int
    let change: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button { change(value - 1) } label: { Image(systemName: "minus").frame(width: 30, height: MiraTheme.Metrics.controlHeight).contentShape(Rectangle()).hitArea(minWidth: 30) }
                .disabled(value <= 1)
                .accessibilityLabel("Fewer")
            Text("\(value)").font(MiraTheme.Fonts.bodyStrong).frame(minWidth: 22)
                .contentTransition(.numericText())
            Button { change(value + 1) } label: { Image(systemName: "plus").frame(width: 30, height: MiraTheme.Metrics.controlHeight).contentShape(Rectangle()).hitArea(minWidth: 30) }
                .accessibilityLabel("More")
        }
        .buttonStyle(.plain)
        .foregroundStyle(MiraTheme.ink)
        .background(MiraTheme.chip, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityValue("\(value)")
    }
}
