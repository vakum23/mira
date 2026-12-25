import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Vision: Projects, Areas, Habits and Anytime, the same four tabs on every device (build 11). Detail pages open from the lists,
/// and the parent tab stays lit.
public struct VisionView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.miraLayout) private var miraLayout
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.openPlace) private var openPlace
    @State private var section: Section = .projects
    @State private var project: Project?
    @State private var habit: Habit?
    /// Where the open habit came from when that was another place (Today, Calendar): its back
    /// link names it and goes there (build 14, 5.6).
    @State private var habitFrom: Place?
    /// An area's page: the id of its group (`AreaGroup.id`).
    @State private var area: String?
    /// Each list's switch, in the header (build 10), kept here so the header can hold it.
    @State private var projectFilter: ProjectStatus?
    @State private var habitFilter: HabitsList.PhoneFilter = .all
    @State private var anytimeSort: AnytimeList.Sort = .yours
    @State private var scroll = ScrollPosition(edge: .top)

    enum Section: Hashable { case projects, areas, habits, anytime }

    /// What's on show, for starting each page at its top.
    private var place: String {
        "\(section)|\(project?.id.uuidString ?? "")|\(habit?.id.uuidString ?? "")|\(area ?? "")"
    }

    public init() {
        // Debug launch flag, for screenshots: -MiraVisionTab habits
        switch UserDefaults.standard.string(forKey: "MiraVisionTab") {
        case "habits": _section = State(initialValue: .habits)
        case "anytime": _section = State(initialValue: .anytime)
        case "areas": _section = State(initialValue: .areas)
        default: break
        }
    }

    /// The tabs: Areas is its own tab everywhere (prototype phone-mid-_vision_projects). On iPad
    /// and Mac it replaced the Focus | Areas switch on Projects (build 11), so the header is the
    /// tabs and at most one control there too.
    static let tabs: [(Section, String)] = [(.projects, "Projects"), (.areas, "Areas"), (.habits, "Habits"), (.anytime, "Anytime")]
    private var tabs: [(Section, String)] { Self.tabs }

    public var body: some View {
        content.onChange(of: session.opening, initial: true) { _, o in
            switch o {
            case .project(let id)?:
                session.opening = nil
                if let p = session.queries.projects().first(where: { $0.id == id }) { section = .projects; habit = nil; area = nil; project = p }
            case .habit(let id)?:
                session.opening = nil
                habitFrom = Self.cameFrom(session.openedFrom)
                session.openedFrom = nil
                section = .habits; project = nil; area = nil
                habit = session.queries.habits().first { $0.id == id }
            case .habits?: session.opening = nil; project = nil; habit = nil; area = nil; section = .habits
            case .anytime?: session.opening = nil; project = nil; habit = nil; area = nil; section = .anytime
            // A routine: the Habits tab, which opens it and clears the opening.
            case .routine?: project = nil; habit = nil; area = nil; section = .habits
            default: break
            }
        }
    }

    @ViewBuilder private var content: some View {
        let _ = session.revision
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let project, project.deletedAt == nil {
                    PageHeader("Vision", sections: tabs,
                               selection: Binding<Section>(get: { area != nil ? .areas : .projects }, set: { s in self.project = nil; area = nil; section = s }))
                    // Back names where it goes: the area's name, not "Area" (recheck N16).
                    backLink(area != nil ? (project.liveArea?.name.withoutLeadingEmoji ?? "Areas") : "Projects") { self.project = nil }
                    ProjectPage(project: project)
                } else if let habit, habit.deletedAt == nil, habit.archivedAt == nil {
                    PageHeader("Vision", sections: tabs,
                               selection: Binding<Section>(get: { .habits }, set: { s in self.habit = nil; habitFrom = nil; area = nil; section = s }))
                    backLink(Self.habitBackWord(habitFrom)) {
                        let from = habitFrom
                        self.habit = nil
                        habitFrom = nil
                        if let from { openPlace(from) }
                    }
                    HabitPage(habit: habit, gone: { self.habit = nil; habitFrom = nil })
                } else if let area {
                    PageHeader("Vision", sections: tabs,
                               selection: Binding<Section>(get: { .areas }, set: { s in self.area = nil; section = s }))
                    backLink("Areas") { self.area = nil }
                    AreaPage(groupID: area, open: { project = $0 }, gone: { self.area = nil })
                } else {
                    listHeader
                    switch section {
                    case .projects: ProjectsList(open: { project = $0 }, filter: projectFilter)
                    case .areas: AreasList(openArea: { area = $0 })
                    case .habits: HabitsList(open: { habitFrom = nil; habit = $0 }, phoneFilter: $habitFilter)
                    case .anytime: AnytimeList(sort: $anytimeSort)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .miraPagePadding(miraLayout, top: 20, bottom: 20)
        }
        // A new tab or page starts at its top, not where the last one was scrolled to.
        .scrollPosition($scroll)
        .onChange(of: place) { scroll.scrollTo(edge: .top) }
        .background(MiraTheme.paper)
        // The page's + (build 10): a project, an area on iPhone's Areas tab, a task inside a
        // project. Habits, Anytime and an area's page say for themselves.
        .offersAdd(addSpot)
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

    /// The place a habit was opened from, when it is another place than Vision.
    static func cameFrom(_ raw: String?) -> Place? {
        guard let raw, let p = Place(rawValue: raw), p != .vision else { return nil }
        return p
    }

    /// A habit page's back link: the place she came from ("Today"), else the Habits list.
    static func habitBackWord(_ from: Place?) -> String { from?.word ?? "Habits" }

    /// What this page says to the shell's +.
    private var addSpot: AddSpot? {
        if let project { return .project(project.id) }
        if habit != nil || area != nil { return .other }
        switch section {
        case .projects: return .vision(.projects)
        case .areas: return .vision(.areas)
        case .habits, .anytime: return nil
        }
    }

    private var headerPage: HeaderPage {
        switch section {
        case .projects: return .projects
        case .areas: return .areas
        case .habits: return .habits
        case .anytime: return .anytime
        }
    }

    /// The tabs and the list's one switch (build 10). No count line and no + here: counts sit with
    /// what they count, and the floating + adds.
    private var listHeader: some View {
        PageHeader("Vision", sections: tabs, selection: $section, control: headerPage.control) {
            switch section {
            case .projects: projectSwitch
            case .areas: EmptyView()
            case .habits:
                MiraSegment(HeaderPage.habitFilters.map { .init($0.0, $0.1) }, selection: $habitFilter, fill: true)
            case .anytime:
                MiraSegment(AnytimeList.Sort.allCases.map { .init($0, $0.rawValue) }, selection: $anytimeSort, fill: true)
            }
        }
    }

    /// All / Active / Paused / Someday / Done; the chosen one shows how many ("All 20").
    private var projectSwitch: some View {
        let all = session.queries.projects()
        return MiraSegment(HeaderPage.projectFilters.map { s, label in
            let n = all.filter { s == nil || $0.status == s }.count
            return .init(s, label, count: n, said: "\(n) \(n == 1 ? "project" : "projects")")
        }, selection: $projectFilter, fill: true)
    }

    private func backLink(_ label: String, action: @escaping () -> Void) -> some View {
        MiraBackLink(label, trim: 10, action: action)
            .keyboardShortcut(.cancelAction)
    }
}

// MARK: - Projects

/// Projects (prototype `vision.css` .pj-*): the status filter is in the page header (build 10); on
/// iPad and Mac Find a project sits over the list (Areas is its own tab, build 11). "In focus" cards;
/// then one list across areas. No milestones or tasks here: they're on the page.
struct ProjectsList: View {
    let open: (Project) -> Void
    /// The header's status filter; nil is All.
    let filter: ProjectStatus?
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var query = ""
    @State private var finding = false
    /// Where the list's top rests in the scroll view, so a pull down past it can be seen (2.14).
    @State private var restingTop: CGFloat?
    @FocusState private var findFocused: Bool
    @State private var width: CGFloat = 1100
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 260
    /// The empty page's "Add a project" (build 14, 5.44).
    @State private var addingProject = false

    var body: some View {
        let _ = session.revision
        let all = session.queries.projects()
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let matching = all.filter { q.isEmpty || $0.title.lowercased().contains(q) || $0.why.lowercased().contains(q) }
        let shown = matching.filter { filter == nil || $0.status == filter }
        let compact = sizeClass == .compact
        VStack(alignment: .leading, spacing: 18) {
            if !compact && ProjectsList.showsFind(projects: all.count, finding: finding) {
                // Find a project is a 44-point button until it's wanted, then the field; only past
                // eight projects, as Anytime's search (build 14, 5.71).
                HStack(spacing: 10) {
                    if finding { findField } else { Spacer(minLength: 0); findButton }
                }
            } else if Self.findsOnPhone(count: all.count, finding: finding) {
                // iPhone (2.14): with more than eight projects, pulling the list down shows the field.
                findField
            }
            if all.isEmpty {
                // No projects at all: what goes here, and a way to add one (build 14, 5.44).
                EmptyShelf(.projects) { addingProject = true }
            } else if shown.isEmpty {
                // A status picked with none in it says so, not "No projects yet." (QA, Dec 19). It
                // takes the list's place, so it can never show over another one.
                Text(!q.isEmpty ? "Nothing matches “\(query)”." : filter.map { "No \($0.rawValue) projects." } ?? "No projects yet.")
                    .font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
            } else {
                lists(shown, searching: !q.isEmpty, compact: compact).id(filter)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView).minY } action: { top in
            guard compact, all.count > Self.phoneFindFrom, !finding else { return }
            if let rest = restingTop, Self.pulled(top: top, rest: rest) {
                withAnimation(MiraTheme.Motion.spring) { finding = true }
                findFocused = true
            } else if restingTop == nil || top < restingTop! {
                restingTop = top
            }
        }
        .sheet(isPresented: $addingProject) { NewProjectSheet() }
    }

    /// iPhone shows Find a project once there are more than this many projects (2.14).
    static let phoneFindFrom = 8
    /// How far past its resting place the list is pulled before the find field shows.
    static let pullToFind: CGFloat = 56
    static func pulled(top: CGFloat, rest: CGFloat) -> Bool { top - rest >= pullToFind }
    static func findsOnPhone(count: Int, finding: Bool) -> Bool { finding && count > phoneFindFrom }

    @ViewBuilder
    private func lists(_ shown: [Project], searching: Bool, compact: Bool) -> some View {
        let focus = shown.filter(\.isInFocus)
        let rest = shown.filter { !$0.isInFocus }
        let tones = session.queries.areaTones()
        VStack(alignment: .leading, spacing: 18) {
            if !focus.isEmpty {
                sectionTitle("In focus", count: focus.count)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: min(cardWidth, 300)), spacing: 14, alignment: .top)], spacing: 14) {
                    ForEach(focus) { p in FocusProjectCard(project: p, dot: AreaTone.color(p.liveArea, tones), open: { open(p) }) }
                }
            }
            if !rest.isEmpty {
                // One list across areas, in her order (astrid, Dec 21: "pull them out of the area
                // headings"). Areas is the page that groups by area.
                // No "Projects" heading over the Projects tab (5.50); "Everything else" only under In focus.
                if !focus.isEmpty {
                    sectionTitle("Everything else", count: CountRules.section(rest.count, page: shown.count))
                }
                ProjectList(projects: rest, filter: filter, open: open)
            }
        }
    }

    /// Find a project shows past this many projects (or while a search is open).
    static let findPast = 8
    static func showsFind(projects: Int, finding: Bool) -> Bool { finding || projects > findPast }

    private var findButton: some View {
        Button { finding = true; findFocused = true } label: {
            LineIcon(.search, size: 17).foregroundStyle(MiraTheme.sub)
                .frame(minWidth: HitSize.full, minHeight: HitSize.full)
                .background(MiraTheme.paper2, in: Circle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel("Find a project")
    }

    private var findField: some View {
        HStack(spacing: 8) {
            LineIcon(.search, size: 13).foregroundStyle(MiraTheme.faint)
            TextField("Find a project", text: $query)
                .font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
                .focused($findFocused)
                .onSubmit { if query.isEmpty { finding = false } }
            Button { query = ""; finding = false } label: { LineIcon(.close, size: 12).foregroundStyle(MiraTheme.faint).hitArea() }
                .buttonStyle(.plain).accessibilityLabel("Stop finding")
        }
        .padding(.horizontal, 14).frame(minHeight: HitSize.full)
        .frame(maxWidth: 360)
        .background(MiraTheme.card, in: Capsule())
        .overlay(Capsule().strokeBorder(MiraTheme.line))
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func sectionTitle(_ t: String, count: Int?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(t).font(MiraTheme.Fonts.serifItalic(26)).foregroundStyle(MiraTheme.ink)
            if let count { Text("\(count)").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub) }
        }
    }
}

