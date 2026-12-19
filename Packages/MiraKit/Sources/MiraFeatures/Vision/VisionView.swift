import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Vision: Projects, Habits and Anytime. Detail pages open from the lists, and the parent
/// tab stays lit.
public struct VisionView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var section: Section = .projects
    @State private var project: Project?
    @State private var habit: Habit?
    @State private var query = ""
    @State private var adding = false

    enum Section: Hashable { case projects, habits, anytime }

    public init() {
        // Debug launch flag, for screenshots: -MiraVisionTab habits
        switch UserDefaults.standard.string(forKey: "MiraVisionTab") {
        case "habits": _section = State(initialValue: .habits)
        case "anytime": _section = State(initialValue: .anytime)
        default: break
        }
    }

    public var body: some View {
        content.onChange(of: session.opening, initial: true) { _, o in
            switch o {
            case .project(let id)?:
                session.opening = nil
                if let p = session.queries.projects().first(where: { $0.id == id }) { section = .projects; habit = nil; project = p }
            case .habit(let id)?:
                session.opening = nil
                section = .habits; project = nil
                habit = session.queries.habits().first { $0.id == id }
            case .habits?: session.opening = nil; project = nil; habit = nil; section = .habits
            case .anytime?: session.opening = nil; project = nil; habit = nil; section = .anytime
            default: break
            }
        }
    }

    @ViewBuilder private var content: some View {
        let _ = session.revision
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let project, project.deletedAt == nil {
                    PageHeader("Vision", sections: [(Section.projects, "Projects"), (.habits, "Habits"), (.anytime, "Anytime")],
                               selection: Binding<Section>(get: { .projects }, set: { s in self.project = nil; section = s }))
                    backLink("Projects") { self.project = nil }
                    ProjectPage(project: project)
                } else if let habit, habit.deletedAt == nil, habit.archivedAt == nil {
                    PageHeader("Vision", sections: [(Section.projects, "Projects"), (.habits, "Habits"), (.anytime, "Anytime")],
                               selection: Binding<Section>(get: { .habits }, set: { s in self.habit = nil; section = s }))
                    backLink("Habits") { self.habit = nil }
                    HabitPage(habit: habit)
                } else {
                    PageHeader("Vision", sections: [(.projects, "Projects"), (.habits, "Habits"), (.anytime, "Anytime")],
                               selection: $section) {
                        if section == .projects {
                            HStack(spacing: 10) {
                                HStack(spacing: 8) {
                                    LineIcon(.search, size: 13).foregroundStyle(MiraTheme.faint)
                                    TextField("Find a project", text: $query)
                                        .font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink)
                                }
                                .padding(.horizontal, 14).frame(width: sizeClass == .compact ? 150 : 220, height: 40)
                                .background(MiraTheme.card, in: Capsule())
                                .overlay(Capsule().strokeBorder(MiraTheme.line))
                                Button { adding = true } label: {
                                    LineIcon(.plus, size: 16).foregroundStyle(MiraTheme.onDark)
                                        .frame(width: 40, height: 40).background(MiraTheme.dark, in: Circle())
                                }
                                .buttonStyle(PressScale())
                                .accessibilityLabel("New project")
                            }
                        }
                    }
                    switch section {
                    case .projects: ProjectsList(open: { project = $0 }, query: query)
                    case .habits: HabitsList(open: { habit = $0 })
                    case .anytime: AnytimeList()
                    }
                }
            }
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, sizeClass == .compact ? 16 : 28)
            .padding(.vertical, 20)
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

