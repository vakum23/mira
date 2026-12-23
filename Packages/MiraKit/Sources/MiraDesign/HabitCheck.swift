import SwiftUI
import MiraCore
import MiraModel
import MiraDomain

// The one habit circle (build 13, spec 1.10 and 1.6). astrid, Dec 22: "I have to actually hit log
// it to log the habit, why can't I just click the circle". Every page that shows a habit's circle
// draws this one control, so the circle always does the same thing:
// - tap: a check ticks or unticks that day, an amount adds its quick step; the shared toast with
//   Undo, a light tap felt, and the ring fills;
// - long press on an amount: the day's total, typed (`DayTotalSheet`);
// - a rest day or a day still to come has no circle at all, only a flat dash: an empty circle that
//   ignores a tap was the bug;
// - a habit Apple Health fills shows its ring and opens the habit, since there's nothing to tick.
// Tapping the habit's name opens it; that stays with each page.

/// A habit's circle for one day: the control every page uses.
public struct HabitCheck: View {
    /// Whose colours it wears: Vision's rings on Habits and the habit page, Today's warm disc on
    /// Today and Calendar. The behaviour is the same.
    public enum Look: Sendable { case vision, today }

    let habit: Habit
    let day: LocalDay
    let size: CGFloat
    let look: Look
    /// Shows the day's amount ("12", "1.2k") or a weekly count ("2/3") inside a larger ring.
    let showsCount: Bool
    /// Where a Health habit's circle goes, and nothing else: its name already opens it elsewhere.
    let open: (() -> Void)?
    @Environment(MiraSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var taps = 0
    @State private var editing = false
    /// Set by a long press, so the tap that ends it doesn't also add a step.
    @State private var held = false

    public init(habit: Habit, day: LocalDay, size: CGFloat = 32, look: Look = .vision, showsCount: Bool = false,
                open: (() -> Void)? = nil) {
        self.habit = habit
        self.day = day
        self.size = size
        self.look = look
        self.showsCount = showsCount
        self.open = open
    }

    public var body: some View {
        let _ = session.revision
        let mark = session.queries.mark(of: habit, on: day, today: session.today, weekStart: session.weekStart)
        Group {
            switch mark {
            case .rest, .future:
                HabitDash(size: size)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Self.spoken(habit, mark: mark, today: session.today))
            case .health:
                if let open {
                    Button(action: open) { face(mark).hitArea() }
                        .buttonStyle(PressScale())
                        .accessibilityLabel("Open \(habit.title)")
                        .accessibilityValue(Self.spoken(habit, mark: mark, today: session.today))
                } else {
                    face(mark)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Self.spoken(habit, mark: mark, today: session.today))
                }
            case .open, .done:
                Button {
                    if held { held = false; return }
                    taps += 1
                    session.tapHabit(habit, on: day)
                } label: {
                    face(mark)
                        .contentShape(Circle().inset(by: -Check.reach(size)))
                        .modifier(ReachReport(outset: Check.reach(size)))
                }
                .buttonStyle(PressScale())
                .simultaneousGesture(LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                    guard habit.rhythm.isAmount else { return }
                    held = true
                    editing = true
                })
                .sensoryFeedback(.impact(weight: .light), trigger: taps)
                .accessibilityLabel(Self.actionLabel(habit, mark: mark))
                .accessibilityValue(Self.spoken(habit, mark: mark, today: session.today))
                .accessibilityAddTraits(mark == .done ? [.isSelected] : [])
                .accessibilityActions {
                    if habit.rhythm.isAmount { Button("Set the day’s total") { editing = true } }
                }
            }
        }
        .frame(width: size, height: size)
        .sheet(isPresented: $editing) { DayTotalSheet(habit: habit, day: day) }
    }

    @ViewBuilder
    private func face(_ mark: HabitMark) -> some View {
        let s = size / 38
        let (progress, met): (Double, Bool) = {
            switch mark {
            case .open(let p): return (p, false)
            case .done: return (1, true)
            case .health(let p, let m): return (p, m)
            default: return (0, false)
            }
        }()
        let line = max(2.4, 3 * s)
        ZStack {
            Circle().stroke(look == .today ? MiraTheme.Today.habitTrack : MiraTheme.Vision.track, lineWidth: line)
                .padding(4 * s)
            if progress > 0 {
                Circle().trim(from: 0, to: min(1, progress))
                    .stroke(look == .today ? MiraTheme.Today.habitFill : MiraTheme.Vision.fill,
                            style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90)).padding(4 * s)
                    .animation(reduceMotion ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.6), value: progress)
            }
            if met && !habit.rhythm.isAmount {
                if look == .today {
                    Circle().fill(MiraTheme.Today.habitDisc).padding(7 * s)
                        .transition(.scale.combined(with: .opacity))
                }
                TickShape().stroke(look == .today ? MiraTheme.Today.habitTick : MiraTheme.Vision.fill,
                                   style: StrokeStyle(lineWidth: max(2, 2.2 * s), lineCap: .round, lineJoin: .round))
                    .padding(13 * s)
            } else if showsCount, let c = Self.count(habit, on: day, session: session) {
                Text(c).font(MiraTheme.Fonts.serif(max(11, 20 * size / 72))).foregroundStyle(MiraTheme.ink)
                    .lineLimit(1).minimumScaleFactor(0.5).padding(10 * s)
            } else if case .health = mark, !met {
                // Mira reads it: a small pulse line, so it never looks like a circle left to tick.
                SVGPath("M15 24l2-4 3 2 3-6", viewBox: CGRect(x: 0, y: 0, width: 38, height: 38))
                    .stroke(MiraTheme.faint, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : MiraTheme.Motion.pop, value: met)
    }

    /// "12", "1.2k" for an amount, "2/3" for a weekly count; nil when there's nothing to say.
    static func count(_ habit: Habit, on day: LocalDay, session: MiraSession) -> String? {
        switch habit.rhythm {
        case .amountPerDay:
            let v = session.queries.total(of: habit, on: day)
            return v >= 1000 ? String(format: "%.1fk", v / 1000) : v > 0 ? Labels.number(v) : nil
        case .timesPerWeek(let n):
            let st = session.queries.stats(for: habit, today: day, weekStart: session.weekStart)
            return "\(st.weekMet)/\(n)"
        default:
            return nil
        }
    }

    /// What VoiceOver says the circle does: "Mark Read done", "Mark Read not done", "Add 4
    /// glasses to Water".
    public static func actionLabel(_ habit: Habit, mark: HabitMark) -> String {
        if let step = habit.rhythm.quickStep {
            return "Add \(HabitTapWords.added(step, unit: habit.unit).dropFirst()) to \(habit.title)"
        }
        return mark == .done ? "Mark \(habit.title) not done" : "Mark \(habit.title) done"
    }

    /// How the day stands, in words: "done", "not done", "rest day, next Fri", "not yet".
    public static func spoken(_ habit: Habit, mark: HabitMark, today: LocalDay) -> String {
        switch mark {
        case .done: return "done"
        case .open: return "not done"
        case .future: return "\(habit.title), not yet"
        case .rest(let next): return "\(habit.title), rest day\(next.map { ", next \($0.weekday.fullName)" } ?? "")"
        case .health(_, let met): return met ? "done, from Apple Health" : "from Apple Health"
        }
    }
}

