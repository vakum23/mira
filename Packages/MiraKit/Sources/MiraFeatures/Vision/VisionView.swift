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
        let _ = session.revision
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let project, project.deletedAt == nil {
                    backLink("Projects") { self.project = nil }
                    ProjectPage(project: project)
                } else if let habit, habit.deletedAt == nil {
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
    }

    private func backLink(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold))
                Text(label).font(MiraTheme.Fonts.callout)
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
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { Spacer(minLength: 0); modeSwitch; statusSwitch(all) }
                VStack(alignment: .leading, spacing: 10) { modeSwitch; ScrollView(.horizontal, showsIndicators: false) { statusSwitch(all) } }
            }
            if shown.isEmpty {
                Text(q.isEmpty ? "No projects yet." : "Nothing matches “\(query)”.")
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
                 ? "\(Labels.shortMonthName(due.month)) \(due.day) · hard · \(n < 0 ? "\(-n) days over" : "\(n) days")"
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
                Rectangle().fill(MiraTheme.line).frame(height: 1)
                    .overlay(DashedRule().stroke(MiraTheme.accent2.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                HStack(spacing: 14) {
                    Text("NEXT").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
                    if let next {
                        Button {
                            session.perform { $0.toggleDone(next, on: next.day ?? session.today) }
                        } label: {
                            HStack(spacing: 10) {
                                Circle().strokeBorder(MiraTheme.faint, lineWidth: 1.4).frame(width: 18, height: 18)
                                Text(next.title).font(MiraTheme.Fonts.serif(16.5)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                            }
                        }
                        .buttonStyle(PressScale())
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
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScale())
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
                        Text("finished \(project.updatedAt.formatted(.dateTime.month(.abbreviated).day()))")
                            .font(MiraTheme.Fonts.inter(11.5).weight(.medium)).foregroundStyle(MiraTheme.faint).fixedSize()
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

/// A thin progress bar in the accent colour.
struct ProgressBar: View {
    let fraction: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(MiraTheme.chip)
                Capsule().fill(MiraTheme.accent).frame(width: g.size.width * min(1, max(0, fraction)))
            }
        }
        .frame(height: 5)
        .animation(MiraTheme.Motion.ease, value: fraction)
        .accessibilityValue("\(Int((fraction * 100).rounded())) percent")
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("New project").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                FieldLabel("Title")
                PlainField(placeholder: "What is it?", text: $title, failed: failed, submit: create)
                if failed { Text("Give it a name.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
                FieldLabel("Why")
                PlainField(placeholder: "Why it matters", text: $why)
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
                let (p, made) = try c.addProject(title: title, why: why, deadline: deadline, deadlineKind: hard ? .hard : .soft)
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

struct ProjectPage: View {
    let project: Project
    @Environment(MiraSession.self) private var session
    @State private var editing: EditorTarget?
    @State private var newTask = ""
    @State private var newMilestone = ""
    @State private var confirmDelete = false
    @State private var editingProject = false

    var body: some View {
        let progress = session.queries.progress(of: project)
        let tasks = session.queries.tasks(of: project).filter { $0.status != .letGo }
            .sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
        let milestones = project.orderedMilestones
        let today = session.today

        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(project.title).font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
                Spacer()
                Menu {
                    Button("Edit") { editingProject = true }
                    Button(project.isFocus ? "Take out of focus" : "Focus") {
                        session.perform { $0.update(project) { $0.isFocus.toggle() } }
                    }
                    Picker("Status", selection: Binding(get: { project.status }, set: { s in
                        session.perform { $0.update(project) { $0.status = s } }
                    })) {
                        ForEach(ProjectStatus.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    Button("Delete", role: .destructive) { confirmDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 20))
                        .foregroundStyle(MiraTheme.sub)
                }
                .accessibilityLabel("Project actions")
            }
            if !project.why.isEmpty {
                Text(project.why).font(MiraTheme.Fonts.section).foregroundStyle(MiraTheme.accentInk)
            }
            HStack(spacing: 6) {
                Chip(project.status.label)
                if project.isFocus { Chip("Focus", kind: .on) }
                if let due = project.deadline {
                    Chip("Due \(DeadlinePace.label(due: due, today: today))", kind: project.deadlineKind == .hard ? .due : .neutral)
                }
            }
        }
        .miraEntrance()

        Card(warm: true) {
            CardHeader("Progress", detail: progress.total == 0 ? nil : "\(progress.percent)%")
            ProgressBar(fraction: progress.fraction)
            if let next = progress.nextStep {
                Text("Next: \(next)").font(MiraTheme.Fonts.bodyStrong).foregroundStyle(MiraTheme.ink)
            }
        }

        ForEach(milestones) { m in
            let mTasks = tasks.filter { $0.milestone?.id == m.id }
            let reached = m.isDone || (!mTasks.isEmpty && mTasks.allSatisfy(\.isDone))
            Card {
                HStack(spacing: 10) {
                    Check(isDone: reached, size: 20, label: m.title) { session.perform { $0.toggleDone(m) } }
                    Text(m.title).font(MiraTheme.Fonts.bodyStrong).foregroundStyle(MiraTheme.ink)
                    Spacer()
                    if let d = m.day { Text(today.days(until: d) > 14 ? Labels.monthDay(d) : Labels.day(d, today: today)).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub) }
                }
                .contextMenu {
                    Button("Delete milestone", role: .destructive) { session.perform { $0.delete(m) } }
                }
                ForEach(mTasks) { taskRow($0) }
                AddLine(placeholder: "Add a step") { text in
                    try session.perform { try $0.addTask(text, to: project, milestone: m) }
                }
            }
        }

        let loose = tasks.filter { $0.milestone == nil }
        Card {
            CardHeader(milestones.isEmpty ? "Steps" : "Other steps")
            ForEach(loose) { taskRow($0) }
            AddLine(placeholder: "Add a step") { text in
                try session.perform { try $0.addTask(text, to: project) }
            }
        }

        Card {
            CardHeader("Milestones")
            AddLine(placeholder: milestones.isEmpty ? "Add the first milestone" : "Add a milestone") { text in
                try session.perform { try $0.addMilestone(text, to: project).1 }
            }
        }
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(isPresented: $editingProject) { ProjectEditSheet(project: project) }
        .sheet(isPresented: $confirmDelete) {
            ConfirmSheet(title: "Delete \(project.title)?", message: "Its steps stay in Trash until you empty it.",
                         confirmLabel: "Delete") {
                session.perform { $0.delete(project) }
            }
        }
    }

    private func taskRow(_ e: Entry) -> some View {
        HStack(spacing: 10) {
            Check(isDone: e.isDone, size: 20, label: e.title) { session.perform { $0.toggleDone(e) } }
            Button { editing = EditorTarget(mode: .edit(e, day: e.day)) } label: {
                HStack {
                    Text(e.title)
                        .font(MiraTheme.Fonts.body)
                        .foregroundStyle(e.isDone ? MiraTheme.sub : MiraTheme.ink)
                        .strikethrough(e.isDone, color: MiraTheme.sub)
                    Spacer()
                    if let d = e.day {
                        Text(Labels.day(d, today: session.today)).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(minHeight: 32)
    }
}

/// A field that adds a line on Return, and flags an empty one.
struct AddLine: View {
    let placeholder: String
    let add: (String) throws -> Void
    @State private var text = ""
    @State private var failed = false

    var body: some View {
        PlainField(placeholder: placeholder, text: $text, failed: failed) {
            do {
                try add(text)
                text = ""
                failed = false
            } catch {
                failed = true
            }
        }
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Edit project").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                FieldLabel("Title")
                PlainField(placeholder: "Title", text: $title, failed: failed, submit: save)
                FieldLabel("Why")
                PlainField(placeholder: "Why it matters", text: $why)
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
            }
        }
        dismiss()
    }
}
