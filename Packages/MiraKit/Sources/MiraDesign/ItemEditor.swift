import SwiftUI
import MiraCore
import MiraModel
import MiraDomain

/// The one item editor. Every task, event and note opens here, from wherever it appears.
///
/// It edits an `EntryDraft` and saves through the domain commands, so Undo works the same
/// everywhere. A repeating item asks "this day only" or "every time" before saving.
public struct ItemEditor: View {
    public enum Mode {
        /// A new item. `draft` carries where it was added from: adding on a Day page files it to that day.
        case new(EntryDraft)
        /// An existing item, opened on `day` (the occurrence's day for repeating items).
        case edit(Entry, day: LocalDay?)
    }

    let mode: Mode
    let projects: [Project]
    let areas: [Area]
    let people: [Person]
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var draft: EntryDraft
    @State private var titleFlagged = false
    @State private var askScope = false
    @State private var confirmDelete = false
    @State private var newSubtask = ""
    /// Edit offers what Add does (call-out 28): a habit or a project is made on Save.
    @State private var becomes: Becomes?
    enum Becomes { case habit, project }
    @FocusState private var titleFocused: Bool
    /// A field low in the form (steps, notes) has the keyboard: the button bar steps aside, as it
    /// rode up on the keyboard over the Notes being typed (QA N2).
    @FocusState private var lowField: Int?
    /// The title as typed, read on save (a keystroke redraws only the title field).
    @State private var live: LiveText
    /// "New project…" and "New person…" (build 13, 3.17): named here, made on Save.
    @State private var newProject: String?
    @State private var newPeople: [String] = []
    static let newID = "new:"

    public init(_ mode: Mode, projects: [Project] = [], areas: [Area] = [], people: [Person] = []) {
        self.mode = mode
        self.projects = projects
        self.areas = areas
        self.people = people
        switch mode {
        case .new(let d):
            _draft = State(initialValue: d)
            _live = State(initialValue: LiveText(d.title))
        case .edit(let e, let day):
            var d = EntryDraft(e)
            // Show the occurrence as it is on this day.
            if let day, e.isRepeating, let occ = e.occurrence(on: day) {
                d.title = occ.titleOverride ?? d.title
                d.startMinute = occ.startMinuteOverride ?? d.startMinute
                d.durationMinutes = occ.durationOverride ?? d.durationMinutes
                d.day = occ.movedToDay ?? day
            } else if let day, e.isRepeating {
                d.day = day
            }
            _draft = State(initialValue: d)
            _live = State(initialValue: LiveText(d.title))
        }
    }

