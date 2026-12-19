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
    /// Her Claude key's one-line lead, when it's on; every number in it is Mira's own.
    @State private var lead: String?

    var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        if today == session.today, session.preferences.proactivity != .quiet, dismissedISO != today.iso,
           let plan = plan() {
            Card(warm: true) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Plan my day").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                    Spacer()
                    Text("\(plan.open) things, room for about \(plan.room)")
                        .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                }
                if let lead {
                    Text(lead).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("DO THESE FIRST").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.3).foregroundStyle(MiraTheme.faint)
                    ForEach(Array(plan.keep.enumerated()), id: \.element.id) { i, t in
                        Text("\(i + 1). \(t.title)").font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("COULD MOVE").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.3).foregroundStyle(MiraTheme.faint)
                    ForEach(plan.moves, id: \.id) { m in
                        HStack(spacing: 6) {
                            Text(m.title).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            Spacer(minLength: 4)
                            Text("→ \(Labels.day(m.to, today: today))").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                                .fixedSize()
                        }
                    }
                }
                HStack(spacing: 10) {
                    Button(plan.moves.count == 1 ? "Move it" : "Move them") {
                        session.perform { $0.apply(plan.moves) }
                    }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    Button("Not now") { withAnimation(MiraTheme.Motion.ease) { dismissedISO = today.iso } }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("Plan my day")
            .task(id: "\(plan.open)|\(plan.room)|\(plan.keep.map(\.title))") {
                lead = await CloudSentence.planMyDay(open: plan.open, room: plan.room, first: plan.keep.map(\.title), cloud: session.cloud)
            }
        }
    }

    private func plan() -> DayPlanner.Plan? {
        let calendar = calendarEvents(connections, today).compactMap { e -> Range<Int>? in
            guard let s = e.startMinute else { return nil }
            return s..<min(1440, s + max(15, e.durationMinutes ?? 60))
        }
        return session.queries.planMyDay(on: today, now: session.minuteNow(), awake: session.preferences.awake,
                                         calendar: calendar, weekStart: session.weekStart)
    }
}
