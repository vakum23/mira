import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Vision: Projects, Areas (on iPhone), Habits and Anytime. Detail pages open from the lists,
/// and the parent tab stays lit.
public struct VisionView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.miraLayout) private var miraLayout
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var section: Section = .projects
    @State private var project: Project?
    @State private var habit: Habit?
    /// An area's page: the id of its group (`AreaGroup.id`).
    @State private var area: String?
    @State private var query = ""
    @State private var adding = false

    enum Section: Hashable { case projects, areas, habits, anytime }

    public init() {
        // Debug launch flag, for screenshots: -MiraVisionTab habits
        switch UserDefaults.standard.string(forKey: "MiraVisionTab") {
        case "habits": _section = State(initialValue: .habits)
        case "anytime": _section = State(initialValue: .anytime)
        case "areas": _section = State(initialValue: .areas)
        default: break
        }
    }

    /// The tabs: on iPhone Areas is its own tab (prototype phone-mid-_vision_projects); on iPad
    /// and Mac it's the Focus | Areas switch on Projects.
    private var tabs: [(Section, String)] {
        sizeClass == .compact
            ? [(.projects, "Projects"), (.areas, "Areas"), (.habits, "Habits"), (.anytime, "Anytime")]
            : [(.projects, "Projects"), (.habits, "Habits"), (.anytime, "Anytime")]
    }

    public var body: some View {
        content.onChange(of: session.opening, initial: true) { _, o in
            switch o {
            case .project(let id)?:
                session.opening = nil
                if let p = session.queries.projects().first(where: { $0.id == id }) { section = .projects; habit = nil; area = nil; project = p }
            case .habit(let id)?:
                session.opening = nil
                section = .habits; project = nil; area = nil
                habit = session.queries.habits().first { $0.id == id }
            case .habits?: session.opening = nil; project = nil; habit = nil; area = nil; section = .habits
            case .anytime?: session.opening = nil; project = nil; habit = nil; area = nil; section = .anytime
            default: break
            }
        }
        // iPad to iPhone width: the Areas tab isn't there, so its list shows under Projects.
        .onChange(of: sizeClass) { if sizeClass != .compact && section == .areas { section = .projects } }
    }

    @ViewBuilder private var content: some View {
        let _ = session.revision
        let compact = sizeClass == .compact
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let project, project.deletedAt == nil {
                    PageHeader("Vision", sections: tabs,
                               selection: Binding<Section>(get: { .projects }, set: { s in self.project = nil; section = s }))
                    backLink(area != nil ? "Area" : "Projects") { self.project = nil }
                    ProjectPage(project: project)
                } else if let habit, habit.deletedAt == nil, habit.archivedAt == nil {
                    PageHeader("Vision", sections: tabs,
                               selection: Binding<Section>(get: { .habits }, set: { s in self.habit = nil; section = s }))
                    backLink("Habits") { self.habit = nil }
                    HabitPage(habit: habit, gone: { self.habit = nil })
                } else if let area {
                    PageHeader("Vision", sections: tabs,
                               selection: Binding<Section>(get: { compact ? .areas : .projects }, set: { s in self.area = nil; section = s }))
                    backLink("Areas") { self.area = nil }
                    AreaPage(groupID: area, open: { project = $0 }, gone: { self.area = nil })
                } else {
                    PageHeader("Vision", sections: tabs, selection: $section) {
                        // iPhone has no room for search: the status filter carries the + (prototype phone shot).
                        if section == .projects && !compact {
                            HStack(spacing: 10) {
                                HStack(spacing: 8) {
                                    LineIcon(.search, size: 13).foregroundStyle(MiraTheme.faint)
                                    TextField("Find a project", text: $query)
                                        .font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink)
                                }
                                .padding(.horizontal, 14).padding(.vertical, 9).frame(width: 220)
                                .frame(minHeight: 40)
                                .background(MiraTheme.card, in: Capsule())
                                .overlay(Capsule().strokeBorder(MiraTheme.line))
                                newProjectButton
                            }
                        }
                    }
                    switch section {
                    case .projects: ProjectsList(open: { project = $0 }, openArea: { area = $0 }, newProject: { adding = true }, query: compact ? "" : query)
                    case .areas: AreasList(open: { project = $0 }, openArea: { area = $0 })
                    case .habits: HabitsList(open: { habit = $0 })
                    case .anytime: AnytimeList()
                    }
                }
            }
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .miraPagePadding(miraLayout, top: 20, bottom: 20)
        }
        .background(MiraTheme.paper)
        .sheet(isPresented: $adding) { NewProjectSheet() }
        .task {
            // Debug launch flag, for screenshots: -MiraVisionProject "social club"
            if let t = UserDefaults.standard.string(forKey: "MiraVisionProject"), project == nil {
                project = session.queries.projects().first { $0.title == t }
            }
            if let t = UserDefaults.standard.string(forKey: "MiraVisionHabit"), habit == nil {
                habit = session.queries.habits().first { $0.title == t }
            }
        }
    }

    private var newProjectButton: some View {
        Button { adding = true } label: {
            LineIcon(.plus, size: 16).foregroundStyle(MiraTheme.onDark)
                .frame(width: 40, height: 40).background(MiraTheme.dark, in: Circle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel("New project")
    }

    private func backLink(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                LineIcon(.chevL, size: 12)
                Text(label).font(MiraTheme.Fonts.inter(13.5))
            }
            .foregroundStyle(MiraTheme.sub)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.cancelAction)
    }
}

// MARK: - Projects

/// Projects (prototype `vision.css` .pj-*): on iPad and Mac a Focus | Areas switch and a status
/// filter with counts; on iPhone the filter alone, with the round +. "In focus" cards with a %
/// ring, the deadline's pace and the next step to tick; then "Everything else" grouped by area.
struct ProjectsList: View {
    let open: (Project) -> Void
    let openArea: (String) -> Void
    let newProject: () -> Void
    var query: String = ""
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var filter: ProjectStatus?
    @State private var mode: Mode = .focus
    @State private var width: CGFloat = 1100

    enum Mode: Hashable { case focus, areas }

