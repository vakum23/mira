import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

// How a project shows in a list: what it is, where it sits, how far along, and when it's due.
// Never its milestones or its next task: those are on its page (astrid, Dec 21: "I don't want to
// be able to see my milestones and tasks like that in my projects previews").

/// Each area's colour, for its dot. The same area has the same colour wherever it shows.
enum AreaTone {
    private static let all: [Color] = [
        MiraTheme.Tracker.reading, MiraTheme.Tracker.steps, MiraTheme.Tracker.game, MiraTheme.Tracker.watching,
        MiraTheme.accent, MiraTheme.Tracker.sleep, MiraTheme.Tracker.water, MiraTheme.Tracker.mindful,
    ]

    static func color(_ area: Area?, _ tones: [UUID: Int]) -> Color? {
        guard let area, let n = tones[area.id] else { return nil }
        return all[n % all.count]
    }

    /// Kept equal to `AreaToneCount.count`, which the domain colours by.
    static var count: Int { all.count }
}

/// A thin bar of how far along a project is. It doesn't grow in: rows that move as they scroll into
/// view look late.
struct ThinBar: View {
    let fraction: Double
    var body: some View {
        Capsule().fill(MiraTheme.Vision.barTrack)
            .frame(height: 3)
            .overlay {
                GeometryReader { g in
                    Capsule().fill(MiraTheme.Vision.fill).frame(width: g.size.width * min(1, max(0, fraction)))
                }
            }
            .accessibilityHidden(true)
    }
}

enum ProjectWords {
    /// Its status when it's resting: "paused", "finished Dec 12". Empty otherwise; a deadline is
    /// drawn by `DeadlinePaceLine`, with its mark.
    static func aside(_ p: Project, today: LocalDay) -> String {
        if p.status == .done { return p.finishedAt.map { "finished \($0.formatted(.dateTime.month(.abbreviated).day()))" } ?? "finished" }
        if p.status == .paused || p.status == .someday { return p.status.rawValue }
        return ""
    }

    /// One label for the whole row. The title alone when there's nothing else to say.
    static func spoken(_ p: Project, _ prog: ProjectProgress, today: LocalDay) -> String {
        var parts = [p.title.withoutDoneMark]
        if p.status != .done, !prog.isEmpty { parts.append("\(Int((prog.fraction * 100).rounded())) percent done") }
        let a = aside(p, today: today)
        if !a.isEmpty { parts.append(a) }
        else if let due = p.deadline { parts.append(DeadlineWords.spoken(due: due, hard: p.deadlineKind == .hard, today: today)) }
        return parts.joined(separator: ", ")
    }
}

/// A project in a list: its whole title over up to two lines, its area's dot, its deadline under
/// the title and a thin bar.
struct ProjectRow: View {
    let project: Project
    /// The area's dot; nil for a project with no area.
    var dot: Color? = nil
    let open: () -> Void
    @Environment(MiraSession.self) private var session
    private let size = RowDensity.compact

    var body: some View {
        let prog = session.queries.progress(of: project)
        let aside = ProjectWords.aside(project, today: session.today)
        let done = project.status == .done
        Button(action: open) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: size.gap) {
                    if let dot { Circle().fill(dot).frame(width: 7, height: 7).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 2 } }
                    VStack(alignment: .leading, spacing: 2) {
                        EmojiTitle(project.title).font(MiraTheme.Fonts.serif(size.title))
                            .foregroundStyle(done ? MiraTheme.pencil : MiraTheme.ink)
                            .strikethrough(done, color: MiraTheme.sub)
                            .lineLimit(2).multilineTextAlignment(.leading)
                        // Under the full-width title: its date and "14 of 18", never beside it (Dec 21).
                        FlowRow(spacing: 8) {
                            if aside.isEmpty, let due = project.deadline {
                                // The one deadline rule: "hard deadline" in words, a soft one only its mark.
                                DeadlinePaceLine(due: due, kind: project.deadlineKind ?? .soft, today: session.today)
                            } else if !aside.isEmpty {
                                Text(aside).font(MiraTheme.Fonts.inter(size.note)).foregroundStyle(MiraTheme.sub)
                                    .multilineTextAlignment(.leading)
                            }
                            if !done, prog.total > 0 {
                                Text("\(prog.done) of \(prog.total)").font(MiraTheme.Fonts.inter(size.note)).foregroundStyle(MiraTheme.faint)
                                    .monospacedDigit().fixedSize()
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    LineIcon(.chevR, size: 12).foregroundStyle(MiraTheme.faint)
                }
                // The track only once there's some progress to show (UI review 34).
                if prog.fraction > 0 && project.status == .active {
                    ThinBar(fraction: prog.fraction).padding(.leading, dot == nil ? 0 : 7 + size.gap)
                }
            }
            .padding(.vertical, size.vertical)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ProjectWords.spoken(project, prog, today: session.today))
        .accessibilityAddTraits(.isButton)
        // Drag it onto an area to file it there.
        .draggable(VisionDrag.payload(project))
    }
}

