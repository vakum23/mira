import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraParse
import MiraDesign

/// "Add anything": write it the way you would say it. Mira shows what she heard as you type,
/// and you can correct the kind before it's added (`core-sheets.js` add).
struct AddAnythingSheet: View {
    /// The day the sheet was opened from, if it was a day page other than today.
    var day: LocalDay? = nil
    /// Opened from the Anytime list: a line with no day stays in Anytime (review 05, UI 7).
    var anytime = false
    /// What it adds, picked before she types (the + on To do adds a task; its menu's Note a note).
    var kind: AddKind? = nil
    /// Inside a project: a task lands in it.
    var project: Project? = nil
    /// Words carried over from Today's event form.
    var text0: String = ""
    /// Today's +: an Event | Task switch at the top; Event hands over the words typed so far.
    var toEvent: ((String) -> Void)? = nil
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss

    /// A new event with no time said starts at the next free half hour, as the + does (build 13).
    private func defaultEventStart(_ day: LocalDay) -> Int {
        let blocks = session.queries.timeline(on: day, events: []).blocks
        return EventDraft.defaultStart(on: day, today: session.today, now: session.minuteNow(), dayStart: session.preferences.awake.start,
                                       busy: blocks.compactMap { b in b.start.map { $0..<($0 + max(b.duration, 1)) } })
    }
    @State private var text = ""
    @State private var kindOverride: AddKind?
    @State private var invalid = false
    @FocusState private var focused: Bool
    @State private var capture: CaptureMode?
    /// Her people, projects and habits, read once when Add opens, not on every keystroke (the
    /// chips trailed her typing while each letter fetched them again).
    @State private var names: ParseContext?