/// Areas as small cards: the emoji, the name and how much is in it. Never the projects themselves
/// (astrid, Dec 21). Two across on iPhone, one at large text. A tap opens the area. The Areas tab
/// shows this on every device.
struct AreaCards: View {
    let projects: [Project]
    let openArea: (String) -> Void
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @ScaledMetric(relativeTo: .body) private var narrow: CGFloat = 140
    @ScaledMetric(relativeTo: .body) private var roomy: CGFloat = 220
    @State private var acting: (group: AreaGroup, action: AreaAction)?
    @State private var addingArea = false

    /// What an area is, said when there are none yet (build 14, 5.66).
    static let explainer = "Parts of life, like home or money. Projects and tasks can belong to one."

    var body: some View {
        let groups = session.queries.areaGroups(projects, includeEmpty: true)
        let open = session.queries.openTasks(in: groups)
        let tones = session.queries.areaTones()
        // With no areas made, a lone "No area" card explained nothing: say what an area is, and
        // offer one. "No area" shows only once a real area exists (build 14, 5.66).
        if !AreaCards.hasAreas(groups) {
            VStack(alignment: .leading, spacing: 12) {
                Text(AreaCards.explainer).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Add an area") { addingArea = true }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .sheet(isPresented: $addingArea) { NewAreaSheet() }
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: min(300, sizeClass == .compact ? narrow : roomy)), spacing: 12, alignment: .top)], spacing: 12) {
                ForEach(groups) { g in
                    AreaDropTarget(group: g) {
                        // Drag an area onto another to put it first (prototype vision.js:577-581).
                        card(g, open: open[g.id] ?? 0, dot: AreaTone.color(g.area, tones)).modifier(DraggableArea(area: g.area))
                            // Press and hold for the same as the area's ⋯ (UX review P18).
                            .contextMenu {
                                if g.area != nil {
                                    Button("Rename…") { acting = (g, .rename) }
                                    Button("Archive…") { acting = (g, .archive) }
                                    ReorderMenuItems(areaMoves(g))
                                    Button("Delete…", role: .destructive) { acting = (g, .delete) }
                                }
                            }
                            // Dragging an area onto another already reorders (AreaDropTarget); these
                            // are the same moves for VoiceOver.
                            .accessibilityActions {
                                let mv = areaMoves(g)
                                if let up = mv.up { Button("Move up", action: up) }
                                if let down = mv.down { Button("Move down", action: down) }
                            }
                    }
                }
            }
            .areaActions(Binding(get: { acting }, set: { acting = $0 }))
        }
        ArchivedFold(rows: session.queries.archivedAreas().map { g in
            .init(id: g.areas[0].id, title: g.name) { session.perform { $0.unarchive(g.areas) } }
        })
    }

    /// True once a real area exists; the "No area" group alone doesn't count.
    static func hasAreas(_ groups: [AreaGroup]) -> Bool { groups.contains { $0.area != nil } }

    private func areaMoves(_ g: AreaGroup) -> ReorderMoves {
        guard let a = g.area else { return ReorderMoves() }
        return reorderMoves(a, in: session.queries.areas()) { a, _, t in session.perform { $0.moveArea(a, before: t) } }
    }

    private func card(_ g: AreaGroup, open n: Int, dot: Color?) -> some View {
        let line = AreaCount.line(projects: g.projects.filter { $0.status != .done }.count, open: n)
        return Button { openArea(g.id) } label: {
            VStack(alignment: .leading, spacing: 6) {
                if let e = g.name.leadingEmoji {
                    Text(e).font(MiraTheme.Fonts.inter(24)).lineLimit(1)
                } else {
                    Dot(dot ?? MiraTheme.line, size: MiraTheme.Metrics.areaDot).padding(.vertical, 9)
                }
                Text(g.name.withoutLeadingEmoji).font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                    .lineLimit(3).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text(line).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                    .multilineTextAlignment(.leading)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 124, maxHeight: .infinity, alignment: .topLeading)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .miraCardShadow()
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScale())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(g.name.withoutLeadingEmoji), \(line)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { openArea(g.id) }
        .accessibilityHint("Opens the area")
    }
}

