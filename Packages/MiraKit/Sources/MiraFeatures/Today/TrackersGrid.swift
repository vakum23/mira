import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// Today's living tracker widgets. Health-backed trackers read Apple Health when it's
/// connected; otherwise they show what was logged by hand. Nothing from Health is stored.
struct TrackersGrid: View {
    let today: LocalDay
    let columns: Int
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @State private var health: [HealthMetric: Double] = [:]

    var body: some View {
        let _ = session.revision
        let trackers = session.queries.trackers().filter { $0.placement == .today }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) {
            ForEach(trackers, id: \.id) { t in
                tile(t)
            }
        }
        .miraEntrance(delay: 0.12)
        .task(id: "\(today.iso)-\(session.revision)-\(connections?.revision ?? 0)") { await readHealth(trackers) }
    }

    private func readHealth(_ trackers: [Tracker]) async {
        guard let source = connections?.health, source.isAvailable else { return }
        var out: [HealthMetric: Double] = [:]
        for t in trackers where t.readsHealth {
            guard let metric = HealthMetric(tracker: t.kind) else { continue }
            if let v = await source.value(metric, on: today) { out[metric] = v }
        }
        health = out
    }

    /// The day's value: Health's reading when there is one, else what was logged.
    private func reading(of t: Tracker) -> Double {
        let logged = t.total(on: today)
        guard t.readsHealth, let metric = HealthMetric(tracker: t.kind), let h = health[metric] else { return logged }
        return metric == .sleepMinutes ? h / 60 : h
    }

    @ViewBuilder
    private func tile(_ t: Tracker) -> some View {
        let value = reading(of: t)
        switch t.kind {
        case .water:
            let goal = t.goal ?? 8
            TrackerTile(name: "Water", value: "\(Int(value))", goal: "of \(Int(goal))", tint: MiraTheme.Tracker.water,
                        actionLabel: "+ Glass", action: { session.perform { $0.log(t, on: today, value: 1) } }) {
                HabitRing(progress: value / goal, tint: MiraTheme.Tracker.water, lineWidth: 6).frame(width: 52, height: 52)
            }
        case .steps:
            let goal = t.goal ?? 15_000
            TrackerTile(name: "Steps", value: Int(value).formatted(), goal: "of \(Int(goal).formatted())",
                        note: value >= goal ? "goal reached" : "\(Int(goal - value).formatted()) to go",
                        tint: MiraTheme.Tracker.steps,
                        actionLabel: "+1,500", action: { session.perform { $0.log(t, on: today, value: 1_500) } }) {
                HabitRing(progress: value / goal, tint: MiraTheme.Tracker.steps, lineWidth: 6).frame(width: 52, height: 52)
            }
        case .mindful:
            let goal = t.goal ?? 20
            TrackerTile(name: "Mindful", value: "\(Int(value))", goal: "of \(Int(goal))m",
                        note: value >= goal ? "done today" : nil, tint: MiraTheme.Tracker.mindful,
                        actionLabel: "+2 min", action: { session.perform { $0.log(t, on: today, value: 2) } }) {
                Orb(size: 40)
            }
        case .sleep:
            let goal = t.goal ?? 8
            TrackerTile(name: "Sleep", value: value > 0 ? Labels.duration(minutes: Int(value * 60)) : "—",
                        goal: "goal \(Int(goal))h", tint: MiraTheme.Tracker.sleep, art: {
                HabitRing(progress: value / goal, tint: MiraTheme.Tracker.sleep, lineWidth: 6).frame(width: 52, height: 52)
            })
        case .mood:
            MoodTile(tracker: t, today: today)
        case .countdown:
            let days = t.targetDay.map { today.days(until: $0) } ?? 0
            TrackerTile(name: t.name, value: "\(max(0, days))", goal: days == 1 ? "day" : "days", tint: MiraTheme.accent)
        case .reading, .watching, .custom:
            TrackerTile(name: t.name.capitalizedFirst, value: "\(Int(value))", goal: t.unit, tint: MiraTheme.sub,
                        actionLabel: "+1", action: { session.perform { $0.log(t, on: today, value: 1) } })
        }
    }
}

/// Pick a face; the tile shows the last pick of the day.
struct MoodTile: View {
    let tracker: Tracker
    let today: LocalDay
    @Environment(MiraSession.self) private var session

    static let faces: [(String, String, Double)] = [
        ("anxious", "😣", 1), ("tired", "😔", 2), ("okay", "😐", 3), ("calm", "🙂", 4), ("happy", "😄", 5),
    ]

    var body: some View {
        let latest = tracker.latest(on: today)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Mood").font(MiraTheme.Fonts.calloutStrong).foregroundStyle(MiraTheme.Tracker.mood)
                Spacer()
                Text(latest?.label ?? "").font(MiraTheme.Fonts.numberSmall).foregroundStyle(MiraTheme.ink)
            }
            HStack(spacing: 4) {
                ForEach(Self.faces, id: \.0) { word, face, value in
                    Button {
                        session.perform { $0.log(tracker, on: today, value: value, label: word) }
                    } label: {
                        Text(face)
                            .font(.title3)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .background(latest?.label == word ? MiraTheme.accentSoft : .clear, in: Circle())
                    }
                    .buttonStyle(PressScale())
                    .accessibilityLabel(word)
                }
            }
        }
        .padding(14)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius, style: .continuous))
        .miraCardShadow()
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