    private var isNew: Bool { if case .new = mode { return true } else { return false } }
    private var entry: Entry? { if case .edit(let e, _) = mode { return e } else { return nil } }
    private var openedDay: LocalDay? { if case .edit(_, let d) = mode { return d } else { return nil } }
    private var today: LocalDay { session.today }
    /// She set the day herself in the form, so the words don't move it.
    private var dayPicked: Bool {
        guard case .new(let start) = mode else { return false }
        return start.day != draft.day || start.isAnytime != draft.isAnytime
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                titleField
                kindRow
                if let becomes {
                    Text(becomes == .habit ? "Save makes this a habit you keep every day. You can change how often in Vision."
                                           : "Save makes this a project, with its notes as the why.")
                        .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                } else {
                    if draft.kind == .note {
                        // A note's words come first, right under its title; the menus after
                        // (build 14 review: they sat under Project, Area and People).
                        notesSection
                        linksSection
                    } else {
                        whenSection
                        linksSection
                        if draft.kind == .task { subtasksSection }
                        notesSection
                    }
                }
            }
            .padding(24)
            .formControls()
        }
        // Add and Cancel stay above the keyboard while the title is typed, so Return or Save
        // never needs a scroll. While steps or notes are typed the bar steps aside, so it never
        // covers the lines being written (QA N2); it is back as soon as the keyboard goes.
        // On a Mac the bar sits below the form, where a click reaches it (5.82).
        .formButtonBar {
            if lowField == nil {
                buttons
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(MiraTheme.paper)
                    .overlay(alignment: .top) { Divider().overlay(MiraTheme.line) }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(MiraTheme.paper)
        .onAppear { if isNew { titleFocused = true } }
        // The shared confirm sheet, not the system dialog (build 13, 3.16).
        .sheet(isPresented: $askScope) {
            ConfirmSheet(title: "Change “\(entry?.title ?? draft.title)”?",
                         message: openedDay.map { "It repeats. Change \(Labels.dayInSentence($0, today: session.today)) only, or every time?" },
                         confirmLabel: "This day only", danger: false,
                         secondaryLabel: "Every time", secondary: { commit(.everyTime) }) {
                commit(.thisDayOnly)
            }
        }
        .sheet(isPresented: $confirmDelete) {
            if let entry, entry.isRepeating, let day = openedDay {
                // A repeating item: only this day by default; the whole series is a separate, explicit choice.
                ConfirmSheet(title: "Delete “\(draft.title)” \(day == today ? "today" : "on " + Labels.dayInSentence(day, today: today))?",
                             message: "Only this day. The rest of the series stays.",
                             confirmLabel: "Delete this day",
                             secondaryLabel: "Delete the whole series",
                             secondary: { session.perform { $0.delete(entry) }; dismiss() }) {
                    session.perform { $0.deleteOccurrence(entry, on: day) }
                    dismiss()
                }
            } else {
                ConfirmSheet(title: "Delete “\(draft.title)”?", message: "\(DeleteWords.goesToTrash) \(DeleteWords.restoreFrom)",
                             confirmLabel: "Delete") {
                    if let entry { session.perform { $0.delete(entry) } }
                    dismiss()
                }
            }
        }
    }

    // MARK: Sections

    private var titleField: some View {
        VStack(alignment: .leading, spacing: 4) {
            // One line, so Return saves.
            LiveTitleField(live: live, focus: $titleFocused, flagged: titleFlagged,
                           edited: { titleFlagged = false }, submit: save)
                .shake(when: titleFlagged)
            Rectangle().fill(titleFlagged ? MiraTheme.danger : MiraTheme.line).frame(height: 1)
            if titleFlagged {
                Text(FormWords.needsName).font(MiraTheme.Fonts.caption).foregroundStyle(MiraTheme.danger)
            }
        }
    }

    private var kindRow: some View {
        FlowLayout(spacing: 6) {
            ForEach(EntryKind.allCases, id: \.self) { k in
                ChipButton(k.label, isOn: becomes == nil && draft.kind == k) {
                    becomes = nil
                    draft.kind = k
                    // An event needs a day and a time: the next free half hour until she picks (2.5).
                    if k == .event {
                        if draft.day == nil { draft.day = session.today; draft.isAnytime = false }
                        if draft.startMinute == nil {
                            let on = draft.day ?? session.today
                            let busy = session.queries.items(on: on).compactMap { i in i.entry.startMinute.map { $0..<($0 + max(i.entry.durationMinutes ?? 60, 1)) } }
                            draft.startMinute = EventDraft.defaultStart(on: on, today: session.today, now: session.minuteNow(),
                                                                        dayStart: session.preferences.awake.start, busy: busy)
                            draft.durationMinutes = draft.durationMinutes ?? 60
                        }
                    }
                }
            }
            // Same choices as Add (call-out 28). New items go through Add itself.
            if entry != nil && !(entry?.isRepeating ?? false) {
                ChipButton("Habit", isOn: becomes == .habit) { becomes = .habit }
                ChipButton("Project", isOn: becomes == .project) { becomes = .project }
            }
        }
    }

    @ViewBuilder private var whenSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            FieldLabel("When")
            DayPicker(day: Binding(get: { draft.isAnytime ? nil : draft.day },
                                   set: { draft.day = $0; draft.isAnytime = $0 == nil }),
                      // An event happens on a day: it has no "Anytime" (UX review W15).
                      today: today, noneLabel: draft.kind == .event ? nil : "Anytime", weekStart: session.weekStart)
        }
        if !draft.isAnytime && draft.day != nil {
            VStack(alignment: .leading, spacing: 6) {
                FieldLabel("Time")
                // An event kept in Mira can be all day, as a calendar one can (build 13, 2.6).
                MiraTimePicker(minute: $draft.startMinute, noneLabel: draft.kind == .event ? "All day" : TimeWords.noSetTime)
            }
            if draft.startMinute != nil {
                VStack(alignment: .leading, spacing: 6) {
                    FieldLabel("Duration")
                    DurationPicker(minutes: $draft.durationMinutes, start: draft.startMinute)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                FieldLabel("Repeat")
                RepeatPicker(rule: $draft.repeatRule, start: draft.day ?? today, today: today)
            }
        }
    }

    // Projects, milestones, areas and people are lists she grows, so each is a dropdown, not
    // a row of chips (astrid, Dec 19). The people already on it show as chips she can take off.
    // Project and People always show, with "New project…" and "New person…" at the end, even
    // when she has none yet (build 13, 3.17).
    @ViewBuilder private var linksSection: some View {
        do {
            VStack(alignment: .leading, spacing: 6) {
                FieldLabel("Project")
                let made: [MiraDropdown.Option] = newProject.map { [.init(id: Self.newID + $0, label: $0, detail: "new")] } ?? []
                MiraDropdown("Pick a project", options: projects.map { .init(id: $0.id.uuidString, label: $0.title) } + made,
                             selection: Binding(get: { newProject.map { Self.newID + $0 } ?? draft.project?.id.uuidString }, set: { id in
                                 if let id, id.hasPrefix(Self.newID) { return }
                                 newProject = nil
                                 let p = projects.first { $0.id.uuidString == id }
                                 if p !== draft.project { draft.milestone = nil }
                                 draft.project = p
                             }), noneLabel: "No project", newLabel: "New project…") { name in
                    let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return nil }
                    // A project she already has is picked, not made twice.
                    if let have = projects.first(where: { $0.title.caseInsensitiveCompare(t) == .orderedSame }) {
                        newProject = nil; draft.milestone = nil; draft.project = have
                        return have.id.uuidString
                    }
                    newProject = t; draft.milestone = nil; draft.project = nil
                    return Self.newID + t
                }
            }
            if let project = draft.project, !project.orderedMilestones.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    FieldLabel("Milestone")
                    MiraDropdown("Pick a milestone", options: project.orderedMilestones.map { .init(id: $0.id.uuidString, label: $0.title) },
                                 selection: Binding(get: { draft.milestone?.id.uuidString },
                                                    set: { id in draft.milestone = project.orderedMilestones.first { $0.id.uuidString == id } }),
                                 noneLabel: "No milestone")
                }
            }
        }
        if !areas.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                FieldLabel("Area")
                MiraDropdown("Pick an area", options: areas.map { .init(id: $0.id.uuidString, label: $0.name) },
                             selection: Binding(get: { draft.area?.id.uuidString },
                                                set: { id in draft.area = areas.first { $0.id.uuidString == id } }),
                             noneLabel: "No area")
            }
        }
        do {
            VStack(alignment: .leading, spacing: 6) {
                FieldLabel("People")
                if !draft.people.isEmpty || !newPeople.isEmpty {
                    FlowLayout {
                        ForEach(draft.people, id: \.id) { p in
                            ChipButton("@" + p.name + "  ×", isOn: true) { draft.people.removeAll { $0 === p } }
                                .accessibilityLabel("Remove \(p.name)")
                        }
                        ForEach(newPeople, id: \.self) { n in
                            ChipButton("@" + n + "  ×", isOn: true) { newPeople.removeAll { $0 == n } }
                                .accessibilityLabel("Remove \(n)")
                        }
                    }
                }
                let left = people.filter { p in !draft.people.contains { $0 === p } }
                MiraDropdown("Add a person", options: left.map { .init(id: $0.id.uuidString, label: $0.name) },
                             selection: Binding(get: { nil }, set: { id in
                                 if let p = left.first(where: { $0.id.uuidString == id }) { draft.people.append(p) }
                             }), newLabel: "New person…") { name in
                    let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return nil }
                    if let have = people.first(where: { $0.name.caseInsensitiveCompare(t) == .orderedSame }) {
                        if !draft.people.contains(where: { $0 === have }) { draft.people.append(have) }
                    } else if !newPeople.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) {
                        newPeople.append(t)
                    }
                    // Any id closes the list; there's nothing to pick, the chip shows her.
                    return "added"
                }
            }
        }
    }

    private var subtasksSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            FieldLabel("Steps")
            ForEach($draft.subtasks) { $sub in
                HStack(spacing: 10) {
                    Check(isDone: sub.isDone, size: 18) { sub.isDone.toggle() }
                    // Steps wrap as they grow (build 14 review, 5.99); Return goes to "Add a step".
                    TextField("Step", text: ReturnKey.binding($sub.title, onReturn: { lowField = 2 }), axis: .vertical)
                        .focused($lowField, equals: 1)
                        .submitLabel(.return)
                        .font(MiraTheme.Fonts.body)
                        .textFieldStyle(.plain)
                        .foregroundStyle(sub.isDone ? MiraTheme.pencil : MiraTheme.ink)
                    Button {
                        draft.subtasks.removeAll { $0.id == sub.id }
                    } label: {
                        Image(systemName: "xmark").imageScale(.small).foregroundStyle(MiraTheme.faint)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove step")
                }
            }
            TextField("Add a step", text: ReturnKey.binding($newSubtask, onReturn: addStep), axis: .vertical)
                .focused($lowField, equals: 2)
                .font(MiraTheme.Fonts.body)
                .textFieldStyle(.plain)
                .submitLabel(.return)
                .onSubmit(addStep)
        }
    }

    /// Return in "Add a step": the step joins the list and the cursor stays for the next.
    private func addStep() {
        let t = newSubtask.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        draft.subtasks.append(Subtask(title: t))
        newSubtask = ""
        lowField = 2
    }

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            FieldLabel("Notes")
            TextField("", text: $draft.body, axis: .vertical)
                .focused($lowField, equals: 3)
                .font(MiraTheme.Fonts.body)
                .textFieldStyle(.plain)
                .lineLimit(3...12)
                .padding(10)
                .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
        }
    }

    /// Side by side where they fit; with large text or a narrow sheet, Save and Cancel first and
    /// Delete and Duplicate on a line of their own, so nothing is pushed past the edge.
    private var buttons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) {
                deleteButton
                duplicateButton
                Spacer(minLength: 0)
                cancelButton
                saveButton
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) { saveButton; cancelButton }
                if !isNew { HStack(spacing: 14) { deleteButton; duplicateButton } }
            }
            VStack(alignment: .leading, spacing: 10) {
                saveButton; cancelButton; deleteButton; duplicateButton
            }
        }
        .padding(.top, 4)
    }

    // Delete and Duplicate are plain words, about 18 points tall: the tap reaches 44 each way
    // (as the event form's Delete) and the look stays a word (build 11).
    @ViewBuilder private var deleteButton: some View {
        if !isNew {
            Button { confirmDelete = true } label: { Text("Delete").hitArea() }
                .font(MiraTheme.Fonts.calloutStrong)
                .foregroundStyle(MiraTheme.danger)
                .buttonStyle(.plain)
                .lineLimit(1).fixedSize()
                .accessibilityIdentifier("editor.delete")
        }
    }

    @ViewBuilder private var duplicateButton: some View {
        if !isNew, let entry {
            Button {
                try? session.perform { try $0.duplicate(entry).1 }
                dismiss()
            } label: { Text("Duplicate").hitArea() }
                .font(MiraTheme.Fonts.calloutStrong)
                .foregroundStyle(MiraTheme.sub)
                .buttonStyle(.plain)
                .lineLimit(1).fixedSize()
                .accessibilityIdentifier("editor.duplicate")
        }
    }

    private var cancelButton: some View {
        Button("Cancel") { dismiss() }
            .buttonStyle(MiraButtonStyle(kind: .ghost))
            .fixedSize()
            .accessibilityIdentifier("editor.cancel")
            .miraShortcut(.cancelAction)
    }

    private var saveButton: some View {
        Button(isNew ? "Add" : "Save", action: save)
            .buttonStyle(MiraButtonStyle(kind: .dark))
            .fixedSize()
            .accessibilityIdentifier("editor.save")
            .miraShortcut(.defaultAction)
    }

    // MARK: Saving

    /// Add and Save read the title as it stands, after the field has given up the keyboard, so
    /// the last word typed is always in it.
    private func save() {
        Typing.commit {
            draft.title = live.value
            checkAndSave()
        }
    }

    private func checkAndSave() {
        guard draft.validTitle != nil else {
            titleFlagged = true
            // "Give it a name." and the cursor in the name (build 14, 5.40).
            titleFocused = true
            return
        }
        if let entry, entry.isRepeating, openedDay != nil, becomes == nil {
            askScope = true
            return
        }
        commit(.everyTime)
    }

    private func commit(_ scope: RepeatScope) {
        do {
            // "New project…" and "New person…" are made now, on Save, so Cancel leaves nothing
            // behind (build 13, 3.17). They get their own Undo ("Added garden").
            if newProject != nil || !newPeople.isEmpty {
                guard draft.validTitle != nil else { titleFlagged = true; return }
                let made = try session.commands.makeLinks(project: newProject, people: newPeople)
                if let p = made.project { draft.project = p; draft.milestone = nil }
                draft.people += made.people.filter { p in !draft.people.contains { $0 === p } }
                newProject = nil; newPeople = []
                let undo = made.undo
                session.perform { _ in undo }
            }
            if let entry, let becomes, let title = draft.validTitle {
                switch becomes {
                case .habit: try session.perform { try $0.turnIntoHabit(entry, title: title) }
                case .project: try session.perform { try $0.turnIntoProject(entry, title: title) }
                }
            } else if let entry, entry.state == .inbox {
                // Saved from an Inbox card: it's filed where the editor says (review 04, UI 1).
                try session.perform { try $0.saveAndFile(entry, draft: draft) }
            } else if let entry {
                try session.perform { try $0.save(entry, draft: draft, scope: scope, day: openedDay) }
            } else {
                // A new item's title is read for a day and time like Quick Add's, and those
                // words leave it: "send photos tomorrow" is "send photos", tomorrow.
                let read = session.queries.readWhen(draft, today: draft.day ?? session.today, dayPicked: dayPicked)
                let (_, added) = try session.commands.add(read)
                // The toast names what was added and where (recheck N14: it said only "Added"), in
                // the same words as Ask and every other add (build 14, 5.62).
                session.show(added)
            }
            dismiss()
        } catch {
            titleFlagged = true
        }
    }
}