    var body: some View {
        let _ = session.revision
        let all = session.queries.projects()
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let matching = all.filter { q.isEmpty || $0.title.lowercased().contains(q) || $0.why.lowercased().contains(q) }
        let shown = matching.filter { filter == nil || $0.status == filter }
        let compact = sizeClass == .compact
        VStack(alignment: .leading, spacing: 18) {
            // Not ViewThatFits: a scroll view inside one is laid out off the main thread while
            // an animation runs, and that crashed (Dec 18, accents in Settings).
            if compact {
                HStack(spacing: 10) {
                    ScrollView(.horizontal, showsIndicators: false) { statusSwitch(all, counts: false) }
                    Button(action: newProject) {
                        LineIcon(.plus, size: 16).foregroundStyle(MiraTheme.onDark)
                            .frame(width: 40, height: 40).background(MiraTheme.dark, in: Circle())
                    }
                    .buttonStyle(PressScale())
                    .accessibilityLabel("New project")
                }
            } else {
                HStack(spacing: 12) { Spacer(minLength: 0); modeSwitch; statusSwitch(all, counts: true) }
            }
            if shown.isEmpty {
                // A status picked with none in it says so, not "No projects yet." (QA, Dec 19).
                Text(!q.isEmpty ? "Nothing matches “\(query)”." : filter.map { "No \($0.rawValue) projects." } ?? "No projects yet.")
                    .font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            }
            switch compact ? .focus : mode {
            case .focus:
                let focus = shown.filter(\.isInFocus)
                let rest = shown.filter { !$0.isInFocus }
                if !focus.isEmpty {
                    sectionTitle("In focus", count: focus.count)
                    if compact || width >= 1000 {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: compact ? 1 : min(3, max(2, focus.count))), spacing: 18) {
                            ForEach(Array(focus.enumerated()), id: \.element.id) { i, p in
                                FocusProjectCard(project: p, open: { open(p) }).miraEntrance(delay: 0.05 + Double(i) * 0.06)
                            }
                        }
                    } else {
                        // Portrait: the first card full width, then two by two.
                        FocusProjectCard(project: focus[0], open: { open(focus[0]) }).miraEntrance(delay: 0.05)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: 2), spacing: 18) {
                            ForEach(Array(focus.dropFirst().enumerated()), id: \.element.id) { i, p in
                                FocusProjectCard(project: p, open: { open(p) }).miraEntrance(delay: 0.11 + Double(i) * 0.06)
                            }
                        }
                    }
                }
                if !rest.isEmpty {
                    sectionTitle(focus.isEmpty ? "Projects" : "Everything else", count: nil)
                    if compact {
                        RuledProjectList(projects: rest.filter { $0.status != .done } + rest.filter { $0.status == .done }, open: open)
                    } else {
                        EverythingElse(projects: rest, columns: width < 1000 ? 1 : 2, open: open)
                    }
                }
            case .areas:
                AreaCards(projects: shown, open: open, openArea: openArea)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var modeSwitch: some View {
        MiraSegment([.init(Mode.focus, "Focus"), .init(Mode.areas, "Areas")], selection: $mode).fixedSize()
    }

    private func statusSwitch(_ all: [Project], counts: Bool) -> some View {
        let opts: [ProjectStatus?] = [nil] + ProjectStatus.allCases.map { Optional($0) }
        return HStack(spacing: 2) {
            ForEach(opts, id: \.self) { s in
                let n = all.filter { s == nil || $0.status == s }.count
                Button {
                    withAnimation(MiraTheme.Motion.spring) { filter = s }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(s?.label ?? "All").font(MiraTheme.Fonts.inter(14).weight(filter == s ? .semibold : .medium))
                        if counts { Text("\(n)").font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint) }
                    }
                    .foregroundStyle(filter == s ? MiraTheme.ink : MiraTheme.sub)
                    .padding(.horizontal, 16).padding(.vertical, 7).frame(minHeight: 34)
                    .background {
                        if filter == s { Capsule().fill(MiraTheme.card).shadow(color: .black.opacity(0.08), radius: 4, y: 2) }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(filter == s ? .isSelected : [])
            }
        }
        .padding(4)
        .background(MiraTheme.paper2, in: Capsule())
        .sensoryFeedback(.selection, trigger: filter)
    }

    private func sectionTitle(_ t: String, count: Int?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(t).font(MiraTheme.Fonts.serifItalic(26)).foregroundStyle(MiraTheme.ink)
            if let count { Text("\(count)").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub) }
        }
    }
}

/// Areas as cards, each opening its page; empty areas offer "add a project". The iPhone Areas
/// tab and the iPad and Mac Focus | Areas switch both show this.
struct AreaCards: View {
    let projects: [Project]
    let open: (Project) -> Void
    let openArea: (String) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var adding: NewProjectTarget?

    var body: some View {
        let groups = session.queries.areaGroups(projects, includeEmpty: true)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: sizeClass == .compact ? 1 : 2), spacing: 18) {
            ForEach(Array(groups.enumerated()), id: \.element.id) { i, g in
                AreaDropTarget(group: g) {
                Card {
                    Button { openArea(g.id) } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(g.name).font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                            Text("\(g.projects.count) \(g.projects.count == 1 ? "project" : "projects")").font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
                            Spacer(minLength: 0)
                            LineIcon(.chevR, size: 13).foregroundStyle(MiraTheme.faint)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(g.name), \(g.projects.count) projects")
                    // Drag an area's name onto another area to put it first (prototype vision.js:577-581).
                    .modifier(DraggableArea(area: g.area))
                    // Drag a project onto another area to file it there (vision.js:204-215).
                    ForEach(g.projects) { p in ProjectLine(project: p, open: { open(p) }).draggable(VisionDrag.payload(p)) }
                    if g.projects.isEmpty {
                        Button { adding = NewProjectTarget(areaID: g.area?.id.uuidString) } label: {
                            HStack(spacing: 6) { LineIcon(.plus, size: 12); Text("add a project") }
                                .font(MiraTheme.Fonts.serifItalic(15)).foregroundStyle(MiraTheme.sub)
                        }
                        .buttonStyle(.plain)
                    }
                }
                }
                .miraEntrance(delay: 0.05 + Double(i) * 0.05)
            }
        }
        .sheet(item: $adding) { NewProjectSheet(areaID: $0.areaID) }
        ArchivedFold(rows: session.queries.archivedAreas().map { g in
            .init(id: g.areas[0].id, title: g.name) { session.perform { $0.unarchive(g.areas) } }
        })
    }
}

/// An area card as a drop target: a project dropped on it is filed under this area (or none),
/// and an area dropped on it moves to sit before it. Each with its Undo toast.
private struct AreaDropTarget<Content: View>: View {
    let group: AreaGroup
    @ViewBuilder let content: Content
    @Environment(MiraSession.self) private var session
    @State private var over = false

    var body: some View {
        content.visionDrop($over) { items in
            if let id = VisionDrag.id(VisionDrag.project, in: items), let p = session.queries.project(id: id) {
                guard p.area?.id != group.area?.id else { return false }
                session.perform { $0.setArea(p, to: group.area) }
                return true
            }
            if let id = VisionDrag.id(VisionDrag.area, in: items), let a = session.queries.area(id: id),
               let target = group.area, a.id != target.id {
                session.perform { $0.moveArea(a, before: target) }
                return true
            }
            return false
        }
    }
}

/// Makes a real area's name draggable; "No area" stays put.
private struct DraggableArea: ViewModifier {
    let area: Area?
    func body(content: Content) -> some View {
        if let area { content.draggable(VisionDrag.payload(area)) } else { content }
    }
}

struct NewProjectTarget: Identifiable {
    var areaID: String?
    var id: String { areaID ?? "none" }
}

