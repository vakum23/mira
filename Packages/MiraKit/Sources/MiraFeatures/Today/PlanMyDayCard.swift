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
                PlanMyDayContent(plan: plan, today: today, move: { PlanMyDay.accept(plan, session) }, notNow: {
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
    static func accept(_ plan: DayPlanner.Plan, _ session: MiraSession) -> UUID {
        session.performFromAsk(why: "You said yes to Plan my day") { $0.apply(plan.moves) }
    }
}

/// What the Plan my day card says, on Today and in Ask: the three to do first, what could move
/// and where, then Move them or Not now.
struct PlanMyDayContent: View {
    let plan: DayPlanner.Plan
    let today: LocalDay
    let move: () -> Void
    let notNow: () -> Void
    @Environment(MiraSession.self) private var session
    /// Her Claude key's one-line lead, when it's on; every number in it is Mira's own.
    @State private var lead: String?

    private func moveRow(_ m: DayPlanner.Move) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(m.title).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(2)
            Spacer(minLength: 4)
            Text("→ \(Labels.day(m.to, today: today))").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                .fixedSize()
        }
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
                Button(plan.moves.count == 1 ? "Move it" : "Move them", action: move)
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                Button("Not now", action: notNow)
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            }
        }
        .task(id: "\(plan.open)|\(plan.room)|\(plan.keep.map(\.title))") {
            lead = await CloudSentence.planMyDay(open: plan.open, room: plan.room, first: plan.keep.map(\.title), cloud: session.cloud)
        }
    }
}
