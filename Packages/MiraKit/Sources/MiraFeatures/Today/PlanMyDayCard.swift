import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign
import MiraServices

/// Plan my day (Design/feedback/smarter-mira.md): shows only when today holds more than fits,
/// with the three to do first and what could go to a lighter day this week. Nothing moves
/// until she taps Move them, and one Undo puts it all back. Quiet proactivity never shows it;
/// "Not now" hides it for the day.
struct PlanMyDayCard: View {
    let today: LocalDay
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @AppStorage("MiraPlanDismissed") private var dismissedISO = ""

    var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        if today == session.today, session.preferences.proactivity != .quiet, dismissedISO != today.iso,
           let plan = PlanMyDay.plan(session, connections) {
            Card(warm: true) {
                PlanMyDayContent(plan: plan, today: today, move: { PlanMyDay.accept(plan, $0, session) }, notNow: {
                    withAnimation(MiraTheme.Motion.ease) { dismissedISO = today.iso }
                    session.show(Undo("Plan my day hidden") { dismissedISO = "" })
                })
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("Plan my day")
        }
    }
}

/// The plan Today's card and Ask share, and what saying yes to it does.
@MainActor
enum PlanMyDay {
    static func plan(_ session: MiraSession, _ connections: Connections?) -> DayPlanner.Plan? {
        session.queries.planMyDay(on: session.today, now: session.minuteNow(), awake: session.preferences.awake,
                                  events: calendarEvents(connections, session.today), weekStart: session.weekStart)
    }

    /// Moves what she agreed to, with its Undo in the toast and in What Mira did. Returns its row there.
    @discardableResult
    static func accept(_ plan: DayPlanner.Plan, _ choices: [UUID: PlanChoice] = [:], _ session: MiraSession) -> UUID {
        session.performFromAsk(why: "You said yes to Plan my day") { $0.apply(plan.moves, choices: choices) }
    }
}

/// What the Plan my day card says, on Today and in Ask: the three to do first, what could move
/// and where, then Move them or Not now.
struct PlanMyDayContent: View {
    let plan: DayPlanner.Plan
    let today: LocalDay
    /// Moves what she chose: each row to its day, kept, or let go.
    let move: ([UUID: PlanChoice]) -> Void
    let notNow: () -> Void
    @Environment(MiraSession.self) private var session
    /// Her Claude key's one-line lead, when it's on; every number in it is Mira's own.
    @State private var lead: String?
    /// Her choice per row; a row she leaves alone goes where Mira planned (UX review W4).
    @State private var choices: [UUID: PlanChoice] = [:]
    @State private var picking: PickDay?

    struct PickDay: Identifiable { let id: UUID; let title: String; var day: LocalDay? }

    private func choice(_ m: DayPlanner.Move) -> PlanChoice { choices[m.id] ?? .move(m.to) }

    private func moveRow(_ m: DayPlanner.Move) -> some View {
        let c = choice(m)
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(m.title).font(MiraTheme.Fonts.serif(15))
                .foregroundStyle(c == .keep || c == .letGo ? MiraTheme.sub : MiraTheme.ink)
                .strikethrough(c == .letGo, color: MiraTheme.sub)
                .lineLimit(2)
            Spacer(minLength: 4)
            Menu {
                Button("Keep it today") { set(m, .keep) }
                Button("Move to \(Labels.day(m.to, today: today))") { set(m, .move(m.to)) }
                Button("Pick a day…") { picking = PickDay(id: m.id, title: m.title, day: { if case .move(let d) = c { d } else { m.to } }()) }
                Button("Let it go", role: .destructive) { set(m, .letGo) }
            } label: {
                HStack(spacing: 4) {
                    Text(label(c)).font(MiraTheme.Fonts.inter(12).weight(.semibold))
                    LineIcon(.chev, size: 10)
                }
                .foregroundStyle(c == .keep ? MiraTheme.sub : MiraTheme.accentInk)
                .padding(.horizontal, 8).frame(minHeight: 30)
                .background(MiraTheme.paper2, in: Capsule())
                .fixedSize()
                .contentShape(Rectangle())
            }
            .menuStyle(.button).buttonStyle(.plain)
            .accessibilityLabel("\(m.title): \(label(c))")
            .accessibilityHint("Choose to keep it today, move it, or let it go")
        }
    }

    private func label(_ c: PlanChoice) -> String {
        switch c {
        case .keep: "stays today"
        case .move(let d): "→ \(Labels.day(d, today: today))"
        case .letGo: "let go"
        }
    }

    private func set(_ m: DayPlanner.Move, _ c: PlanChoice) {
        withAnimation(MiraTheme.Motion.ease) { choices[m.id] = c }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FlowLayout(spacing: 10) {
                Text("Plan my day").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                Text("\(plan.open) things, room for about \(plan.room)")
                    .font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
            }
            if let lead {
                Text(lead).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Kicker("Do these first")
                ForEach(Array(plan.keep.enumerated()), id: \.element.id) { i, t in
                    Text("\(i + 1). \(t.title)").font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Kicker("Could move")
                let list = FullDay.split(plan.moves, limit: 4)
                ForEach(list.first, id: \.id, content: moveRow)
                if !list.rest.isEmpty {
                    FoldSection("More that could move", id: "today.plan.moves", count: list.rest.count) {
                        VStack(alignment: .leading, spacing: 4) { ForEach(list.rest, id: \.id, content: moveRow) }
                    }
                }
            }
            HStack(spacing: 10) {
                let n = PlanChoices.changes(plan.moves, choices)
                Button(n == plan.moves.count ? (n == 1 ? "Move it" : "Move them") : "Do these \(n)") { move(choices) }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    .disabled(n == 0)
                Button("Not now", action: notNow)
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            }
        }
        .sheet(item: $picking) { p in
            PlanDaySheet(title: p.title, day: p.day, today: today, weekStart: session.weekStart) { d in
                if let d { withAnimation(MiraTheme.Motion.ease) { choices[p.id] = .move(d) } }
            }
        }
        .task(id: "\(plan.open)|\(plan.room)|\(plan.keep.map(\.title))") {
            lead = await CloudSentence.planMyDay(open: plan.open, room: plan.room, first: plan.keep.map(\.title), cloud: session.cloud)
        }
    }
}

/// Picks one row's day with the shared day picker; Move and Cancel always in sight.
private struct PlanDaySheet: View {
    let title: String
    @State var day: LocalDay?
    let today: LocalDay
    let weekStart: Weekday
    let done: (LocalDay?) -> Void
    @Environment(\.dismiss) private var dismiss

    init(title: String, day: LocalDay?, today: LocalDay, weekStart: Weekday, done: @escaping (LocalDay?) -> Void) {
        self.title = title
        self._day = State(initialValue: day)
        self.today = today
        self.weekStart = weekStart
        self.done = done
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SheetHeader("Move \(title)")
            ScrollView { DayPicker(day: $day, today: today, noneLabel: nil, weekStart: weekStart, startsOpen: true) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost))
                Button("Move") { done(day); dismiss() }.buttonStyle(MiraButtonStyle(kind: .dark)).disabled(day == nil)
            }
        }
        .miraSheet(.medium)
    }
}