/// The iPhone Areas tab: every area as a card that opens its page.
struct AreasList: View {
    let open: (Project) -> Void
    let openArea: (String) -> Void
    @Environment(MiraSession.self) private var session
    var body: some View {
        let _ = session.revision
        AreaCards(projects: session.queries.projects(), open: open, openArea: openArea)
    }
}

/// One area (prototype phone-mid-_vision_area, mac-mid-_vision_area): its name, how many projects,
/// New project with the area already set, its projects, and what's coming up in them.
struct AreaPage: View {
    let groupID: String
    let open: (Project) -> Void
    /// Back to the areas, once this one is archived or deleted.
    var gone: () -> Void = {}
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var adding = false

    var body: some View {
        let _ = session.revision
        let groups = session.queries.areaGroups(session.queries.projects(), includeEmpty: true)
        if let g = groups.first(where: { $0.id == groupID }) {
            let ids = Set(g.projects.map(\.id))
            let ahead = session.queries.deadlines(in: session.today...session.today.adding(days: 365)).filter { ids.contains($0.project.id) }
            VStack(alignment: .leading, spacing: 18) {
                // The name on its own line, then the count and buttons (prototype `.ar-h`), so a
                // long name never squeezes them on iPhone.
                VStack(alignment: .leading, spacing: 8) {
                    Text(g.name.emojiSpaced).font(MiraTheme.Fonts.serifItalic(40)).foregroundStyle(MiraTheme.ink)
                        .lineLimit(3).minimumScaleFactor(0.6)
                    FlowRow(spacing: 12) {
                        Text("\(g.projects.count) \(g.projects.count == 1 ? "project" : "projects")").font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
                        Button { adding = true } label: { HStack(spacing: 6) { LineIcon(.plus, size: 13); Text("New project") } }
                            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                        if g.area != nil { AreaMenu(group: g, gone: gone) }
                    }
                }
                Fits {
                    HStack(alignment: .top, spacing: 18) { projectsCard(g); comingUp(ahead).frame(width: 340) }
                } narrow: {
                    VStack(spacing: 18) { projectsCard(g); comingUp(ahead) }
                }
            }
            .sheet(isPresented: $adding) { NewProjectSheet(areaID: g.area?.id.uuidString) }
        } else {
            Text("This area isn't here any more.").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
        }
    }

    private func projectsCard(_ g: AreaGroup) -> some View {
        Card {
            CalCardHead("Projects")
            ForEach(g.projects) { p in ProjectLine(project: p, open: { open(p) }) }
            Button { adding = true } label: {
                HStack(spacing: 6) { LineIcon(.plus, size: 12); Text("add a project") }
                    .font(MiraTheme.Fonts.serifItalic(15)).foregroundStyle(MiraTheme.sub)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    private func comingUp(_ ahead: [Deadline]) -> some View {
        Card {
            CalCardHead("Coming up")
            if ahead.isEmpty {
                Text("Nothing dated yet.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            ForEach(ahead.prefix(8)) { d in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(Labels.shortMonthName(d.day.month)) \(d.day.day)").font(MiraTheme.Fonts.inter(11.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                        .frame(minWidth: 48, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(d.title.emojiSpaced).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink)
                        Text(d.milestone != nil ? d.project.title : (d.kind == .hard ? "due · hard" : "due"))
                            .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                    }
                    Spacer(minLength: 0)
                    Text(DeadlinePace.label(due: d.day, today: session.today)).font(MiraTheme.Fonts.hand(16)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                }
                .padding(.vertical, 4)
            }
        }
    }
}

/// A % ring with the number inside, as on the In focus cards. It grows from empty when it first
/// shows (prototype `.vr-fill.grow`), and keeps the number inside it at large text.
struct PercentRing: View {
    let fraction: Double
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 64
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        ZStack {
            Circle().stroke(MiraTheme.Vision.track, lineWidth: 3)
            Circle().trim(from: 0, to: shown || reduceMotion ? min(1, fraction) : 0)
                .stroke(MiraTheme.Vision.fill, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.9), value: fraction)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(Int((fraction * 100).rounded()))").font(MiraTheme.Fonts.serif(20))
                Text("%").font(MiraTheme.Fonts.inter(10)).foregroundStyle(MiraTheme.faint)
            }
            .foregroundStyle(MiraTheme.ink)
            .lineLimit(1).minimumScaleFactor(0.5)
            .padding(6)
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.3).delay(0.15)) { shown = true } }
    }
}

/// The deadline's pace: "● Mar 31 · hard · 104 days" or "◌ by June 30 · soft". A passed hard
/// deadline reads "3 days late", the words Ask and the nudges use (MiraCore `DeadlinePace`).
struct DeadlinePaceLine: View {
    let due: LocalDay
    let kind: DeadlineKind
    let today: LocalDay
    var body: some View {
        HStack(spacing: 6) {
            if kind == .hard { Circle().fill(MiraTheme.accent).frame(width: 7, height: 7) }
            else { Circle().strokeBorder(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.2, dash: [1.5, 1.5])).frame(width: 7, height: 7) }
            Text(kind == .hard
                 ? "\(Labels.shortMonthName(due.month)) \(due.day) · hard · \(DeadlinePace.count(due: due, today: today))"
                 : "by \(Labels.monthName(due.month)) \(due.day) · soft")
                .font(MiraTheme.Fonts.inter(12).weight(.medium)).foregroundStyle(kind == .hard ? MiraTheme.ink : MiraTheme.sub)
        }
    }
}