/// The flat dash a rest day or a day to come shows in place of a circle: nothing to press.
public struct HabitDash: View {
    let size: CGFloat
    public init(size: CGFloat) { self.size = size }
    public var body: some View {
        Capsule().fill(MiraTheme.faint.opacity(0.55))
            .frame(width: max(8, size * 0.36), height: max(2, size * 0.06))
            .frame(width: size, height: size)
    }
}

/// The long-press menu items a habit row adds for its day: "Log anyway" on a rest day, and the
/// day's total for an amount. Put inside the row's own `contextMenu`.
public struct HabitMenuItems: View {
    let habit: Habit
    let day: LocalDay
    let editTotal: () -> Void
    @Environment(MiraSession.self) private var session
    public init(habit: Habit, day: LocalDay, editTotal: @escaping () -> Void) {
        self.habit = habit
        self.day = day
        self.editTotal = editTotal
    }
    public var body: some View {
        let mark = session.queries.mark(of: habit, on: day, today: session.today, weekStart: session.weekStart)
        if case .rest = mark, habit.source == .manual {
            Button("Log anyway") { session.logHabitAnyway(habit, on: day) }
        }
        if habit.rhythm.isAmount, habit.source == .manual, mark != .future {
            Button("Set the day’s total…", action: editTotal)
        }
    }
}

extension View {
    /// A habit row's long-press menu: "Log anyway" on a rest day, the day's total for an amount,
    /// then `more` (the row's moves). Leaves the row alone when there's nothing to offer.
    public func habitMenu<More: View>(_ habit: Habit, day: LocalDay, @ViewBuilder more: () -> More = { EmptyView() }) -> some View {
        modifier(HabitMenu(habit: habit, day: day, more: more()))
    }
}

private struct HabitMenu<More: View>: ViewModifier {
    let habit: Habit
    let day: LocalDay
    let more: More
    @State private var editing = false
    func body(content: Content) -> some View {
        #if os(watchOS)
        content
        #else
        content
            .contextMenu {
                HabitMenuItems(habit: habit, day: day) { editing = true }
                more
            }
            .sheet(isPresented: $editing) { DayTotalSheet(habit: habit, day: day) }
        #endif
    }
}