/// Projects (prototype `vision.css` .pj-*): a Focus | Areas switch and a status filter with counts;
/// "In focus" cards with a % ring, the area in small caps, the deadline's pace, the why, and the
/// next step to tick; then "Everything else" grouped by area with bars, chips and next steps.
struct ProjectsList: View {
    let open: (Project) -> Void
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
                VStack(alignment: .leading, spacing: 10) { modeSwitch; ScrollView(.horizontal, showsIndicators: false) { statusSwitch(all) } }
            } else {
                HStack(spacing: 12) { Spacer(minLength: 0); modeSwitch; statusSwitch(all) }
            }
            if shown.isEmpty {
                // A status picked with none in it says so, not "No projects yet." (QA, Dec 19).
                Text(!q.isEmpty ? "Nothing matches “\(query)”." : filter.map { "No \($0.rawValue) projects." } ?? "No projects yet.")
                    .font(MiraTheme.Fonts.hand(20)).foregroundStyle(MiraTheme.pencil)
            }
            switch mode {
            case .focus:
                let focus = shown.filter { $0.isFocus && $0.status == .active }
                let rest = shown.filter { !($0.isFocus && $0.status == .active) }
                if !focus.isEmpty {
                    sectionTitle("In focus", count: focus.count)
                    if compact || width >= 1000 {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: compact ? 1 : min(3, max(2, focus.count))), spacing: 18) {
                            ForEach(focus) { p in FocusProjectCard(project: p, open: { open(p) }) }
                        }
                    } else {
                        // Portrait: the first card full width, then two by two.
                        FocusProjectCard(project: focus[0], open: { open(focus[0]) })
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: 2), spacing: 18) {
                            ForEach(focus.dropFirst()) { p in FocusProjectCard(project: p, open: { open(p) }) }
                        }
                    }
                }
                if !rest.isEmpty {
                    sectionTitle(focus.isEmpty ? "Projects" : "Everything else", count: nil)
                    EverythingElse(projects: rest, columns: compact || width < 1000 ? 1 : 2, open: open)
                }
            case .areas:
                let areas = session.queries.areas()
                let groups = areas.map { a in (a.name, shown.filter { $0.area?.id == a.id }) } + [("No area", shown.filter { $0.area == nil })]
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 18, alignment: .top), count: compact ? 1 : 2), spacing: 18) {
                    ForEach(groups.filter { !$0.1.isEmpty }, id: \.0) { name, ps in
                        Card {
                            CalCardHead(name, meta: "\(ps.count) project\(ps.count == 1 ? "" : "s")")
                            ForEach(ps) { p in ProjectLine(project: p, open: { open(p) }) }
                        }
                    }
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var modeSwitch: some View {
        MiraSegment([.init(Mode.focus, "Focus"), .init(Mode.areas, "Areas")], selection: $mode).fixedSize()
    }

    private func statusSwitch(_ all: [Project]) -> some View {
        let opts: [ProjectStatus?] = [nil] + ProjectStatus.allCases.map { Optional($0) }
        return HStack(spacing: 2) {
            ForEach(opts, id: \.self) { s in
                let n = all.filter { s == nil || $0.status == s }.count
                Button {
                    withAnimation(MiraTheme.Motion.spring) { filter = s }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(s?.label ?? "All").font(MiraTheme.Fonts.inter(14).weight(filter == s ? .semibold : .medium))
                        Text("\(n)").font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint)
                    }
                    .foregroundStyle(filter == s ? MiraTheme.ink : MiraTheme.sub)
                    .padding(.horizontal, 16).frame(height: 34)
                    .background {
                        if filter == s { Capsule().fill(MiraTheme.card).shadow(color: .black.opacity(0.08), radius: 4, y: 2) }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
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

/// A % ring with the number inside, as on the In focus cards.
struct PercentRing: View {
    let fraction: Double
    var size: CGFloat = 64
    var body: some View {
        ZStack {
            Circle().stroke(Color(miraHex: "#ECE5DA"), lineWidth: 3)
            Circle().trim(from: 0, to: min(1, fraction))
                .stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.9), value: fraction)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(Int((fraction * 100).rounded()))").font(MiraTheme.Fonts.serif(size * 0.32))
                Text("%").font(MiraTheme.Fonts.inter(size * 0.15)).foregroundStyle(MiraTheme.faint)
            }
            .foregroundStyle(MiraTheme.ink)
        }
        .frame(width: size, height: size)
    }
}

/// The deadline's pace: "● Mar 31 · hard · 104 days" or "◌ by June 30 · soft".
struct DeadlinePaceLine: View {
    let due: LocalDay
    let kind: DeadlineKind
    let today: LocalDay
    var body: some View {
        let n = today.days(until: due)
        HStack(spacing: 6) {
            if kind == .hard { Circle().fill(MiraTheme.accent).frame(width: 7, height: 7) }
            else { Circle().strokeBorder(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.2, dash: [1.5, 1.5])).frame(width: 7, height: 7) }
            Text(kind == .hard
                 ? "\(Labels.shortMonthName(due.month)) \(due.day) · hard · \(n < 0 ? "\(-n) \(n == -1 ? "day" : "days") over" : "\(n) \(n == 1 ? "day" : "days")")"
                 : "by \(Labels.monthName(due.month)) \(due.day) · soft")
                .font(MiraTheme.Fonts.inter(12).weight(.medium)).foregroundStyle(kind == .hard ? MiraTheme.ink : MiraTheme.sub)
        }
    }
}