struct FocusProjectCard: View {
    let project: Project
    let open: () -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    var body: some View {
        let prog = session.queries.progress(of: project)
        let next = session.queries.nextTask(of: project)
        let compact = sizeClass == .compact
        // Due within two weeks: the warm "soon" wash (prototype `.vf.soon`).
        let soon = project.deadline.map { (0...14).contains(session.today.days(until: $0)) } ?? false
        VStack(alignment: .leading, spacing: 12) {
            Button(action: open) {
              VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 16) {
                    PercentRing(fraction: prog.fraction)
                    VStack(alignment: .leading, spacing: 3) {
                        if !compact, let a = project.liveArea?.name {
                            Text(a.uppercased()).font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
                        }
                        Text(project.title.emojiSpaced).font(MiraTheme.Fonts.serifItalic(compact ? 22 : 26)).foregroundStyle(MiraTheme.ink)
                            .lineLimit(2).minimumScaleFactor(0.8)
                        if let due = project.deadline {
                            DeadlinePaceLine(due: due, kind: project.deadlineKind ?? .soft, today: session.today)
                        }
                    }
                }
                // iPhone shows the ring, title, pace and next step only (prototype phone shot).
                if !compact && !project.why.isEmpty {
                    Text(project.why).font(MiraTheme.Fonts.serifItalic(14.5)).foregroundStyle(MiraTheme.sub).lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              .contentShape(Rectangle())
            }
            .buttonStyle(PressScale())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(project.title), \(Int((prog.fraction * 100).rounded())) percent done")
            .accessibilityAddTraits(.isButton)
            Rectangle().fill(.clear).frame(height: 1)
                .overlay(DashedRule().stroke(MiraTheme.Vision.nextRule, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
            HStack(spacing: 12) {
                Text("NEXT").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
                if let next {
                    Check(isDone: next.isDone, size: 18, label: next.title) {
                        session.tick(next, on: next.day ?? session.today, leaves: true)
                    }
                    Text(next.title).font(MiraTheme.Fonts.serif(16.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                } else if prog.total == 0 {
                    // Reads like an action, so it is one: the project page, where the first step goes.
                    Button(action: open) {
                        Text("add a first step").font(MiraTheme.Fonts.hand(18)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("all done").font(MiraTheme.Fonts.hand(18)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(compact ? 16 : 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [soon ? MiraTheme.Vision.soon : MiraTheme.card, MiraTheme.card], startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
        .shadow(color: soon ? MiraTheme.accent2.opacity(0.18) : .clear, radius: 18)
    }
}

/// "Everything else", grouped by area on ruled paper, with Done at the end.
struct EverythingElse: View {
    let projects: [Project]
    let columns: Int
    let open: (Project) -> Void
    @Environment(MiraSession.self) private var session

    struct Group: Identifiable { let id: String; let name: String; let projects: [Project] }

    var body: some View {
        let live = projects.filter { $0.status != .done }
        var groups = session.queries.areaGroups(live).map { Group(id: $0.id, name: $0.name, projects: $0.projects) }
        let done = projects.filter { $0.status == .done }
        if !done.isEmpty { groups.append(Group(id: "done-projects", name: "Done", projects: done)) }
        let cols: [[Group]] = {
            guard columns > 1 else { return [groups] }
            var c: [[Group]] = [[], []]
            var weight = [0, 0]
            for g in groups { let i = weight[0] <= weight[1] ? 0 : 1; c[i].append(g); weight[i] += g.projects.count + 1 }
            return c
        }()
        return HStack(alignment: .top, spacing: 40) {
            ForEach(Array(cols.enumerated()), id: \.offset) { _, col in
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(col) { g in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(g.name).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink)
                                Text("\(g.projects.count)").font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.sub)
                            }
                            .padding(.bottom, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.ink).frame(height: 1) }
                            ForEach(g.projects) { p in ProjectLine(project: p, open: { open(p) }) }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 26)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
    }
}

/// iPhone's "Everything else": one ruled list, each project's title, a dotted leader, and its
/// status or deadline in italics on the right ("paused", "by June 30", "finished Dec 12").
struct RuledProjectList: View {
    let projects: [Project]
    let open: (Project) -> Void
    @Environment(MiraSession.self) private var session
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(projects) { p in
                Button { open(p) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(p.title.emojiSpaced).font(MiraTheme.Fonts.serif(17))
                            .foregroundStyle(p.status == .done ? MiraTheme.pencil : MiraTheme.ink)
                            .strikethrough(p.status == .done, color: MiraTheme.sub)
                        DashedRule().stroke(MiraTheme.line, style: StrokeStyle(lineWidth: 1, dash: [1, 3])).frame(height: 1)
                        Text(ProjectLine.aside(p, today: session.today)).font(MiraTheme.Fonts.serifItalic(14)).foregroundStyle(MiraTheme.sub)
                            .fixedSize()
                    }
                    .padding(.vertical, 12)
                    .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 6)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
    }
}

/// One project in a list: title, a status chip, "→ next step", "x of y", a thin bar, and its
/// deadline at the right after a dotted leader; a done project is struck through with when it finished.
struct ProjectLine: View {
    let project: Project
    let open: () -> Void
    @Environment(MiraSession.self) private var session

    /// What sits at the right of a project's line: its status when it's resting, else its deadline.
    static func aside(_ p: Project, today: LocalDay) -> String {
        if p.status == .done { return p.finishedAt.map { "finished \($0.formatted(.dateTime.month(.abbreviated).day()))" } ?? "finished" }
        if p.status == .paused || p.status == .someday { return p.status.rawValue }
        if let due = p.deadline {
            return p.deadlineKind == .hard ? "\(Labels.shortMonthName(due.month)) \(due.day) · hard" : "by \(Labels.monthName(due.month)) \(due.day)"
        }
        return ""
    }

    var body: some View {
        let prog = session.queries.progress(of: project)
        Button(action: open) {
            VStack(alignment: .leading, spacing: 6) {
                if project.status == .done {
                    HStack(spacing: 8) {
                        Text(project.title.emojiSpaced).font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.pencil).strikethrough(color: MiraTheme.sub).lineLimit(1)
                        DashedRule().stroke(MiraTheme.line, style: StrokeStyle(lineWidth: 1, dash: [1, 2])).frame(height: 1)
                        Text(Self.aside(project, today: session.today))
                            .font(MiraTheme.Fonts.inter(11.5).weight(.medium)).foregroundStyle(MiraTheme.faint).fixedSize()
                    }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(project.title.emojiSpaced).font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                        if project.deadline != nil {
                            DashedRule().stroke(MiraTheme.line, style: StrokeStyle(lineWidth: 1, dash: [1, 2])).frame(height: 1)
                            Text(Self.aside(project, today: session.today)).font(MiraTheme.Fonts.serifItalic(13.5)).foregroundStyle(MiraTheme.sub).fixedSize()
                        }
                    }
                    HStack(spacing: 10) {
                        if project.status == .paused || project.status == .someday {
                            Text(project.status.label).font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                                .padding(.horizontal, 8).padding(.vertical, 3).background(MiraTheme.chip, in: Capsule())
                        }
                        if let n = prog.nextStep {
                            Text("→ \(n)").font(MiraTheme.Fonts.serifItalic(14)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        if prog.total > 0 {
                            Text("\(prog.done) of \(prog.total)").font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint)
                        }
                    }
                    if prog.total > 0 && project.status == .active {
                        GrowBar(fraction: prog.fraction)
                    }
                }
            }
            .padding(.horizontal, 4).padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A thin progress bar that grows from empty when it first shows (prototype `.vbar i.grow`).
struct GrowBar: View {
    let fraction: Double
    var fill: Color = MiraTheme.Vision.fill
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(MiraTheme.Vision.barTrack)
                Capsule().fill(fill).frame(width: g.size.width * min(1, (shown || reduceMotion) ? fraction : 0))
            }
        }
        .frame(height: 3)
        .onAppear { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.2).delay(0.2)) { shown = true } }
    }
}

extension ProjectStatus {
    var label: String {
        switch self {
        case .active: return "Active"
        case .paused: return "Paused"
        case .someday: return "Someday"
        case .done: return "Done"
        }
    }
}

/// New project: a title, why, done means, area, links, an optional deadline (soft or hard), and
/// first steps. Opened from an area, the area is already set.
struct NewProjectSheet: View {
    var areaID: String? = nil
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var why = ""
    @State private var deadline: LocalDay?
    @State private var hard = false
    @State private var steps = ""
    @State private var failed = false
    @State private var chosenArea: String?
    @State private var newArea: String?
    @State private var doneMeans = ""
    @State private var links: [String] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("New project").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                ProjectTitleField(title: $title, failed: failed, submit: create)
                FieldLabel("Why")
                PlainField(placeholder: "Why it matters", text: $why)
                ProjectMoreFields(areaID: $chosenArea, newArea: $newArea, doneMeans: $doneMeans, links: $links)
                FieldLabel("Deadline")
                DayPicker(day: $deadline, today: session.today, noneLabel: "None", weekStart: session.weekStart)
                if deadline != nil {
                    HStack(spacing: 6) {
                        ChipButton("Soft", isOn: !hard) { hard = false }
                        ChipButton("Hard", isOn: hard) { hard = true }
                    }
                }
                FieldLabel("First steps, one per line")
                TextEditor(text: $steps)
                    .font(MiraTheme.Fonts.body)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 90)
                    .padding(8)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
                HStack {
                    Button("Cancel") { dismiss() }
                        .buttonStyle(MiraButtonStyle(kind: .ghost))
                        .keyboardShortcut(.cancelAction)
                    Spacer()
                    Button("Create", action: create)
                        .buttonStyle(MiraButtonStyle(kind: .dark))
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
        }
        .background(MiraTheme.paper)
        .onAppear { if chosenArea == nil { chosenArea = areaID } }
    }

    private func create() {
        do {
            try session.perform { c in
                let area = session.queries.areas().first { $0.id.uuidString == chosenArea }
                let (p, made) = try c.addProject(title: title, why: why, doneMeans: doneMeans, links: links,
                                                 deadline: deadline, deadlineKind: hard ? .hard : .soft,
                                                 area: area, newArea: chosenArea == ProjectMoreFields.newID ? newArea : nil)
                var parts = [made]
                for line in steps.split(separator: "\n") where !line.trimmingCharacters(in: .whitespaces).isEmpty {
                    parts.append(try c.addTask(String(line), to: p))
                }
                return Undo.combined("Project added", parts)
            }
            dismiss()
        } catch {
            failed = true
        }
    }
}

/// The title field and its error, the same on the new and edit sheets.
struct ProjectTitleField: View {
    @Binding var title: String
    let failed: Bool
    let submit: () -> Void
    var body: some View {
        FieldLabel("Title")
        PlainField(placeholder: "What is it?", text: $title, failed: failed, submit: submit)
        if failed { Text("Give it a name.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
    }
}

// MARK: - Project page

/// One project (prototype `.pp-*`): area kicker, big italic title, status / deadline / In focus /
/// Edit pills and a big % ring; Why and Done means; milestones on a timeline with their tasks and
/// subtasks; beside them the next step, notes filed to the project, and what's linked. On iPhone
/// the parts sit under a Plan | About | Notes | Activity switch instead of one long scroll.
struct ProjectPage: View {
    let project: Project
    @Environment(MiraSession.self) private var session
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var editing: EditorTarget?
    @State private var confirmDelete = false
    @State private var editingProject = false
    @State private var editingMilestone: Milestone?
    /// Reached milestones she unfolded with their "n of n ⌄".
    @State private var unfolded: Set<UUID> = []
    @State private var width: CGFloat = 1100
    @State private var part: Part = .plan

    enum Part: Hashable { case plan, about, notes, activity }

    var body: some View {
        let _ = session.revision
        let wide = width >= 900
        VStack(alignment: .leading, spacing: 18) {
            head
            if wide {
                HStack(alignment: .top, spacing: 18) {
                    VStack(spacing: 18) { aboutCard; milestonesCard }.frame(maxWidth: .infinity)
                    VStack(spacing: 18) { nextCard; notesCard; linkedCard }.frame(width: 360)
                }
            } else if sizeClass == .compact {
                MiraSegment([.init(Part.plan, "Plan"), .init(.about, "About"), .init(.notes, "Notes"), .init(.activity, "Activity")],
                            selection: $part, small: true).fixedSize()
                switch part {
                case .plan: nextCard; milestonesCard
                case .about:
                    if project.why.isEmpty && project.doneMeans.isEmpty {
                        Text("No why yet.").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                    }
                    aboutCard
                case .notes: notesCard
                case .activity:
                    linkedCard
                    if linkedIsEmpty { Text("Nothing linked yet.").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil) }
                }
            } else {
                nextCard
                aboutCard
                milestonesCard
                notesCard
                linkedCard
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(isPresented: $editingProject) { ProjectEditSheet(project: project) }
        .sheet(item: $editingMilestone) { MilestoneSheet(milestone: $0) }
        .sheet(isPresented: $confirmDelete) {
            let open = session.queries.tasks(of: project).count
            if open > 0 {
                // Her tasks are hers: she says whether they stay or go too (review 05, architect 2).
                ConfirmSheet(title: "Delete \(project.title)?",
                             message: "It has \(open) \(open == 1 ? "task" : "tasks"). Keep them where they are, or delete them too? Either way it's in Trash.",
                             confirmLabel: "Delete them too", secondaryLabel: "Keep its tasks",
                             secondary: { session.perform { $0.delete(project, tasks: .keep) } }) {
                    session.perform { $0.delete(project, tasks: .delete) }
                }
            } else {
                ConfirmSheet(title: "Delete \(project.title)?", message: "It goes to Trash until you empty it.", confirmLabel: "Delete") {
                    session.perform { $0.delete(project, tasks: .keep) }
                }
            }
        }
    }

    // MARK: Head

    private var head: some View {
        let prog = session.queries.progress(of: project)
        return HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                if let a = project.liveArea?.name {
                    Text(a.uppercased()).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.6).foregroundStyle(MiraTheme.faint)
                }
                Text(project.title.emojiSpaced).font(MiraTheme.Fonts.serifItalic(44)).foregroundStyle(MiraTheme.ink).lineLimit(3).minimumScaleFactor(0.7)
                FlowRow(spacing: 8) {
                    Menu {
                        ForEach(ProjectStatus.allCases, id: \.self) { s in
                            Button(s.label) { session.perform { $0.update(project) { $0.status = s } } }
                        }
                        Divider()
                        Button("Delete project…", role: .destructive) { confirmDelete = true }
                    } label: {
                        pill { HStack(spacing: 6) { Text(project.status.label); LineIcon(.chev, size: 11).foregroundStyle(MiraTheme.sub) } }
                    }
                    .accessibilityLabel("Status, \(project.status.label)")
                    Button { editingProject = true } label: {
                        pill {
                            if let due = project.deadline {
                                DeadlinePaceLine(due: due, kind: project.deadlineKind ?? .soft, today: session.today)
                            } else {
                                Text("Add a deadline").foregroundStyle(MiraTheme.sub)
                            }
                        }
                    }
                    .buttonStyle(PressScale())
                    // In focus is for active projects only: a paused or someday project isn't offered it.
                    if project.status == .active {
                        Button {
                            session.perform { $0.setFocus(project, !project.isFocus) }
                        } label: {
                            HStack(spacing: 6) {
                                Circle().fill(project.isInFocus ? MiraTheme.accent : MiraTheme.faint).frame(width: 7, height: 7)
                                Text(project.isInFocus ? "In focus" : "Focus")
                            }
                            .font(MiraTheme.Fonts.inter(13).weight(.semibold))
                            .foregroundStyle(project.isInFocus ? MiraTheme.accentInk : MiraTheme.sub)
                            .padding(.horizontal, 14).padding(.vertical, 7).frame(minHeight: 34)
                            .background(project.isInFocus ? MiraTheme.accentSoft : MiraTheme.card, in: Capsule())
                            .overlay(Capsule().strokeBorder(project.isInFocus ? MiraTheme.accent.opacity(0.3) : MiraTheme.line))
                            .shadow(color: project.isInFocus ? MiraTheme.accent.opacity(0.3) : .clear, radius: 8)
                        }
                        .buttonStyle(PressScale())
                        .sensoryFeedback(.selection, trigger: project.isFocus)
                        .accessibilityAddTraits(project.isInFocus ? .isSelected : [])
                    }
                    Button { editingProject = true } label: {
                        pill { HStack(spacing: 5) { LineIcon(.pencil, size: 12); Text("Edit") } }
                    }
                    .buttonStyle(PressScale())
                }
                .padding(.top, 4)
            }
            Spacer(minLength: 12)
            BigProjectRing(progress: prog)
        }
    }

    private func pill<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        c().font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.ink)
            .padding(.horizontal, 14).padding(.vertical, 7).frame(minHeight: 34)
            .background(MiraTheme.card, in: Capsule())
            .overlay(Capsule().strokeBorder(MiraTheme.line))
    }

    // MARK: About

    @ViewBuilder
    private var aboutCard: some View {
        if !project.why.isEmpty || !project.doneMeans.isEmpty {
            Card {
                Fits {
                    HStack(alignment: .top, spacing: 32) { about("WHY", project.why); about("DONE MEANS", project.doneMeans) }
                } narrow: {
                    VStack(alignment: .leading, spacing: 16) { about("WHY", project.why); about("DONE MEANS", project.doneMeans) }
                }
            }
        }
    }

    @ViewBuilder
    private func about(_ k: String, _ t: String) -> some View {
        if !t.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(k).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.5).foregroundStyle(MiraTheme.faint)
                Text(t).font(MiraTheme.Fonts.serifItalic(17)).foregroundStyle(MiraTheme.ink).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Milestones

    private var milestonesCard: some View {
        let ordered = session.queries.orderedTasks(of: project).filter { $0.status != .letGo }
        let ms = project.orderedMilestones
        // "Reached" is one domain rule, the one Calendar, Ask and the weekly reset read (architect 1).
        let reachedFlags = ms.map { session.queries.isReached($0) }
        let current = reachedFlags.firstIndex(of: false)
        let loose = ordered.filter { $0.liveMilestone == nil }
        let count = session.queries.milestoneProgress(of: project)
        return Card {
            CalCardHead(ms.isEmpty ? "Steps" : "Milestones", meta: ms.isEmpty ? "" : "\(count.reached) of \(count.total) reached")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(ms.enumerated()), id: \.element.id) { i, m in
                    milestone(m, tasks: ordered.filter { $0.liveMilestone?.id == m.id }, reached: reachedFlags[i], isCurrent: i == current, last: i == ms.count - 1 && loose.isEmpty)
                }
                if !loose.isEmpty || ms.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        if !ms.isEmpty {
                            Text("Other steps").font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink).padding(.vertical, 8)
                        }
                        ForEach(loose) { taskRow($0) }
                        addTask(nil)
                    }
                    .padding(.leading, ms.isEmpty ? 0 : 34)
                }
                HStack(spacing: 12) {
                    Circle().strokeBorder(MiraTheme.faint, style: StrokeStyle(lineWidth: 1.4, dash: [2, 3])).frame(width: 18, height: 18)
                    InlineAdd(placeholder: ms.isEmpty ? "add the first milestone" : "add a milestone", size: 17) { t in
                        try session.perform { try $0.addMilestone(t, to: project).1 }
                    }
                }
                .padding(.top, 10)
            }
        }
    }

    private func milestone(_ m: Milestone, tasks: [Entry], reached: Bool, isCurrent: Bool, last: Bool) -> some View {
        let folded = reached && !unfolded.contains(m.id)
        return HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Button { session.performQuietly { $0.toggleDone(m) } } label: {
                    ZStack {
                        Circle().fill(MiraTheme.card)
                        Circle().strokeBorder(reached ? MiraTheme.sub : isCurrent ? MiraTheme.accent : MiraTheme.faint, lineWidth: 1.5)
                        if reached { TickShape().stroke(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)).padding(5) }
                    }
                    .frame(width: 20, height: 20)
                    .shadow(color: isCurrent ? MiraTheme.accent.opacity(0.55) : .clear, radius: 7)
                    .contentShape(Circle().inset(by: -10))
                }
                .buttonStyle(PressScale())
                // Reached because every task is done: ticking it can't un-reach it, so it's not
                // offered (QA, Dec 19: the tap did nothing).
                .disabled(reached && !m.isDone)
                .accessibilityLabel(reached ? "\(m.title), reached" : m.title)
                if !last { Rectangle().fill(MiraTheme.line).frame(width: 1.5).frame(maxHeight: .infinity) }
            }
            .padding(.top, 6)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(m.title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(reached ? MiraTheme.faint : MiraTheme.ink)
                    if let d = m.day {
                        Text("\(Labels.shortMonthName(d.month)) \(d.day)").font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                    }
                    // ✎: rename it and set its date (prototype pp milestone row).
                    Button { editingMilestone = m } label: {
                        LineIcon(.pencil, size: 12).foregroundStyle(MiraTheme.faint).frame(minWidth: 28, minHeight: 28).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Edit \(m.title)")
                    Spacer()
                    if !tasks.isEmpty || reached {
                        Button {
                            guard reached else { return }
                            withAnimation(MiraTheme.Motion.ease) {
                                if unfolded.contains(m.id) { unfolded.remove(m.id) } else { unfolded.insert(m.id) }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                if !tasks.isEmpty {
                                    Text("\(tasks.filter(\.isDone).count) of \(tasks.count)").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                                }
                                if reached && !tasks.isEmpty {
                                    LineIcon(.chev, size: 11).foregroundStyle(MiraTheme.faint).rotationEffect(.degrees(folded ? 0 : 180))
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(!reached || tasks.isEmpty)
                        .accessibilityLabel(folded ? "Show the steps of \(m.title)" : "\(tasks.filter(\.isDone).count) of \(tasks.count) done")
                    }
                }
                .padding(.vertical, 4)
                .contextMenu {
                    Button("Edit milestone…") { editingMilestone = m }
                    if !(reached && !m.isDone) {
                        Button(m.isDone ? "Not reached" : "Mark reached") { session.performQuietly { $0.toggleDone(m) } }
                    }
                    Button("Delete milestone", role: .destructive) { session.perform { $0.delete(m) } }
                }
                if !folded {
                    ForEach(tasks) { taskRow($0) }
                    if !reached { addTask(m) }
                }
            }
            .padding(.bottom, 14)
        }
    }

    private func taskRow(_ e: Entry) -> some View {
        let onToday = e.day == session.today && !e.isDone
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 10) {
                Check(isDone: e.isDone, size: 18, label: e.title) { session.tick(e) }
                Button { editing = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.title.emojiSpaced).font(MiraTheme.Fonts.serif(16.5))
                            .foregroundStyle(e.isDone ? MiraTheme.pencil : MiraTheme.ink).strikethrough(e.isDone, color: MiraTheme.sub)
                        if onToday {
                            Text("ON TODAY").font(MiraTheme.Fonts.inter(10).weight(.bold)).tracking(1).foregroundStyle(MiraTheme.accentInk)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            ForEach(e.subtasks) { st in
                Button { session.performQuietly { $0.toggleSubtask(st.id, of: e) } } label: {
                    HStack(spacing: 8) {
                        TaskSquare(done: st.isDone, size: 15)
                        Text(st.title).font(MiraTheme.Fonts.inter(13.5))
                            .foregroundStyle(st.isDone ? MiraTheme.faint : MiraTheme.ink).strikethrough(st.isDone, color: MiraTheme.faint)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.leading, 28)
            }
        }
        .padding(.vertical, 5)
    }

    private func addTask(_ m: Milestone?) -> some View {
        InlineAdd(placeholder: "add a task", size: 15) { t in
            try session.perform { try $0.addTask(t, to: project, milestone: m) }
        }
        .padding(.leading, 28).padding(.vertical, 4)
    }

    // MARK: Side

    @ViewBuilder
    private var nextCard: some View {
        if let next = session.queries.nextTask(of: project) {
            VStack(alignment: .leading, spacing: 8) {
                Text("NEXT STEP").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.5).foregroundStyle(MiraTheme.faint)
                HStack(spacing: 12) {
                    Check(isDone: next.isDone, size: 22, label: next.title) { session.tick(next, leaves: true) }
                    Text(next.title).font(MiraTheme.Fonts.serif(21)).foregroundStyle(MiraTheme.ink).multilineTextAlignment(.leading)
                }
                if let m = next.liveMilestone {
                    Text("· \(m.title)").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [MiraTheme.Vision.nextLit, MiraTheme.card], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius).strokeBorder(MiraTheme.accent.opacity(0.3)))
            .miraCardShadow()
        }
    }

    private var notesCard: some View {
        let notes = (project.entries ?? []).filter { $0.deletedAt == nil && $0.kind == .note }.sorted { $0.createdAt > $1.createdAt }
        return Card {
            CalCardHead("Notes", meta: notes.isEmpty ? "" : "\(notes.count) filed")
            ForEach(notes) { n in
                Button { editing = EditorTarget(mode: .edit(n, day: n.day)) } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(n.title).font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.ink)
                        if !n.body.isEmpty {
                            Text(n.body).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub).lineLimit(2).multilineTextAlignment(.leading)
                        }
                        Text([n.topic, n.createdAt.formatted(.dateTime.month(.abbreviated).day())].compactMap { $0 }.joined(separator: " · "))
                            .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
                    .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            InlineAdd(placeholder: "type or write anything about \(project.title)…", size: 18, hand: true) { t in
                var d = EntryDraft(kind: .note, title: t)
                d.project = project
                try session.perform { try $0.add(d).1 }
            }
            .padding(14)
            .frame(minHeight: 90, alignment: .top)
            .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(MiraTheme.line))
            .padding(.top, 6)
        }
    }

    private var linked: [Entry] {
        (project.entries ?? []).filter { $0.deletedAt == nil && ($0.kind == .event || $0.isRepeating) }
            .sorted { ($0.day ?? .init(year: 9999, month: 1, day: 1)!) < ($1.day ?? .init(year: 9999, month: 1, day: 1)!) }
    }

    private var linkedIsEmpty: Bool { linked.isEmpty && project.links.isEmpty }

    @ViewBuilder
    private var linkedCard: some View {
        let linked = self.linked
        if !linked.isEmpty || !project.links.isEmpty {
            Card {
                CalCardHead("Linked")
                ForEach(linked) { e in
                    Button { editing = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                        HStack(spacing: 12) {
                            if e.isRepeating { LineIcon(.loop, size: 13) } else { Circle().fill(MiraTheme.ink).frame(width: 6, height: 6).frame(width: 13) }
                            Text(e.title.emojiSpaced).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            Spacer()
                            Text(when(e)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).lineLimit(1)
                        }
                        .foregroundStyle(MiraTheme.ink).padding(.vertical, 7).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if !project.links.isEmpty {
                    Text("LINKS AND FILES").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.5).foregroundStyle(MiraTheme.faint).padding(.top, 8)
                    ForEach(project.links, id: \.self) { l in
                        let url = URL(string: l).flatMap { $0.scheme?.hasPrefix("http") == true ? $0 : nil }
                        // A web link opens; plain words stay words (QA, Dec 19). A button either way,
                        // so VoiceOver and the keyboard reach it.
                        Button { if let url { openURL(url) } } label: {
                            HStack(spacing: 10) {
                                LineIcon(.link, size: 13).foregroundStyle(MiraTheme.sub)
                                Text(l).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                                Spacer()
                            }
                            .padding(.horizontal, 12).padding(.vertical, 9)
                            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(url == nil)
                        .accessibilityAddTraits(url == nil ? [] : .isLink)
                    }
                }
            }
        }
    }

    private func when(_ e: Entry) -> String {
        if e.isRepeating, let r = e.repeatRule { return Labels.repeatRule(r, today: session.today) }
        guard let d = e.day else { return "" }
        var s = "\(String(Weekday.name(d.weekday).prefix(3))) \(Labels.shortMonthName(d.month)) \(d.day)"
        if let m = e.startMinute { s += " · " + Labels.time(minute: m) }
        return s
    }
}

/// The project page's big % ring with "x of y tasks", sized with the text.
struct BigProjectRing: View {
    let progress: ProjectProgress
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 120
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [MiraTheme.accent2.opacity(0.14), .clear], center: .center, startRadius: 0, endRadius: size * 0.6))
            Circle().stroke(MiraTheme.Vision.track, lineWidth: 4).padding(10)
            Circle().trim(from: 0, to: shown || reduceMotion ? progress.fraction : 0)
                .stroke(MiraTheme.Vision.fill, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90)).padding(10)
                .animation(.easeOut(duration: 1), value: progress.fraction)
            VStack(spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text("\(progress.percent)").font(MiraTheme.Fonts.serif(34))
                    Text("%").font(MiraTheme.Fonts.inter(15)).foregroundStyle(MiraTheme.accent)
                }
                Text("\(progress.done) of \(progress.total) \(progress.total == 1 ? "task" : "tasks")").font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.sub)
            }
            .foregroundStyle(MiraTheme.ink)
            .lineLimit(1).minimumScaleFactor(0.5)
            .padding(18)
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.3).delay(0.15)) { shown = true } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(progress.percent) percent, \(progress.done) of \(progress.total) tasks done")
    }
}