/// An area as a drop target: a project dropped on it is filed under this area (or none),
/// and an area dropped on it moves to sit before it. Each with its Undo toast.
struct AreaDropTarget<Content: View>: View {
    let group: AreaGroup
    /// False for a heading that isn't an area ("Done").
    var accepts = true
    @ViewBuilder let content: Content
    @Environment(MiraSession.self) private var session
    @State private var over = false

    var body: some View {
        content.visionDrop($over) { items in
            guard accepts else { return false }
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

/// The Areas tab: every area as a card that opens its page.
struct AreasList: View {
    let openArea: (String) -> Void
    @Environment(MiraSession.self) private var session
    var body: some View {
        let _ = session.revision
        AreaCards(projects: session.queries.projects(), openArea: openArea)
    }
}

/// One area (prototype phone-mid-_vision_area, mac-mid-_vision_area): its name, how many projects,
/// its projects, and what's coming up in them. The page's + adds a project with the area set.
struct AreaPage: View {
    let groupID: String
    let open: (Project) -> Void
    /// Back to the areas, once this one is archived or deleted.
    var gone: () -> Void = {}
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 0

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
                    // The whole width, at the project page's size rule: never a word per line (Dec 21).
                    EmojiTitle(g.name)
                        .font(MiraTheme.Fonts.serifItalic(PageTitleSize.base(compact: sizeClass == .compact, large: PageTitleSize.isLarge(typeSize))))
                        .foregroundStyle(MiraTheme.ink)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // The count on its own line, then one row of actions, all one height (UI 34, 38).
                    Text(AreaCount.line(projects: g.projects.filter { $0.status != .done }.count, open: session.queries.openTasks(in: groups)[g.id] ?? 0))
                        .font(MiraTheme.Fonts.meta).foregroundStyle(MiraTheme.sub)
                    if g.area != nil { AreaMenu(group: g, gone: gone) }
                }
                if width >= 860 {
                    HStack(alignment: .top, spacing: 18) { projectsCard(g); comingUp(ahead).frame(width: MiraTheme.Metrics.sideColumn) }
                } else {
                    projectsCard(g)
                    comingUp(ahead)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .offersAdd(.area(g.area?.id.uuidString))
        } else {
            Text("This area isn't here any more.").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
        }
    }

    private func projectsCard(_ g: AreaGroup) -> some View {
        let live = g.projects.filter { $0.status != .done }, done = g.projects.filter { $0.status == .done }
        // No area dot here: every row is this area's (UI review 34). The page's + is the
        // one way to add, so there's no second "add a project" row.
        return Card {
            CalCardHead("Projects")
            VStack(alignment: .leading, spacing: 0) {
                if live.isEmpty && done.isEmpty {
                    Text("No projects yet.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                }
                ForEach(live) { p in
                    ProjectRow(project: p, open: { open(p) })
                        // Her order in the area: drag, or Move up / Move down.
                        .reorderable(VisionDrag.project, id: p.id.uuidString,
                                     moves: reorderMoves(p, in: live) { p, l, t in session.perform { $0.moveProject(p, in: l, before: t) } },
                                     drags: false) { id in
                            guard let moved = live.first(where: { $0.id.uuidString == id }) else { return }
                            session.perform { $0.moveProject(moved, in: live, before: p) }
                        }
                }
                if !done.isEmpty {
                    FoldSection("Done", id: "area.\(g.id).done", count: done.count) {
                        ForEach(done) { p in ProjectRow(project: p, open: { open(p) }) }
                    }
                }
            }
        }
    }

    private func comingUp(_ ahead: [Deadline]) -> some View {
        Card {
            CalCardHead("Coming up")
            if ahead.isEmpty {
                Text("Nothing dated yet.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            ForEach(ahead.prefix(8)) { d in
                // A row opens the project it names, a milestone's own project (2.3).
                Button { open(d.project) } label: {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(Labels.shortMonthName(d.day.month)) \(d.day.day)").font(MiraTheme.Fonts.inter(11.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                        .frame(minWidth: 48, alignment: .leading)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            // Only a must-do date has a mark (5.22).
                            if d.kind == .hard { DeadlineMark(hard: true) }
                            EmojiTitle(d.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink)
                        }
                        if let under = d.milestone != nil ? d.project.title : DeadlineWords.kind(hard: d.kind == .hard) {
                            Text(under).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                        }
                    }
                    Spacer(minLength: 0)
                    RelativeDate(DeadlinePace.label(due: d.day, today: session.today), soon: session.today.days(until: d.day) <= 7)
                    LineIcon(.chevR, size: 11).foregroundStyle(MiraTheme.faint)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
                .frame(minHeight: HitSize.full)
                }
                .buttonStyle(PressScale())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Opens \(d.project.title)")
                .accessibilityLabel("\(d.title), \(d.milestone != nil ? d.project.title + ", " : "")\(DeadlineWords.spokenKind(hard: d.kind == .hard)), \(DeadlinePace.label(due: d.day, today: session.today))")
            }
        }
    }
}

/// The deadline's pace: "● Must be done by Mar 31 · 104 days" or "◌ Jun 30" (the dashed mark says
/// soft; VoiceOver says it in words). A passed hard
/// deadline reads "3 days late", the words Ask and the nudges use (MiraCore `DeadlinePace`).
struct DeadlinePaceLine: View {
    let due: LocalDay
    let kind: DeadlineKind
    let today: LocalDay
    var body: some View {
        let hard = kind == .hard
        HStack(spacing: 6) {
            // Only a must-do date has a mark; a soft one is its date alone (5.22).
            if hard { DeadlineMark(hard: true) }
            // A hard deadline in ink, a soft one quiet.
            Text(DeadlineWords.line(due: due, hard: hard, today: today))
                .font(MiraTheme.Fonts.inter(12).weight(.medium)).foregroundStyle(hard ? MiraTheme.ink : MiraTheme.sub)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(DeadlineWords.spoken(due: due, hard: kind == .hard, today: today))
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
    @FocusState private var field: Field?

    /// Return moves down these; only Create creates (build 14, 5.41).
    enum Field: Hashable { case title, why, doneMeans, steps }

    var body: some View {
        VStack(spacing: 0) {
        FormSheetTitle("New project")
            .padding(.horizontal, 24).padding(.top, 18).padding(.bottom, 8)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ProjectTitleField(title: $title, failed: failed, submit: { field = .why })
                    .focused($field, equals: .title)
                FieldLabel("Why")
                PlainField(placeholder: "Why it matters", text: $why, submit: { field = .doneMeans })
                    .focused($field, equals: .why)
                FieldLabel("Done means")
                PlainField(placeholder: ProjectMoreFields.doneMeansHint, text: $doneMeans, submit: { field = .steps })
                    .focused($field, equals: .doneMeans)
                ProjectMoreFields(areaID: $chosenArea, newArea: $newArea, links: $links, part: .area)
                FieldLabel("Deadline")
                DayPicker(day: $deadline, today: session.today, noneLabel: "None", weekStart: session.weekStart)
                if deadline != nil {
                    HStack(spacing: 6) {
                        // Plain words, not hard/soft (build 13, 3.7).
                        ChipButton(DeadlineWords.softWords, isOn: !hard) { hard = false }
                        ChipButton(DeadlineWords.hardWords, isOn: hard) { hard = true }
                    }
                }
                FieldLabel("First steps, one per line")
                TextEditor(text: $steps)
                    .font(MiraTheme.Fonts.body)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 90)
                    .padding(8)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
                    .focused($field, equals: .steps)
                // Links last: the least needed (build 14, 5.41).
                ProjectMoreFields(areaID: $chosenArea, newArea: $newArea, links: $links, part: .links)
            }
            .padding(24)
        }
        }
        .formButtonBar { FormFooter(saveWord: "Create", save: create) }
        .background(MiraTheme.paper)
        .onAppear {
            if chosenArea == nil { chosenArea = areaID }
            if title.isEmpty { field = .title }
        }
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
            field = .title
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
        PlainField(placeholder: "What is it?", text: $title, failed: failed, wraps: true, submit: submit)
        if failed { Text(FormWords.needsName).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
    }
}

// MARK: - Project page

/// One project (prototype `.pp-*`): area kicker, big italic title, status / deadline / In focus /
/// Edit pills and a big % ring; Why and Done means; milestones on a timeline with their tasks and
/// subtasks; beside them the next step, notes filed to the project, and what's linked. On iPhone
/// the parts sit under a Plan | About | Notes | Linked switch instead of one long scroll.
struct ProjectPage: View {
    let project: Project
    @Environment(MiraSession.self) private var session
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editing: EditorTarget?
    @State private var confirmDelete = false
    @State private var confirmFinish = false
    @State private var editingProject = false
    @State private var editingDeadline = false
    @State private var movingTask: Entry?
    @State private var editingMilestone: Milestone?
    /// Reached milestones she unfolded with their "n of n ⌄".
    @State private var unfolded: Set<UUID> = []
    @State private var width: CGFloat = 1100
    @State private var part: Part = .plan

    enum Part: Hashable { case plan, about, notes, linked }

    var body: some View {
        let _ = session.revision
        let wide = width >= 900
        VStack(alignment: .leading, spacing: 18) {
            head
            if wide {
                HStack(alignment: .top, spacing: 18) {
                    VStack(spacing: 18) { aboutCard; milestonesCard }.frame(maxWidth: .infinity)
                    VStack(spacing: 18) { nextCard; notesCard; linkedCard }.frame(width: MiraTheme.Metrics.sideColumn)
                }
            } else if sizeClass == .compact {
                MiraSegment([.init(Part.plan, "Plan"), .init(.about, "About"), .init(.notes, "Notes"), .init(.linked, "Linked")],
                            selection: $part, small: true).fixedSize()
                switch part {
                case .plan: nextCard; milestonesCard
                case .about:
                    if project.why.isEmpty && project.doneMeans.isEmpty {
                        Text("No why yet.").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.pencil)
                    }
                    aboutCard
                case .notes: notesCard
                // Named for the card it holds (build 13, 3.10: was "Activity").
                case .linked:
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
        .sheet(isPresented: $editingDeadline) { ProjectDeadlineSheet(project: project) }
        .sheet(item: $movingTask) { e in
            MoveToSheet(title: e.title, today: session.today, current: e.day, startMinute: e.startMinute,
                        durationMinutes: e.durationMinutes, weekStart: session.weekStart, anytime: e.kind != .event) { target in
                session.perform { $0.move(e, to: target, scope: e.isRepeating ? .thisDayOnly : .everyTime, from: e.isRepeating ? session.today : nil) }
            }
        }
        .sheet(item: $editingMilestone) { MilestoneSheet(milestone: $0) }
        .sheet(isPresented: $confirmFinish) {
            let open = session.queries.stillOpen(in: project)
            ConfirmSheet(title: "Finish \(project.title.withoutDoneMark)?",
                         message: FinishWordsProject.sheet(milestones: open.milestones, tasks: open.tasks),
                         confirmLabel: open.tasks > 0 ? FinishWordsProject.deleteThemToo : "Finish", danger: open.tasks > 0,
                         secondaryLabel: open.tasks > 0 ? FinishWordsProject.keepThem : nil,
                         secondary: open.tasks > 0 ? { session.perform { $0.finish(project, deleteOpen: false) } } : nil) {
                session.perform { $0.finish(project, deleteOpen: open.tasks > 0) }
            }
        }
        .sheet(isPresented: $confirmDelete) {
            let open = session.queries.tasks(of: project).count
            if open > 0 {
                // Her tasks are hers: she says whether they stay or go too (review 05, architect 2).
                ConfirmSheet(title: "Delete \(project.title)?",
                             message: DeleteWords.project(tasks: open),
                             confirmLabel: "Delete them too", secondaryLabel: "Keep its tasks",
                             secondary: { session.perform { $0.delete(project, tasks: .keep) } }) {
                    session.perform { $0.delete(project, tasks: .delete) }
                }
            } else {
                ConfirmSheet(title: "Delete \(project.title)?", message: DeleteWords.goesToTrash, confirmLabel: "Delete") {
                    session.perform { $0.delete(project, tasks: .keep) }
                }
            }
        }
    }

    // MARK: Head

    private var head: some View {
        let prog = session.queries.progress(of: project)
        let compact = sizeClass == .compact
        return HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                kicker
                // A size down on a phone, and smaller again at large text, so it wraps whole
                // instead of shrinking or cutting off; its emoji stays with the first word (UI 26, 47).
                Text(project.title.emojiHeld)
                    .font(MiraTheme.Fonts.serifItalic(PageTitleSize.base(compact: compact, large: PageTitleSize.isLarge(typeSize))))
                    .foregroundStyle(MiraTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                // One row of actions, all one height (UI 26, 38): status, deadline, Finish, and ···
                // for Edit, focus and Delete. Focus shows in the kicker, not as a status-like chip.
                FlowRow(spacing: 8) {
                    MiraMenu {
                        ForEach(ProjectStatus.allCases, id: \.self) { s in
                            Button(s.label) {
                                if s == .done { askFinish() } else { session.perform { $0.update(project) { $0.status = s } } }
                            }
                        }
                    } label: {
                        pill { HStack(spacing: 6) { Text(project.status.label); LineIcon(.chev, size: 11).foregroundStyle(MiraTheme.sub) } }
                    }
                    .accessibilityLabel("Status, \(project.status.label)")
                    // The deadline pill opens just the deadline (build 13, 3.10).
                    Button { editingDeadline = true } label: {
                        pill {
                            if let due = project.deadline {
                                DeadlinePaceLine(due: due, kind: project.deadlineKind ?? .soft, today: session.today)
                            } else {
                                Text("Add a deadline").foregroundStyle(MiraTheme.sub)
                            }
                        }
                    }
                    .buttonStyle(PressScale())
                    // Finishing is its own act, not a status in a list (UX review W10).
                    // Finish and ··· wrap together, so ··· never sits alone on a row; Finish is a
                    // quiet ghost pill until the project is nearly done (UI recheck R3).
                    HStack(spacing: 8) {
                    // Out in the open only once every step is done; until then it waits in ··· so it
                    // isn't as loud as the status on a new project (5.50).
                    if project.status != .done && ProjectFinish.isAllDone(prog) {
                        Button(action: askFinish) {
                            HStack(spacing: 6) { LineIcon(.check, size: 12); Text("Finish project") }
                        }
                        .buttonStyle(MiraButtonStyle(kind: .dark))
                    }
                    MiraMenu {
                        Button("Edit project…") { editingProject = true }
                        if project.status != .done && !ProjectFinish.isAllDone(prog) {
                            Button("Finish project…", action: askFinish)
                        }
                        // In focus is for active projects only: a paused or someday project isn't offered it.
                        if project.status == .active {
                            Button(project.isFocus ? "Take out of focus" : "Put in focus") {
                                session.perform { $0.setFocus(project, !project.isFocus) }
                            }
                        }
                        Divider()
                        Button("Delete project…", role: .destructive) { confirmDelete = true }
                    } label: {
                        HeaderMore()
                    }
                    .accessibilityLabel("More for \(project.title.withoutDoneMark)")
                    }
                }
                .padding(.top, 4)
                // On a phone the ring would squeeze the title: a line and a bar instead. A finished
                // project reads finished, not a part-way percent (recheck N8).
                if compact, let at = finishedLine {
                    Text(at).font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub).padding(.top, 6)
                } else if compact && !prog.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(prog.percent)% · " + BigProjectRing.words(prog).replacingOccurrences(of: "\n", with: " · "))
                            .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                            .fixedSize(horizontal: false, vertical: true)
                        ProgressLine(prog.fraction)
                    }
                    .padding(.top, 6)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(prog.percent) percent, \(BigProjectRing.words(prog).replacingOccurrences(of: "\n", with: ", "))")
                }
            }
            if !compact {
                Spacer(minLength: 12)
                // An empty project says nothing about progress, not "0% · 0 of 0" (QA Q13).
                if let at = finishedLine {
                    FinishedRing(words: at)
                } else if !prog.isEmpty {
                    BigProjectRing(progress: prog)
                }
            }
        }
    }