    enum AddKind: String, CaseIterable, Identifiable {
        case task, event, habit, note, project
        var id: String { rawValue }
        var label: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let toEvent {
                MiraSegment([.init(true, "Event"), .init(false, "Task")],
                            selection: Binding(get: { false }, set: { if $0 { toEvent(text) } }))
                    .fixedSize()
                    .padding(.bottom, 12)
                    .accessibilityIdentifier("add.kind")
            }
            // Inside a project it says so: what's added goes there, with no day unless one is said (5.36).
            SheetHeader(kind.map { "New \($0.rawValue)" } ?? "Add anything") {
                Text(project.map { "In \($0.title)" } ?? "Write it the way you would say it.")
            }
            TextField("text sam about thursday at 6pm…", text: $text, axis: .vertical)
                .lineLimit(2...4)
                .font(MiraTheme.Fonts.serif(18))
                .foregroundStyle(MiraTheme.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(invalid ? MiraTheme.accent : focused ? MiraTheme.accent : MiraTheme.line,
                                  lineWidth: focused || invalid ? 1.5 : 1))
                .shake(when: invalid)
                .focused($focused)
                // The plain return key, not the system's blue Done, which is off the palette (UI 37).
                .submitLabel(.return)
                .onSubmit(save)
                .onChange(of: text) { invalid = false; if text.isEmpty { kindOverride = kind } }
                .padding(.top, 16)
                .accessibilityLabel("What to add")
            heard
                .frame(minHeight: 38, alignment: .leading)
                .padding(.top, 10)
                .padding(.bottom, 6)
            // On one line where it fits, else Keep in Inbox goes under (large text, a narrow phone).
            // Not `Fits`: its hidden measuring copy would hold a second Return shortcut for Add.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { sayOrSnap; Spacer(minLength: 8); keepButton; addButton }
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) { sayOrSnap; Spacer(minLength: 8); addButton }
                    keepButton
                }
            }
            .padding(.top, 12)
        }
        .miraSheet(.medium)
        // The field is ready the moment the sheet shows, and again once the sheet has settled,
        // so the first keystrokes after + land (recheck N6, QA N4). Her names are read a moment
        // later, off the way of the keyboard.
        .defaultFocus($focused, true)
        .onAppear {
            if text.isEmpty, !text0.isEmpty { text = text0 }
            if kindOverride == nil { kindOverride = kind }
            focused = true
        }
        .task {
            await Task.yield()
            if names == nil { names = session.queries.parseContext(day: day ?? session.today) }
            try? await Task.sleep(for: .milliseconds(350))
            if !focused { focused = true }
        }
        .sheet(item: $capture) { mode in
            switch mode {
            // Filed from here, Add closes too, and lines with no day land on the day Add was
            // opened on (review 04, UI 10).
            case .voice: VoiceCaptureSheet(capturedOn: day, filed: { dismiss() })
            case .photo: PhotoCaptureSheet(capturedOn: day, filed: { dismiss() })
            }
        }
    }

    /// Say it, or a photo of paper (`add-modes`).
    @ViewBuilder private var sayOrSnap: some View {
        Button { capture = .voice } label: { LineIcon(.mic, size: 17).frame(width: 38, height: 38) }
            .buttonStyle(PillIconStyle()).accessibilityLabel("Voice")
        Button { capture = .photo } label: { LineIcon(.camera, size: 17).frame(width: 38, height: 38) }
            .buttonStyle(PillIconStyle()).accessibilityLabel("Photo of paper")
    }

    private var keepButton: some View {
        Button("Not sure? Keep in Inbox", action: keepInInbox)
            .buttonStyle(MiraButtonStyle(kind: .link))
    }

    private var addButton: some View {
        Button("Add", action: save)
            .buttonStyle(MiraButtonStyle(kind: .dark))
            .keyboardShortcut(.defaultAction)
            .accessibilityIdentifier("capture.add")
    }

    enum CaptureMode: String, Identifiable { case voice, photo; var id: String { rawValue } }

    // MARK: What Mira heard

    @ViewBuilder
    private var heard: some View {
        if let p = parsed {
            // What it is, as a switch; what Mira heard, on its own line (UI review 37).
            VStack(alignment: .leading, spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    MiraSegment(AddKind.allCases.map { .init($0, $0.label) },
                                selection: Binding(get: { kind(for: p) }, set: { kindOverride = $0 }), small: true)
                        .padding(.trailing, 24)
                }
                .trailingFade()
                let bits = details(p)
                if !bits.isEmpty {
                    HStack(alignment: .center, spacing: 10) {
                        Text("MIRA HEARD").font(Font.custom("Inter", size: 10.5, relativeTo: .caption2).weight(.bold))
                            .tracking(1.4).foregroundStyle(MiraTheme.faint).lineLimit(1).fixedSize()
                        FlowLayout(spacing: 6) {
                            ForEach(bits, id: \.self) { Chip($0, kind: .suggested).pop(on: true) }
                        }
                    }
                }
            }
        } else {
            HStack(alignment: .center, spacing: 10) {
                Text("TRY").font(Font.custom("Inter", size: 10.5, relativeTo: .caption2).weight(.bold))
                    .tracking(1.4).foregroundStyle(MiraTheme.faint).lineLimit(1).fixedSize()
                FlowLayout(spacing: 6) {
                    ForEach(["walk at 10am tomorrow", "ch 8 beats for the novel", "call mom friday"], id: \.self) { t in
                        Button { text = t } label: { Chip(t) }.buttonStyle(PressScale())
                    }
                }
            }
        }
    }

    /// One list of her names for the parser, from Queries (review 04, architect 13).
    private var context: ParseContext { names ?? session.queries.parseContext(day: day ?? session.today) }

    private var parsed: ParsedLine? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : RuleParser.parse(t, context: context)
    }

    private func kind(for p: ParsedLine) -> AddKind {
        if let kindOverride { return kindOverride }
        if p.repeatRule != nil && p.startMinute == nil { return .habit }
        switch p.kind {
        case .event: return .event
        case .note: return .note
        default: return .task
        }
    }

    private func details(_ p: ParsedLine) -> [String] {
        var out: [String] = []
        // The whole span she said: "3 – 4 PM", not just "3 PM".
        if let m = p.startMinute { out.append(Labels.timeSpan(start: m, length: p.durationMinutes)) }
        else if let len = p.durationMinutes, len > 0 { out.append("for " + Labels.duration(minutes: len)) }
        if let d = p.day { out.append(Labels.day(d, today: session.today).lowercasedFirstIfRelative) }
        if let project = p.project { out.append(project) }
        out += p.people
        return out
    }

    // MARK: Saving

    /// The field gives up the keyboard first, so the last word typed (or an autocorrection still
    /// pending) is in the text that's saved, and one tap on Add is enough.
    private func keepInInbox() { Typing.commit { keepNow() } }

    private func keepNow() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { invalid = true; focused = true; return }
        // Kept with Mira's guess, so the card can be accepted in one tap (review 04, architect 12).
        if let (_, undo) = try? session.commands.keepInInbox(t, capturedOn: day) {
            session.show(undo)
        }
        dismiss()
    }

    private func save() { Typing.commit { saveNow() } }

    private func saveNow() {
        guard let p = parsed else { invalid = true; focused = true; return }
        let k = kind(for: p)
        let title = p.title.isEmpty ? p.source : p.title
        do {
            switch k {
            case .habit:
                let (habit, undo) = try session.commands.addHabit(title: title, rhythm: HabitRhythm(repeat: p.repeatRule, start: p.day ?? session.today))
                let id = habit.id
                session.show(Undo("Habit added", revert: undo.revert), open: { [session] in
                    session.opening = .habit(id); Place.open(.vision)
                })
            case .project:
                let (project, undo) = try session.commands.addProject(title: p.source)
                let id = project.id
                session.show(Undo("Project added", revert: undo.revert), open: { [session] in
                    session.opening = .project(id); Place.open(.vision)
                })
            case .note:
                let (note, undo) = try session.commands.addNote(title: title, body: p.detail ?? "", topic: p.topic)
                let id = note.id
                session.show(Undo("Saved as a note", revert: undo.revert), open: { [session] in
                    session.opening = .note(id); Place.open(.library)
                })
            case .task, .event:
                // As the prototype: no day said means today (or the day page it was opened from),
                // unless it says "anytime" or "someday", or it's a task added inside a project.
                let onDay = Self.day(for: p, event: k == .event, anytime: anytime, inProject: project != nil,
                                     capturedOn: day ?? session.today)
                var d = EntryDraft(kind: k == .event ? .event : .task, title: title, body: p.detail ?? "", day: onDay,
                                   startMinute: p.startMinute ?? (k == .event ? defaultEventStart(onDay ?? session.today) : nil),
                                   durationMinutes: p.durationMinutes ?? (k == .event || p.startMinute != nil ? 60 : nil),
                                   isAnytime: onDay == nil, repeatRule: p.repeatRule)
                d.project = project ?? session.queries.projects().first { $0.title == p.project }
                d.people = session.queries.people(named: p.people)
                let (made, undo) = try session.commands.add(d)
                let id = made.id
                // "Open" opens the thing itself, over the page she's on (recheck N14).
                session.show(Undo(message(for: d, eventWithoutTime: k == .event && p.startMinute == nil), revert: undo.revert),
                             open: { [session] in session.opening = .entry(id) })
            }
            dismiss()
        } catch {
            invalid = true
        }
    }

    /// The day a new task or event lands on. From Anytime, or a task from inside a project, no day
    /// unless one is said (build 14, 5.36: a project's + put its tasks on today). An event always
    /// has one.
    static func day(for p: ParsedLine, event: Bool, anytime: Bool, inProject: Bool, capturedOn: LocalDay) -> LocalDay? {
        if event { return p.day ?? capturedOn }
        if anytime || inProject { return p.day }
        return CaptureDefaults.day(for: p, capturedOn: capturedOn)
    }

    private func message(for d: EntryDraft, eventWithoutTime: Bool) -> String {
        Self.message(for: d, eventWithoutTime: eventWithoutTime, today: session.today)
    }

    /// The toast after Add: where it went, and the real time an event with no time said was given
    /// (build 14, 5.34: it said "12 PM" whatever the time was).
    static func message(for d: EntryDraft, eventWithoutTime: Bool, today: LocalDay) -> String {
        let at = d.startMinute.map { " at \(Labels.time(minute: $0))" } ?? ""
        if eventWithoutTime, d.startMinute != nil, let day = d.day {
            let when = day == today ? "" : " " + Labels.dayInSentence(day, today: today)
            return "Added\(when)\(at) · open it to change the time"
        }
        guard let day = d.day else { return d.project.map { "Added to \($0.title)" } ?? "Added to Anytime" }
        if day == today {
            if d.startMinute != nil { return "Added to your schedule\(at)" }
            return "Added to Today"
        }
        let label = Labels.day(day, today: today)
        return "Added to \(label.lowercasedFirstIfRelative)\(at)"
    }
}


/// The round paper-2 buttons beside a sheet's actions (`.pill-b`).
struct PillIconStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(MiraTheme.ink)
            .background(MiraTheme.paper2, in: Circle())
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(MiraTheme.Motion.spring, value: configuration.isPressed)
    }
}