/// A project in focus: title, area, deadline and a thin bar, warm when it's due within two weeks.
struct FocusProjectCard: View {
    let project: Project
    var dot: Color? = nil
    let open: () -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let prog = session.queries.progress(of: project)
        let soon = project.deadline.map { (0...14).contains(session.today.days(until: $0)) } ?? false
        Button(action: open) {
            VStack(alignment: .leading, spacing: 8) {
                EmojiTitle(project.title).font(MiraTheme.Fonts.serifItalic(21)).foregroundStyle(MiraTheme.ink)
                    .lineLimit(3).multilineTextAlignment(.leading)
                if let area = project.liveArea?.name {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        // The area's own emoji, or its dot, never both.
                        if area.leadingEmoji == nil, let dot { Circle().fill(dot).frame(width: 7, height: 7) }
                        EmojiTitle(area).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                            .lineLimit(2).multilineTextAlignment(.leading)
                    }
                }
                if let due = project.deadline {
                    DeadlinePaceLine(due: due, kind: project.deadlineKind ?? .soft, today: session.today)
                }
                Spacer(minLength: 0)
                if !prog.isEmpty { ThinBar(fraction: prog.fraction) }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(LinearGradient(colors: [soon ? MiraTheme.Vision.soon : MiraTheme.card, MiraTheme.card], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .miraCardShadow()
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScale())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ProjectWords.spoken(project, prog, today: session.today))
        .accessibilityAddTraits(.isButton)
        .draggable(VisionDrag.payload(project))
    }
}

/// Every project not in focus as one list across areas, in her order, each with its area's dot
/// (none without an area); finished ones fold at the end. Drag, or Move up / Move down, moves a
/// project in this one order, with Undo.
struct ProjectList: View {
    let projects: [Project]
    /// The status picked: asked for the finished ones, they list like the rest.
    let filter: ProjectStatus?
    let open: (Project) -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let tones = session.queries.areaTones()
        let apart = filter != .done
        let live = apart ? projects.filter { $0.status != .done } : projects
        let done = apart ? projects.filter { $0.status == .done } : []
        VStack(alignment: .leading, spacing: 0) {
            ForEach(live) { p in
                ProjectRow(project: p, dot: AreaTone.color(p.liveArea, tones), open: { open(p) })
                    .reorderable(VisionDrag.project, id: p.id.uuidString,
                                 moves: reorderMoves(p, in: live) { p, l, t in session.perform { $0.moveProject(p, in: l, before: t) } },
                                 drags: false) { id in
                        guard let moved = live.first(where: { $0.id.uuidString == id }) else { return }
                        session.perform { $0.moveProject(moved, in: live, before: p) }
                    }
            }
            if !done.isEmpty {
                FoldSection("Done", id: "projects.done", count: done.count, startsOpen: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(done) { p in ProjectRow(project: p, dot: AreaTone.color(p.liveArea, tones), open: { open(p) }) }
                    }
                }
                .overlay(alignment: .top) { if !live.isEmpty { Rectangle().fill(MiraTheme.line).frame(height: MiraTheme.Metrics.hairline) } }
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 6)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
    }
}

/// Every project not in focus, folded by area with Done at the end. Dropping a project on an area
/// files it there.
struct ProjectFolds: View {
    let projects: [Project]
    /// Two columns on a wide iPad and the Mac.
    let columns: Int
    /// The status picked: each status remembers its own open sections.
    let filter: ProjectStatus?
    let searching: Bool
    let open: (Project) -> Void
    @Environment(MiraSession.self) private var session

    private struct Fold: Identifiable { let id: String; let group: AreaGroup; let title: String }

    var body: some View {
        let tones = session.queries.areaTones()
        // Asked for the finished ones, they go by area like the rest.
        let apart = filter != .done
        let live = apart ? projects.filter { $0.status != .done } : projects
        let done = apart ? projects.filter { $0.status == .done } : []
        let prefix = "projects.\(filter?.rawValue ?? "all")."
        let folds = session.queries.areaGroups(live).map { Fold(id: prefix + $0.id, group: $0, title: $0.name) }
            + (done.isEmpty ? [] : [Fold(id: prefix + "done", group: AreaGroup(id: "done", name: "Done", areas: [], projects: done), title: "Done")])
        // A handful is quicker to read open; a full life starts folded.
        let startsOpen = projects.count <= 12
        HStack(alignment: .top, spacing: 40) {
            ForEach(Array(split(folds).enumerated()), id: \.offset) { _, column in
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(column) { f in
                        let dot = AreaTone.color(f.group.area, tones)
                        AreaDropTarget(group: f.group, accepts: f.group.id != "done") {
                            FoldSection(f.title, id: f.id, count: f.group.projects.count,
                                        dot: f.title.leadingEmoji == nil ? dot : nil, startsOpen: startsOpen, forceOpen: searching) {
                                VStack(alignment: .leading, spacing: 0) {
                                    ForEach(f.group.projects) { p in
                                        ProjectRow(project: p, dot: dot ?? AreaTone.color(p.liveArea, tones), open: { open(p) })
                                    }
                                }
                                .padding(.bottom, 10)
                            }
                        }
                        .overlay(alignment: .top) { if f.id != column.first?.id { Rectangle().fill(MiraTheme.line).frame(height: 1) } }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 6)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
    }

    /// Areas shared out so the two columns come out about as long.
    private func split(_ folds: [Fold]) -> [[Fold]] {
        guard columns > 1, folds.count > 1 else { return [folds] }
        var out: [[Fold]] = [[], []]
        var weight = [0, 0]
        for f in folds { let i = weight[0] <= weight[1] ? 0 : 1; out[i].append(f); weight[i] += f.group.projects.count + 1 }
        return out
    }
}