    /// "Finished Dec 21" for a done project; nil otherwise.
    private var finishedLine: String? {
        guard project.status == .done else { return nil }
        return project.finishedAt.map { "Finished \($0.formatted(.dateTime.month(.abbreviated).day()))" } ?? "Finished"
    }

    /// "WRITING · IN FOCUS": its area, and whether it's in focus, on one line that never wraps.
    @ViewBuilder private var kicker: some View {
        let parts = [project.liveArea?.name.withoutLeadingEmoji, project.isInFocus ? "In focus" : nil].compactMap { $0 }
        if !parts.isEmpty {
            HStack(spacing: 6) {
                // The dot beside the area's name is the area's own colour, as on its rows; no area
                // (or one with its own emoji), no dot. In focus is said in words (build 14 review).
                if let area = project.liveArea, area.name.leadingEmoji == nil,
                   let tone = AreaTone.color(area, session.queries.areaTones()) {
                    Dot(tone, size: MiraTheme.Metrics.smallDot)
                }
                Text(parts.joined(separator: " · ").uppercased())
                    .font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.6).foregroundStyle(MiraTheme.faint)
                    .lineLimit(1).truncationMode(.tail)
            }
            .sensoryFeedback(.selection, trigger: project.isFocus)
        }
    }

    /// With nothing open it finishes at once, with Undo; otherwise it asks what happens to the rest.
    private func askFinish() {
        let open = session.queries.stillOpen(in: project)
        if open.milestones + open.tasks == 0 {
            session.perform { $0.finish(project, deleteOpen: false) }
        } else {
            confirmFinish = true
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
        let all = session.queries.orderedTasks(of: project)
        let ordered = all.filter { $0.status != .letGo }
        let letGone = all.filter { $0.status == .letGo }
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
                // Tasks let go before build 13 (it had "Finish, let them go"), each able to come
                // back. Nothing new lands here; the fold stays while it has any (1.5).
                if !letGone.isEmpty {
                    FoldSection("Let go earlier · \(letGone.count) \(letGone.count == 1 ? "task" : "tasks")", id: "project.\(project.id.uuidString).letgo") {
                        ForEach(letGone) { e in
                            HStack(spacing: 10) {
                                Text(e.title.emojiSpaced).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.pencil)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Button("Put back") { session.perform { $0.bringBack(e) } }
                                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .padding(.top, 6)
                }
                HStack(spacing: 12) {
                    Ring(MiraTheme.faint, dash: [2, 3], size: MiraTheme.Metrics.milestone - 2)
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
                // A milestone is a big step: it says so, with Undo (UX review W11).
                Button { session.perform { $0.toggleReached(m) } } label: {
                    ZStack {
                        Circle().fill(MiraTheme.card)
                        Circle().strokeBorder(reached ? MiraTheme.sub : isCurrent ? MiraTheme.accent : MiraTheme.faint, lineWidth: 1.5)
                        if reached { TickShape().stroke(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)).padding(5) }
                    }
                    .frame(width: MiraTheme.Metrics.milestone, height: MiraTheme.Metrics.milestone)
                    .shadow(color: isCurrent ? MiraTheme.accent.opacity(0.55) : .clear, radius: 7)
                    .contentShape(Circle().inset(by: -12))
                }
                .buttonStyle(PressScale())
                // Reached or not, the circle answers, with Undo (QA Q14).
                .accessibilityLabel(reached ? "\(m.title), reached" : m.title)
                .accessibilityHint(reached ? "Reopens it" : "Marks it reached")
                if !last { Rule(weight: MiraTheme.Metrics.markRule, axis: .vertical).frame(maxHeight: .infinity) }
            }
            .padding(.top, 6)
            VStack(alignment: .leading, spacing: 0) {
                // The title first, at the row's full width; its date and count under it (UI review 25).
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(m.title).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(reached ? MiraTheme.faint : MiraTheme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        // ✎: rename it and set its date (prototype pp milestone row).
                        Button { editingMilestone = m } label: {
                            LineIcon(.pencil, size: 12).foregroundStyle(MiraTheme.faint).frame(minWidth: 44, minHeight: 32).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Edit \(m.title)")
                    }
                    if m.day != nil || !tasks.isEmpty {
                        HStack(spacing: 10) {
                            if let d = m.day {
                                Text("\(Labels.shortMonthName(d.month)) \(d.day)").font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                            }
                            if !tasks.isEmpty {
                                Button {
                                    guard reached else { return }
                                    withAnimation(MiraTheme.Motion.ease) {
                                        if unfolded.contains(m.id) { unfolded.remove(m.id) } else { unfolded.insert(m.id) }
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text("\(tasks.filter(\.isDone).count) of \(tasks.count) done").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                                        if reached {
                                            LineIcon(.chev, size: 11).foregroundStyle(MiraTheme.faint).rotationEffect(.degrees(folded ? 0 : 180))
                                        }
                                    }
                                    .frame(minHeight: 28).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(!reached)
                                .accessibilityLabel(folded ? "Show the steps of \(m.title)" : "\(tasks.filter(\.isDone).count) of \(tasks.count) done")
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
                .contextMenu {
                    Button("Edit milestone…") { editingMilestone = m }
                    Button(reached ? "Not reached" : "Mark reached") { session.perform { $0.toggleReached(m) } }
                    ReorderMenuItems(milestoneMoves(m))
                    Button("Delete milestone", role: .destructive) { session.perform { $0.delete(m) } }
                }
                // Her order for milestones: drag one onto another, or Move up / Move down.
                .reorderable("mira.milestone:", id: m.id.uuidString, moves: milestoneMoves(m), menu: false) { id in
                    guard let moved = project.orderedMilestones.first(where: { $0.id.uuidString == id }) else { return }
                    session.perform { $0.moveMilestone(moved, before: m) }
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
        // A repeating task is ticked for today, read from today's occurrence (never the series').
        let done = session.queries.isDone(e, on: session.today)
        let onToday = e.day == session.today && !done
        // A repeat's menu moves today's time; a one-off's, from its own day (review R).
        let quick = QuickMove.choice(for: e.isRepeating ? session.today : e.day, today: session.today)
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 10) {
                Check(isDone: done, size: 18, label: e.title) { session.tick(e, on: e.isRepeating ? session.today : nil) }
                Button { editing = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            EmojiTitle(e.title).font(MiraTheme.Fonts.serif(16.5))
                                .foregroundStyle(done ? MiraTheme.pencil : MiraTheme.ink).strikethrough(done, color: MiraTheme.sub)
                            if e.isRepeating { RepeatMark() }
                        }
                        if onToday {
                            Text("ON TODAY").font(MiraTheme.Fonts.inter(10).weight(.bold)).tracking(1).foregroundStyle(MiraTheme.accentInk)
                        } else if !e.isDone, let when = whenLine(e) {
                            // Its date (and time), like rows everywhere else (astrid, Dec 21).
                            Text(when).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            setDateSuggestion(e).padding(.leading, 28)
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
        // Her order: drag it within or into another milestone, or Move up / down / to….
        .reorderable(VisionDrag.entry, id: e.id.uuidString, moves: taskMoves(e), menu: false) { id in
            guard let moved = session.queries.tasks(of: project).first(where: { $0.id.uuidString == id }) else { return }
            session.perform { $0.moveTask(moved, to: e.liveMilestone, before: e) }
        }
        // The one row menu (build 13, 2.13); the milestone choices keep their own words.
        .contextMenu {
            TaskRowMenuItems(edit: { editing = EditorTarget(mode: .edit(e, day: e.day), direct: true) },
                             moveTo: { movingTask = e },
                             // The real tomorrow; a task already on tomorrow gets "Today" (review R).
                             tomorrow: done ? nil : { session.perform { $0.move(e, to: .day(quick.target(today: session.today)), scope: e.isRepeating ? .thisDayOnly : .everyTime, from: e.isRepeating ? session.today : nil) } },
                             quick: quick,
                             moves: taskMoves(e)) { session.perform { $0.delete(e) } }
        }
    }

    /// "Today", "Fri, Jan 9 · 3 PM", "Every week": when a task is, or nil when it has no date.
    private func whenLine(_ e: Entry) -> String? {
        if e.isRepeating { return Labels.repeatRule(e.repeatRule, today: session.today) }
        guard let d = e.day else { return nil }
        let day = Labels.day(d, today: session.today)
        return e.startMinute.map { day + " · " + Labels.time(minute: $0) } ?? day
    }

    /// "Set date: Dec 31?" for an undated task whose title names a month. Only on her tap.
    @ViewBuilder
    private func setDateSuggestion(_ e: Entry) -> some View {
        if !e.isDone, e.day == nil, !e.isRepeating, let d = MonthInTitle.suggestion(for: e.title, today: session.today) {
            Button("Set date: \(Labels.shortMonthName(d.month)) \(d.day)?") { session.perform { $0.move(e, to: .day(d)) } }
                .font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.accentInk)
                .buttonStyle(.plain).frame(minHeight: 28)
        }
    }

    private func milestoneMoves(_ m: Milestone) -> ReorderMoves {
        reorderMoves(m, in: project.orderedMilestones) { m, _, t in session.perform { $0.moveMilestone(m, before: t) } }
    }

    /// Up and down within its milestone; "Move to…" any other milestone, or Other steps.
    private func taskMoves(_ e: Entry) -> ReorderMoves {
        let mine = session.queries.orderedTasks(of: project).filter { $0.status != .letGo && $0.liveMilestone?.id == e.liveMilestone?.id }
        var moves = reorderMoves(e, in: mine) { e, l, t in session.perform { $0.moveTask(e, to: e.liveMilestone, before: t) } }
        var to: [(title: String, move: () -> Void)] = project.orderedMilestones.filter { $0.id != e.liveMilestone?.id }.map { m in
            (m.title, { session.perform { $0.moveTask(e, to: m, before: nil) } })
        }
        if e.liveMilestone != nil, !project.orderedMilestones.isEmpty {
            to.append(("Other steps", { session.perform { $0.moveTask(e, to: nil, before: nil) } }))
        }
        moves.destinations = to
        // "Move to…" is the day; these are milestones (one word, one meaning: build 13).
        moves.destinationsLabel = "Move to milestone…"
        return moves
    }

    private func addTask(_ m: Milestone?) -> some View {
        // The normal add row, as lists have it: a + and "Add a task" in the row's own size, not a
        // tiny faint italic line (5.50).
        HStack(spacing: 10) {
            LineIcon(.plus, size: 14).foregroundStyle(MiraTheme.sub)
            InlineAdd(placeholder: "Add a task", size: 16) { t in
                // Read like every add form: "call the venue friday" is "call the venue", on Friday.
                let d = session.queries.readWhen(EntryDraft(title: t, project: project, milestone: m), today: session.today)
                try session.perform { try $0.add(d).1 }
            }
        }
        .frame(minHeight: 44)
        .padding(.leading, 6)
        // Dropped here, a task goes last in this milestone.
        .reorderEnd(VisionDrag.entry) { id in
            guard let moved = session.queries.tasks(of: project).first(where: { $0.id.uuidString == id }) else { return }
            session.perform { $0.moveTask(moved, to: m, before: nil) }
        }
    }

    // MARK: Side

    /// Under the next step, the milestone it's in: "In find a venue", or nothing (build 14, 5.79:
    /// it said "· find a venue", a dot with nothing before it).
    static func milestoneLine(_ title: String?) -> String? {
        guard let t = title?.trimmingCharacters(in: .whitespaces), !t.isEmpty else { return nil }
        return "In \(t.emojiSpaced)"
    }

    @ViewBuilder
    private var nextCard: some View {
        if let next = session.queries.nextTask(of: project, today: session.today) {
            VStack(alignment: .leading, spacing: 8) {
                Text("NEXT STEP").font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.5).foregroundStyle(MiraTheme.faint)
                HStack(spacing: 12) {
                    Check(isDone: session.queries.isDone(next, on: session.today), size: 22, label: next.title) {
                        session.tick(next, on: next.isRepeating ? session.today : nil, leaves: true)
                    }
                    EmojiTitle(next.title).font(MiraTheme.Fonts.serif(21)).foregroundStyle(MiraTheme.ink).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if next.isRepeating { RepeatMark() }
                }
                if let when = whenLine(next) {
                    Text(when).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                }
                setDateSuggestion(next)
                if let m = Self.milestoneLine(next.liveMilestone?.title) {
                    Text(m).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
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
                    .edgeRule(.bottom)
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
                    // A repeating task gets the task's box (today's occurrence) and a ↻ badge by
                    // its title; an event keeps its dot.
                    let task = e.kind == .task
                    let done = task && session.queries.isDone(e, on: session.today)
                    HStack(spacing: 12) {
                        if task {
                            Check(isDone: done, size: 18, label: e.title) { session.tick(e, on: session.today) }
                        }
                        Button { editing = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                            TitleRow(spacing: 12) {
                                HStack(spacing: 12) {
                                    if !task { Dot(MiraTheme.ink, size: MiraTheme.Metrics.smallDot).frame(width: MiraTheme.Metrics.dotColumn) }
                                    EmojiTitle(e.title).font(MiraTheme.Fonts.serif(16))
                                        .foregroundStyle(done ? MiraTheme.pencil : MiraTheme.ink).strikethrough(done, color: MiraTheme.sub)
                                        .ownWords()
                                    if e.isRepeating { RepeatMark() }
                                }
                            } trailing: {
                                Text(when(e)).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).quietWords()
                            }
                            .foregroundStyle(MiraTheme.ink).padding(.vertical, 7).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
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
                                Text(l).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).ownWords()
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
/// A done project's ring: whole, with a tick and when it was finished.
struct FinishedRing: View {
    let words: String
    @ScaledMetric(relativeTo: .title) private var size: CGFloat = 120
    var body: some View {
        ZStack {
            Circle().stroke(MiraTheme.Vision.fill, lineWidth: 4).padding(10)
            VStack(spacing: 6) {
                TickShape().stroke(MiraTheme.Vision.fill, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .frame(width: MiraTheme.Metrics.stampTick.width, height: MiraTheme.Metrics.stampTick.height)
                Text(words).font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.sub)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
            }
            .padding(22)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words)
    }
}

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
                Text(BigProjectRing.words(progress)).font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.sub)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(MiraTheme.ink)
            .lineLimit(2).minimumScaleFactor(0.5)
            .padding(18)
        }
        .frame(width: size, height: size)
        .onAppear { withAnimation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.3).delay(0.15)) { shown = true } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(progress.percent) percent, \(BigProjectRing.words(progress).replacingOccurrences(of: "\n", with: ", "))")
    }

    /// "1 of 3 milestones" over "4 of 9 tasks"; what there is of each.
    static func words(_ p: ProjectProgress) -> String {
        var lines: [String] = []
        if p.milestones > 0 { lines.append("\(p.reached) of \(p.milestones) \(p.milestones == 1 ? "milestone" : "milestones")") }
        if p.total > 0 || p.milestones == 0 { lines.append("\(p.done) of \(p.total) \(p.total == 1 ? "task" : "tasks")") }
        return lines.joined(separator: "\n")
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
        VStack(spacing: 0) {
        FormSheetTitle("Edit milestone")
            .padding(.horizontal, 24).padding(.top, 18).padding(.bottom, 8)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                FieldLabel("Name")
                PlainField(placeholder: "What is it?", text: $title, failed: failed, submit: save)
                if failed { Text(FormWords.needsName).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
                FieldLabel("Date")
                DayPicker(day: $day, today: session.today, noneLabel: "None", weekStart: session.weekStart)
            }
            .padding(24)
        }
        }
        .formButtonBar { FormFooter(save: save) }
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

/// A quiet italic "add a task" line that adds on Return, and keeps the cursor for the next one,
/// as lists do (build 14, 5.42). Return on an empty line finishes.
struct InlineAdd: View {
    let placeholder: String
    var size: CGFloat = 15
    var hand = false
    let add: (String) throws -> Void
    @State private var text = ""
    @State private var failed = false
    @FocusState private var focused: Bool
    var body: some View {
        TextField(placeholder, text: $text, axis: hand ? .vertical : .horizontal)
            .font(hand ? MiraTheme.Fonts.hand(size + 2) : MiraTheme.Fonts.serifItalic(size))
            .foregroundStyle(hand ? MiraTheme.handInk : MiraTheme.ink)
            .textFieldStyle(.plain)
            .focused($focused)
            .onSubmit(commit)
            .submitLabel(.return)
            .edgeRule(.bottom, MiraTheme.danger, when: failed)
    }
    private func commit() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { focused = false; return }
        do {
            try add(t)
            text = ""
            failed = false
            // Return gives up the keyboard on its own: take it straight back, on this same line.
            focused = true
            Task { @MainActor in focused = true }
        } catch { failed = true }
    }
}

/// Just a project's deadline: the date picker, open, and the two kinds (build 13, 3.10).
struct ProjectDeadlineSheet: View {
    let project: Project
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var deadline: LocalDay?
    @State private var hard = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                FormSheetTitle("Deadline")
                DayPicker(day: $deadline, today: session.today, noneLabel: "None", weekStart: session.weekStart, startsOpen: true)
                if deadline != nil {
                    HStack(spacing: 6) {
                        ChipButton(DeadlineWords.softWords, isOn: !hard) { hard = false }
                        ChipButton(DeadlineWords.hardWords, isOn: hard) { hard = true }
                    }
                }
            }
            .padding(24)
        }
        .formButtonBar { FormFooter(onCard: true) {
            session.perform { $0.setDeadline(project, to: deadline, kind: hard ? .hard : .soft) }
            dismiss()
        } }
        .onAppear {
            deadline = project.deadline
            hard = project.deadlineKind == .hard
        }
        .miraSheet(.small)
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
        VStack(spacing: 0) {
        FormSheetTitle("Edit project")
            .padding(.horizontal, 24).padding(.top, 18).padding(.bottom, 8)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ProjectTitleField(title: $title, failed: failed, submit: save)
                FieldLabel("Why")
                PlainField(placeholder: "Why it matters", text: $why)
                FieldLabel("Done means")
                PlainField(placeholder: ProjectMoreFields.doneMeansHint, text: $doneMeans)
                ProjectMoreFields(areaID: $areaID, newArea: $newArea, links: $links, part: .area)
                FieldLabel("Deadline")
                DayPicker(day: $deadline, today: session.today, noneLabel: "None", weekStart: session.weekStart)
                if deadline != nil {
                    HStack(spacing: 6) {
                        // Plain words, not hard/soft (build 13, 3.7).
                        ChipButton(DeadlineWords.softWords, isOn: !hard) { hard = false }
                        ChipButton(DeadlineWords.hardWords, isOn: hard) { hard = true }
                    }
                }
                // Links last, as on New project (build 14, 5.41).
                ProjectMoreFields(areaID: $areaID, newArea: $newArea, links: $links, part: .links)
            }
            .padding(24)
        }
        }
        .formButtonBar { FormFooter(save: save) }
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
    @Binding var links: [String]
    /// The area sits with the other words; the links go last on both sheets (build 14, 5.41).
    let part: Part
    @Environment(MiraSession.self) private var session
    @State private var newLink = ""
    @State private var badLink = false

    /// The dropdown's id for an area named here but not made yet.
    static let newID = "new-area"
    static let doneMeansHint = "What finished looks like"

    enum Part { case area, links }

    var body: some View {
        switch part {
        case .area: areaField
        case .links: linksField
        }
    }

    @ViewBuilder private var areaField: some View {
        let _ = session.revision
        let options = session.queries.areas().map { MiraDropdown.Option(id: $0.id.uuidString, label: $0.name) }
            + (newArea.map { [MiraDropdown.Option(id: Self.newID, label: $0)] } ?? [])
        FieldLabel("Area")
        MiraDropdown("Pick an area", options: options, selection: $areaID, noneLabel: AreaGroup.noAreaName, newLabel: "New area…") { name in
            let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return nil }
            if let same = session.queries.areas().first(where: { $0.name.lowercased() == t.lowercased() }) { return same.id.uuidString }
            newArea = t
            return Self.newID
        }
    }

    @ViewBuilder private var linksField: some View {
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

/// The "···" at the end of a page's header actions: as tall as the pills beside it (UI review 38).
/// It grows with the text as the pills do, so it never sits small beside a large "Edit" (final
/// recheck F5): a hidden word in the pills' own font sets its height.
struct HeaderMore: View {
    @ScaledMetric(relativeTo: .callout) private var scale: CGFloat = 1

    var body: some View {
        Text("Edit").font(Font.custom("Inter", size: 13, relativeTo: .callout).weight(.semibold))
            .hidden()
            .frame(minWidth: 44 * max(1, scale * 0.8), minHeight: 34)
            .overlay { LineIcon(.dots, size: 15 * max(1, scale * 0.8)).foregroundStyle(MiraTheme.sub) }
            .overlay(Capsule().strokeBorder(MiraTheme.line))
            .contentShape(Capsule())
    }
}

/// A deadline's mark: a filled dot for hard, a dashed ring for soft (which then needs no words).
struct DeadlineMark: View {
    let hard: Bool
    var body: some View {
        if hard { Dot(MiraTheme.accent) }
        else { Ring(MiraTheme.sub, lineWidth: 1.2, dash: [1.5, 1.5], size: MiraTheme.Metrics.dot) }
    }
}