struct FocusProjectCard: View {
    let project: Project
    let open: () -> Void
    @Environment(MiraSession.self) private var session
    var body: some View {
        let prog = session.queries.progress(of: project)
        let next = session.queries.nextTask(of: project)
        VStack(alignment: .leading, spacing: 12) {
            Button(action: open) {
              VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 16) {
                    PercentRing(fraction: prog.fraction)
                    VStack(alignment: .leading, spacing: 3) {
                        if let a = project.area?.name {
                            Text(a.uppercased()).font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
                        }
                        Text(project.title).font(MiraTheme.Fonts.serifItalic(26)).foregroundStyle(MiraTheme.ink).lineLimit(1).minimumScaleFactor(0.8)
                        if let due = project.deadline {
                            DeadlinePaceLine(due: due, kind: project.deadlineKind ?? .soft, today: session.today)
                        }
                    }
                }
                if !project.why.isEmpty {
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
                Rectangle().fill(MiraTheme.line).frame(height: 1)
                    .overlay(DashedRule().stroke(MiraTheme.accent2.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                HStack(spacing: 14) {
                    Text("NEXT").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
                    if let next {
                        Button {
                            session.tick(next, on: next.day ?? session.today, leaves: true)
                        } label: {
                            HStack(spacing: 10) {
                                Circle().strokeBorder(MiraTheme.faint, lineWidth: 1.4).frame(width: 18, height: 18)
                                Text(next.title).font(MiraTheme.Fonts.serif(16.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            }
                        }
                        .buttonStyle(PressScale())
                        .accessibilityLabel("Mark \(next.title) done")
                        .sensoryFeedback(.success, trigger: next.id)
                    } else {
                        Text(prog.total == 0 ? "add a first step" : "all done").font(MiraTheme.Fonts.hand(18)).foregroundStyle(MiraTheme.pencil)
                    }
                    Spacer(minLength: 0)
                }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.10), radius: 16, y: 10)
    }
}

/// "Everything else", grouped by area on ruled paper, with Done at the end.
struct EverythingElse: View {
    let projects: [Project]
    let columns: Int
    let open: (Project) -> Void
    @Environment(MiraSession.self) private var session
    var body: some View {
        let areas = session.queries.areas()
        let live = projects.filter { $0.status != .done }
        var groups: [(String, [Project])] = areas.map { a in (a.name, live.filter { $0.area?.id == a.id }) }.filter { !$0.1.isEmpty }
        let loose = live.filter { $0.area == nil }
        if !loose.isEmpty { groups.append(("Other", loose)) }
        let done = projects.filter { $0.status == .done }
        if !done.isEmpty { groups.append(("Done", done)) }
        let cols: [[(String, [Project])]] = {
            guard columns > 1 else { return [groups] }
            var c: [[(String, [Project])]] = [[], []]
            var weight = [0, 0]
            for g in groups { let i = weight[0] <= weight[1] ? 0 : 1; c[i].append(g); weight[i] += g.1.count + 1 }
            return c
        }()
        return HStack(alignment: .top, spacing: 40) {
            ForEach(Array(cols.enumerated()), id: \.offset) { _, col in
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(col, id: \.0) { name, ps in
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(name).font(MiraTheme.Fonts.serifItalic(19)).foregroundStyle(MiraTheme.ink)
                                Text("\(ps.count)").font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.sub)
                            }
                            .padding(.bottom, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.ink).frame(height: 1) }
                            ForEach(ps) { p in ProjectLine(project: p, open: { open(p) }) }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 26)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.10), radius: 16, y: 10)
    }
}

/// One project in a list: title, a status chip, "→ next step", "x of y", and a thin bar; a done
/// project is struck through with when it finished.
struct ProjectLine: View {
    let project: Project
    let open: () -> Void
    @Environment(MiraSession.self) private var session
    var body: some View {
        let prog = session.queries.progress(of: project)
        Button(action: open) {
            VStack(alignment: .leading, spacing: 6) {
                if project.status == .done {
                    HStack(spacing: 8) {
                        Text(project.title).font(MiraTheme.Fonts.serif(17)).foregroundStyle(MiraTheme.pencil).strikethrough(color: MiraTheme.sub).lineLimit(1)
                        DashedRule().stroke(MiraTheme.line, style: StrokeStyle(lineWidth: 1, dash: [1, 2])).frame(height: 1)
                        if let f = project.finishedAt {
                            Text("finished \(f.formatted(.dateTime.month(.abbreviated).day()))")
                                .font(MiraTheme.Fonts.inter(11.5).weight(.medium)).foregroundStyle(MiraTheme.faint).fixedSize()
                        }
                    }
                } else {
                    Text(project.title).font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink).lineLimit(1)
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
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(MiraTheme.line)
                                Capsule().fill(MiraTheme.ink.opacity(0.8)).frame(width: g.size.width * prog.fraction)
                            }
                        }
                        .frame(height: 3)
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

/// New project: a title, why, an optional deadline (soft or hard), and first steps.
struct NewProjectSheet: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var why = ""
    @State private var deadline: LocalDay?
    @State private var hard = false
    @State private var steps = ""
    @State private var failed = false
    @State private var areaID: String?
    @State private var doneMeans = ""
    @State private var links: [String] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("New project").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                FieldLabel("Title")
                PlainField(placeholder: "What is it?", text: $title, failed: failed, submit: create)
                if failed { Text("Give it a name.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
                FieldLabel("Why")
                PlainField(placeholder: "Why it matters", text: $why)
                ProjectMoreFields(areaID: $areaID, doneMeans: $doneMeans, links: $links)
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
    }

    private func create() {
        do {
            try session.perform { c in
                let area = session.queries.areas().first { $0.id.uuidString == areaID }
                let (p, made) = try c.addProject(title: title, why: why, deadline: deadline, deadlineKind: hard ? .hard : .soft, area: area)
                p.doneMeans = doneMeans.trimmingCharacters(in: .whitespacesAndNewlines)
                p.links = links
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

// MARK: - Project page

/// One project (prototype `.pp-*`): area kicker, big italic title, status / deadline / In focus /
/// Edit pills and a big % ring; Why and Done means; milestones on a timeline with their tasks and
/// subtasks; beside them the next step, notes filed to the project, and what's linked.
struct ProjectPage: View {
    let project: Project
    @Environment(MiraSession.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var editing: EditorTarget?
    @State private var confirmDelete = false
    @State private var editingProject = false
    @State private var width: CGFloat = 1100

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
        .sheet(isPresented: $confirmDelete) {
            ConfirmSheet(title: "Delete \(project.title)?", message: "Its steps stay in Trash until you empty it.",
                         confirmLabel: "Delete") {
                session.perform { $0.delete(project) }
            }
        }
    }

    // MARK: Head

    private var head: some View {
        let prog = session.queries.progress(of: project)
        return HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                if let a = project.area?.name {
                    Text(a.uppercased()).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).tracking(1.6).foregroundStyle(MiraTheme.faint)
                }
                Text(project.title).font(MiraTheme.Fonts.serifItalic(44)).foregroundStyle(MiraTheme.ink).lineLimit(2).minimumScaleFactor(0.7)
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
                    Button {
                        session.perform { $0.update(project) { $0.isFocus.toggle() } }
                    } label: {
                        HStack(spacing: 6) {
                            Circle().fill(project.isFocus ? MiraTheme.accent : MiraTheme.faint).frame(width: 7, height: 7)
                            Text(project.isFocus ? "In focus" : "Focus")
                        }
                        .font(MiraTheme.Fonts.inter(13).weight(.semibold))
                        .foregroundStyle(project.isFocus ? MiraTheme.accentInk : MiraTheme.sub)
                        .padding(.horizontal, 14).frame(height: 34)
                        .background(project.isFocus ? MiraTheme.accentSoft : MiraTheme.card, in: Capsule())
                        .overlay(Capsule().strokeBorder(project.isFocus ? MiraTheme.accent.opacity(0.3) : MiraTheme.line))
                        .shadow(color: project.isFocus ? MiraTheme.accent.opacity(0.3) : .clear, radius: 8)
                    }
                    .buttonStyle(PressScale())
                    .sensoryFeedback(.selection, trigger: project.isFocus)
                    Button { editingProject = true } label: {
                        pill { HStack(spacing: 5) { LineIcon(.pencil, size: 12); Text("Edit") } }
                    }
                    .buttonStyle(PressScale())
                }
                .padding(.top, 4)
            }
            Spacer(minLength: 12)
            ZStack {
                Circle().fill(RadialGradient(colors: [MiraTheme.accent2.opacity(0.14), .clear], center: .center, startRadius: 0, endRadius: 70))
                Circle().stroke(Color(miraHex: "#ECE5DA"), lineWidth: 4).padding(10)
                Circle().trim(from: 0, to: prog.fraction).stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90)).padding(10)
                    .animation(.easeOut(duration: 1), value: prog.fraction)
                VStack(spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text("\(prog.percent)").font(MiraTheme.Fonts.serif(34))
                        Text("%").font(MiraTheme.Fonts.inter(15)).foregroundStyle(MiraTheme.accent)
                    }
                    Text("\(prog.done) of \(prog.total) \(prog.total == 1 ? "task" : "tasks")").font(MiraTheme.Fonts.inter(10.5)).foregroundStyle(MiraTheme.sub)
                }
                .foregroundStyle(MiraTheme.ink)
            }
            .frame(width: 120, height: 120)
        }
    }