/// ✎ on a milestone: its name, and a date (None or the shared day picker).
struct MilestoneSheet: View {
    let milestone: Milestone
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var day: LocalDay?
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Edit milestone").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                FieldLabel("Name")
                PlainField(placeholder: "What is it?", text: $title, failed: failed, submit: save)
                if failed { Text("Give it a name.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
                FieldLabel("Date")
                DayPicker(day: $day, today: session.today, noneLabel: "None", weekStart: session.weekStart)
                HStack {
                    Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                    Spacer()
                    Button("Save", action: save).buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.defaultAction)
                }
                .padding(.top, 6)
            }
            .padding(24)
        }
        .background(MiraTheme.paper)
        .onAppear { title = milestone.title; day = milestone.day }
    }

    private func save() {
        do {
            try session.perform { try $0.update(milestone, title: title, day: day) }
            dismiss()
        } catch {
            failed = true
        }
    }
}

/// A quiet italic "add a task" line that adds on Return.
struct InlineAdd: View {
    let placeholder: String
    var size: CGFloat = 15
    var hand = false
    let add: (String) throws -> Void
    @State private var text = ""
    @State private var failed = false
    var body: some View {
        TextField(placeholder, text: $text, axis: hand ? .vertical : .horizontal)
            .font(hand ? MiraTheme.Fonts.hand(size + 2) : MiraTheme.Fonts.serifItalic(size))
            .foregroundStyle(hand ? MiraTheme.handInk : MiraTheme.ink)
            .textFieldStyle(.plain)
            .onSubmit(commit)
            .submitLabel(.done)
            .overlay(alignment: .bottom) { if failed { Rectangle().fill(MiraTheme.danger).frame(height: 1) } }
    }
    private func commit() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        do { try add(t); text = ""; failed = false } catch { failed = true }
    }
}

