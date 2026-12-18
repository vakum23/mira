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

    enum Section: Hashable { case projects, habits, anytime }

    public init() {}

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
                               selection: $section)
                    switch section {
                    case .projects: ProjectsList(open: { project = $0 })
                    case .habits: HabitsList(open: { habit = $0 })
                    case .anytime: AnytimeList()
                    }
                }
            }
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, sizeClass == .compact ? 16 : 28)
            .padding(.vertical, 20)
        }
        .background(MiraTheme.paper)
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

struct ProjectsList: View {
    let open: (Project) -> Void
    @Environment(MiraSession.self) private var session
    @State private var filter: ProjectStatus = .active
    @State private var adding = false

    var body: some View {
        let projects = session.queries.projects(status: filter)
        let today = session.today
        HStack(spacing: 6) {
            ForEach(ProjectStatus.allCases, id: \.self) { s in
                ChipButton(s.label, isOn: filter == s) { filter = s }
            }
            Spacer()
            Button("New project") { adding = true }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        if projects.isEmpty {
            Text(filter == .active ? "No projects yet." : "None \(filter.label.lowercased()).")
                .font(MiraTheme.Fonts.hand).foregroundStyle(MiraTheme.pencil)
        }
        ForEach(projects) { p in
            let progress = session.queries.progress(of: p)
            Button { open(p) } label: {
                Card(warm: p.isFocus) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(p.title).font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                        if p.isFocus { Chip("Focus", kind: .on) }
                        Spacer()
                        if let due = p.deadline {
                            Chip(DeadlinePace.label(due: due, today: today), kind: p.deadlineKind == .hard ? .due : .neutral)
                        }
                    }
                    if progress.total > 0 {
                        ProgressBar(fraction: progress.fraction)
                        Text("\(progress.done) of \(progress.total) done")
                            .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                    }
                    if let next = progress.nextStep {
                        Text("Next: \(next)").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                    }
                }
            }
            .buttonStyle(PressScale())
        }
        .sheet(isPresented: $adding) { NewProjectSheet() }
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