    private func pill<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        c().font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.ink)
            .padding(.horizontal, 14).frame(height: 34)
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
        let tasks = session.queries.tasks(of: project).filter { $0.status != .letGo }
            .sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
        let ms = project.orderedMilestones
        let reachedFlags = ms.map { m in
            let mt = tasks.filter { $0.milestone?.id == m.id }
            return m.isDone || (!mt.isEmpty && mt.allSatisfy(\.isDone))
        }
        let current = reachedFlags.firstIndex(of: false)
        let loose = tasks.filter { $0.milestone == nil }
        return Card {
            CalCardHead(ms.isEmpty ? "Steps" : "Milestones",
                        meta: ms.isEmpty ? "" : "\(reachedFlags.filter { $0 }.count) of \(ms.count) reached")
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(ms.enumerated()), id: \.element.id) { i, m in
                    milestone(m, tasks: tasks.filter { $0.milestone?.id == m.id }, reached: reachedFlags[i], isCurrent: i == current, last: i == ms.count - 1 && loose.isEmpty)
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
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                Button { session.performQuietly { $0.toggleDone(m) } } label: {
                    ZStack {
                        Circle().fill(MiraTheme.card)
                        Circle().strokeBorder(reached ? MiraTheme.sub : isCurrent ? MiraTheme.accent : MiraTheme.faint, lineWidth: 1.5)
                        if reached { TickShape().stroke(MiraTheme.sub, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)).padding(5) }
                    }
                    .frame(width: 20, height: 20)
                    .shadow(color: isCurrent ? MiraTheme.accent.opacity(0.55) : .clear, radius: 7)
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
                    Spacer()
                    if !tasks.isEmpty {
                        Text("\(tasks.filter(\.isDone).count) of \(tasks.count)").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                    }
                }
                .padding(.vertical, 4)
                .contextMenu {
                    if !(reached && !m.isDone) {
                        Button(m.isDone ? "Not reached" : "Mark reached") { session.performQuietly { $0.toggleDone(m) } }
                    }
                    Button("Delete milestone", role: .destructive) { session.perform { $0.delete(m) } }
                }
                if !reached {
                    ForEach(tasks) { taskRow($0) }
                    addTask(m)
                }
            }
            .padding(.bottom, 14)
        }
    }

    private func taskRow(_ e: Entry) -> some View {
        let onToday = e.day == session.today && !e.isDone
        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 10) {
                Button { session.tick(e) } label: {
                    ZStack {
                        Circle().strokeBorder(e.isDone ? MiraTheme.ink : MiraTheme.faint, lineWidth: 1.4)
                        if e.isDone { Circle().fill(MiraTheme.ink); TickShape().stroke(.white, lineWidth: 1.8).padding(5) }
                    }
                    .frame(width: 18, height: 18)
                }
                .buttonStyle(PressScale())
                .sensoryFeedback(.success, trigger: e.isDone) { !$0 && $1 }
                Button { editing = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.title).font(MiraTheme.Fonts.serif(16.5))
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
                Button { session.tick(next, leaves: true) } label: {
                    HStack(spacing: 12) {
                        Circle().strokeBorder(MiraTheme.faint, lineWidth: 1.5).frame(width: 22, height: 22)
                        Text(next.title).font(MiraTheme.Fonts.serif(21)).foregroundStyle(MiraTheme.ink).multilineTextAlignment(.leading)
                    }
                }
                .buttonStyle(PressScale())
                if let m = next.milestone {
                    Text("· \(m.title)").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [Color(miraHex: "#FFF8EC"), MiraTheme.card], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
            .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius).strokeBorder(MiraTheme.accent.opacity(0.3)))
            .shadow(color: MiraTheme.accent.opacity(0.15), radius: 14, y: 8)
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

    @ViewBuilder
    private var linkedCard: some View {
        let linked = (project.entries ?? []).filter { $0.deletedAt == nil && ($0.kind == .event || $0.isRepeating) }
            .sorted { ($0.day ?? .init(year: 9999, month: 1, day: 1)!) < ($1.day ?? .init(year: 9999, month: 1, day: 1)!) }
        if !linked.isEmpty || !project.links.isEmpty {
            Card {
                CalCardHead("Linked")
                ForEach(linked) { e in
                    Button { editing = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                        HStack(spacing: 12) {
                            if e.isRepeating { LineIcon(.loop, size: 13) } else { Circle().fill(MiraTheme.ink).frame(width: 6, height: 6).frame(width: 13) }
                            Text(e.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink).lineLimit(1)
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
                        HStack(spacing: 10) {
                            LineIcon(.book, size: 13).foregroundStyle(MiraTheme.sub)
                            Text(l).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 10))
                        .contentShape(Rectangle())
                        // A web link opens; plain words stay words (QA, Dec 19).
                        .onTapGesture { if let u = URL(string: l), u.scheme?.hasPrefix("http") == true { openURL(u) } }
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
            .foregroundStyle(MiraTheme.ink)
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
    @State private var doneMeans = ""
    @State private var links: [String] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Edit project").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                FieldLabel("Title")
                PlainField(placeholder: "Title", text: $title, failed: failed, submit: save)
                FieldLabel("Why")
                PlainField(placeholder: "Why it matters", text: $why)
                ProjectMoreFields(areaID: $areaID, doneMeans: $doneMeans, links: $links)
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
        guard !title.trimmingCharacters(in: .whitespaces).isEmpty else { failed = true; return }
        session.perform { c in
            c.update(project) { p in
                p.title = title
                p.why = why
                p.deadline = deadline
                p.deadlineKind = deadline == nil ? nil : (hard ? .hard : .soft)
                // An archived area isn't offered, but a project already in one keeps it.
                p.area = session.queries.areas().first { $0.id.uuidString == areaID }
                    ?? (project.area?.id.uuidString == areaID ? project.area : nil)
                p.doneMeans = doneMeans.trimmingCharacters(in: .whitespacesAndNewlines)
                p.links = links
            }
        }
        dismiss()
    }
}

/// Area, "done means" and links, the same on the new and edit sheets (call-out 39, Dec 19).
/// Areas are a dropdown: she can have any number of them.
struct ProjectMoreFields: View {
    @Binding var areaID: String?
    @Binding var doneMeans: String
    @Binding var links: [String]
    @Environment(MiraSession.self) private var session
    @State private var newLink = ""
    @State private var badLink = false

    var body: some View {
        let _ = session.revision
        FieldLabel("Done means")
        PlainField(placeholder: "What finished looks like", text: $doneMeans)
        FieldLabel("Area")
        MiraDropdown("Pick an area", options: session.queries.areas().map { .init(id: $0.id.uuidString, label: $0.name) },
                     selection: $areaID, noneLabel: "No area", newLabel: "New area…") { name in
            var made: Area?
            session.perform { c in
                guard let (a, undo) = c.addArea(name) else { return Undo("") {} }
                made = a
                return undo
            }
            return made?.id.uuidString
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