/// Edit a project's title, why and deadline. An empty title or no deadline never wipes the old one by accident.
struct ProjectEditSheet: View {
    let project: Project
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var why = ""
    @State private var deadline: LocalDay?
    @State private var hard = false
    @State private var failed = false
    @State private var areaID: String?
    @State private var newArea: String?
    @State private var doneMeans = ""
    @State private var links: [String] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Edit project").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                ProjectTitleField(title: $title, failed: failed, submit: save)
                FieldLabel("Why")
                PlainField(placeholder: "Why it matters", text: $why)
                ProjectMoreFields(areaID: $areaID, newArea: $newArea, doneMeans: $doneMeans, links: $links)
                FieldLabel("Deadline")
                DayPicker(day: $deadline, today: session.today, noneLabel: "None", weekStart: session.weekStart)
                if deadline != nil {
                    HStack(spacing: 6) {
                        ChipButton("Soft", isOn: !hard) { hard = false }
                        ChipButton("Hard", isOn: hard) { hard = true }
                    }
                }
                HStack {
                    Button("Cancel") { dismiss() }
                        .buttonStyle(MiraButtonStyle(kind: .ghost))
                        .keyboardShortcut(.cancelAction)
                    Spacer()
                    Button("Save", action: save)
                        .buttonStyle(MiraButtonStyle(kind: .dark))
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
        }
        .background(MiraTheme.paper)
        .onAppear {
            title = project.title
            why = project.why
            deadline = project.deadline
            hard = project.deadlineKind == .hard
            areaID = project.area?.id.uuidString
            doneMeans = project.doneMeans
            links = project.links
        }
    }

    private func save() {
        // An archived area isn't offered, but a project already in one keeps it.
        let area = session.queries.areas().first { $0.id.uuidString == areaID }
            ?? (project.area?.id.uuidString == areaID ? project.area : nil)
        do {
            try session.perform {
                try $0.update(project, title: title, why: why, doneMeans: doneMeans, links: links, deadline: deadline,
                              deadlineKind: hard ? .hard : .soft, area: area,
                              newArea: areaID == ProjectMoreFields.newID ? newArea : nil)
            }
            dismiss()
        } catch {
            failed = true
        }
    }
}

/// Area, "done means" and links, the same on the new and edit sheets (call-out 39, Dec 19).
/// Areas are a dropdown: she can have any number of them. A new area is made when the sheet is
/// saved, not when it's named, so Cancel leaves nothing behind (review 05, architect 8).
struct ProjectMoreFields: View {
    @Binding var areaID: String?
    @Binding var newArea: String?
    @Binding var doneMeans: String
    @Binding var links: [String]
    @Environment(MiraSession.self) private var session
    @State private var newLink = ""
    @State private var badLink = false

    /// The dropdown's id for an area named here but not made yet.
    static let newID = "new-area"

    var body: some View {
        let _ = session.revision
        let options = session.queries.areas().map { MiraDropdown.Option(id: $0.id.uuidString, label: $0.name) }
            + (newArea.map { [MiraDropdown.Option(id: Self.newID, label: $0)] } ?? [])
        FieldLabel("Done means")
        PlainField(placeholder: "What finished looks like", text: $doneMeans)
        FieldLabel("Area")
        MiraDropdown("Pick an area", options: options, selection: $areaID, noneLabel: AreaGroup.noAreaName, newLabel: "New area…") { name in
            let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return nil }
            if let same = session.queries.areas().first(where: { $0.name.lowercased() == t.lowercased() }) { return same.id.uuidString }
            newArea = t
            return Self.newID
        }
        FieldLabel("Links")
        ForEach(Array(links.enumerated()), id: \.offset) { i, l in
            HStack(spacing: 8) {
                LineIcon(.link, size: 14).foregroundStyle(MiraTheme.sub)
                Text(l).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.ink).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 6)
                Button { links.remove(at: i) } label: { LineIcon(.close, size: 13).foregroundStyle(MiraTheme.sub) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove link")
            }
        }
        HStack(spacing: 8) {
            PlainField(placeholder: "Paste a link", text: $newLink, failed: badLink, submit: addLink)
            Button("Add", action: addLink)
                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                .disabled(newLink.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        if badLink {
            Text("That doesn't look like a link.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger)
        }
    }

    private func addLink() {
        var t = newLink.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        if !t.contains("://") { t = "https://" + t }
        guard let u = URL(string: t), u.host?.contains(".") == true, !t.contains(" ") else { badLink = true; return }
        links.append(t)
        newLink = ""
        badLink = false
    }
}
