import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// What the event form was opened for.
struct EventFormTarget: Identifiable {
    enum Mode {
        case new(EventDraft)
        /// An event in a device calendar, on the day it was tapped.
        case calendar(CalendarEvent, EventDetails)
        /// An event kept in Mira. `day` is the day it was opened on, for one that repeats.
        case mira(Entry, day: LocalDay?)
        /// A line on the review sheet: nothing is saved, the row takes the details.
        case review(EventDraft, (EventDraft) -> Void)
    }
    let id = UUID()
    let mode: Mode
}

/// New event, and Edit event: title, all day, start and end, calendar, place, repeat, alert, notes.
/// It saves to the calendar she picks; with no calendar to save to, the event stays in Mira, with
/// only the fields Mira can keep.
struct EventForm: View {
    let mode: EventFormTarget.Mode
    /// From Calendar: "Open the day".
    var openDay: ((LocalDay) -> Void)? = nil
    /// For an event kept in Mira: its project, people and the rest, in the item editor.
    var more: (() -> Void)? = nil
    /// Today's +: an Event | Task switch at the top; Task hands over the title typed so far.
    var toTask: ((String) -> Void)? = nil
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.formSheetWidth) private var formSheetWidth
    /// The calendar she last saved a new event to.
    @AppStorage("mira.lastEventCalendar") private var lastCalendar = ""

    @State private var draft: EventDraft
    /// What the form opened with: what's different is what's saved.
    @State private var original: EventDraft
    @State private var open: OpenPart?
    @State private var titleFlagged = false
    @State private var problem: String?
    @State private var asking: Ask?
    @FocusState private var titleFocused: Bool
    /// Return in the title moves on to the place, when the form has one (build 14, 5.29).
    @FocusState private var placeFocused: Bool

    private struct OpenPart: Equatable { var end: Bool; var part: DayTimeRow.Part }
    private enum Ask: String, Identifiable { case saveScope, saveFuture, delete; var id: String { rawValue } }

    init(mode: EventFormTarget.Mode, today: LocalDay, openDay: ((LocalDay) -> Void)? = nil, more: (() -> Void)? = nil,
         toTask: ((String) -> Void)? = nil) {
        self.mode = mode
        self.openDay = openDay
        self.more = more
        self.toTask = toTask
        let d: EventDraft = switch mode {
        case .new(let d): d
        case .calendar(_, let details): details.draft
        case .mira(let e, let day): EventDraft(EntryDraft(e, on: day), today: today)
        case .review(let d, _): d
        }
        _draft = State(initialValue: d)
        _original = State(initialValue: d)
    }

    // MARK: What it can hold

    private var details: EventDetails? { if case .calendar(_, let d) = mode { return d } else { return nil } }
    private var isNew: Bool { if case .new = mode { return true } else { return false } }
    private var calendars: [DeviceCalendar] { connections?.calendar.writableCalendars ?? [] }
    /// Goes to, or is in, a device calendar; otherwise Mira keeps it.
    private var inCalendar: Bool {
        switch mode {
        case .new: !calendars.isEmpty
        case .calendar: true
        case .mira, .review: false
        }
    }
    private var repeats: Bool {
        switch mode {
        case .calendar(_, let d): d.repeats
        case .mira(let e, _): e.isRepeating
        default: false
        }
    }
    private var changed: Bool { draft != original }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let toTask {
                    MiraSegment([.init(false, "Event"), .init(true, "Task")],
                                selection: Binding(get: { false }, set: { if $0 { toTask(draft.title) } }))
                        .fixedSize()
                        .accessibilityIdentifier("add.kind")
                }
                Text(isNew ? "New event" : "Edit event").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
                titleField
                when
                if inCalendar { calendarField; placeField }
                repeatField
                if inCalendar { alertField }
                notesField
                if isNew, !inCalendar { staysInMira }
                links
            }
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(24)
        }
        .scrollDismissesKeyboard(.interactively)
        // Add with no name: back up to the name, where it says so (build 14, 5.40).
        .onChange(of: titleFlagged) { if titleFlagged { withAnimation(MiraTheme.Motion.ease) { proxy.scrollTo(Self.titleID, anchor: .top) } } }
        }
        // The buttons stay above the keyboard, so saving never needs a scroll; on a Mac they sit
        // below the form, where a click reaches them (5.82).
        .formButtonBar { buttons }
        .background(MiraTheme.paper)
        #if os(macOS)
        .frame(width: formSheetWidth)
        .frame(minHeight: formSheetWidth == nil ? nil : 480, idealHeight: formSheetWidth == nil ? nil : 640)
        #endif
        .presentationBackground(MiraTheme.paper)
        // A swipe never loses what she typed; Cancel does it on purpose.
        .interactiveDismissDisabled(changed)
        .onAppear {
            if isNew { titleFocused = true }
            if isNew, draft.calendarID == nil {
                draft.calendarID = (calendars.first { $0.id == lastCalendar } ?? calendars.first)?.id
                original.calendarID = draft.calendarID
            }
        }
        .onChange(of: titleFocused) { if titleFocused { open = nil } }
        .sheet(item: $asking, content: ask)
    }

    // MARK: Fields

    private var titleField: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Wraps as it grows (build 14 review, 5.99); Return still moves on.
            TextField("Title", text: ReturnKey.binding($draft.title, onReturn: { if inCalendar { placeFocused = true } else { titleFocused = false } }),
                      axis: .vertical)
                .font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                .textFieldStyle(.plain)
                .focused($titleFocused)
                .submitLabel(inCalendar ? .next : .return)
                .onSubmit { if inCalendar { placeFocused = true } }
                .onChange(of: draft.title) { titleFlagged = false }
                .shake(when: titleFlagged)
                .accessibilityIdentifier("event.title")
            Rectangle().fill(titleFlagged ? MiraTheme.danger : MiraTheme.line).frame(height: MiraTheme.Metrics.hairline)
            if titleFlagged { Text(FormWords.needsName).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger) }
        }
        .id(Self.titleID)
    }

    static let titleID = "event.form.title"

    private var when: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Mira's own events can be all day too (build 13, 2.6); Place stays for calendar ones.
            SwitchRow(title: "All day", isOn: Binding(get: { draft.isAllDay }, set: { on in
                withAnimation(MiraTheme.Motion.ease) { open = nil; draft.setAllDay(on) }
            }))
            rule
            DayTimeRow("Starts", day: draft.startDay, minute: draft.isAllDay ? nil : draft.startMinute, today: session.today,
                       weekStart: session.weekStart, open: part(end: false),
                       setDay: { draft.setStart(day: $0) }, setMinute: { draft.setStart(minute: $0) })
            rule
            // Mira keeps an event on one day, so its end is only a time (it can be past midnight).
            DayTimeRow("Ends", day: draft.endDay, minute: draft.isAllDay ? nil : draft.endMinute, picksDay: inCalendar, today: session.today,
                       weekStart: session.weekStart, open: part(end: true),
                       setDay: { draft.setEnd(day: $0) }, setMinute: { draft.setEnd(minute: $0) })
        }
        .padding(.horizontal, 14).padding(.vertical, 4)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MiraTheme.line))
    }

    private var rule: some View { Rectangle().fill(MiraTheme.line).frame(height: MiraTheme.Metrics.hairline) }

    /// One picker open at a time across both rows.
    private func part(end: Bool) -> Binding<DayTimeRow.Part?> {
        Binding(get: { open.flatMap { $0.end == end ? $0.part : nil } }, set: { p in
            titleFocused = false
            open = p.map { OpenPart(end: end, part: $0) }
        })
    }

    private func field<C: View>(_ label: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) { FieldLabel(label); content() }
    }

    private func fixed(_ text: String) -> some View {
        Text(text).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var calendarField: some View {
        field("Calendar") {
            if case .calendar(let event, let d) = mode, d.repeats {
                // One day of a series can't move to another calendar.
                fixed(event.calendarTitle)
            } else {
                MiraDropdown("Pick a calendar", options: calendars.map { .init(id: $0.id, label: $0.title, detail: $0.account.isEmpty ? nil : $0.account) },
                             selection: $draft.calendarID)
            }
        }
    }

    private var placeField: some View {
        field("Location") { box(TextField("Where", text: $draft.location).focused($placeFocused)).submitLabel(.return) }
    }

    @ViewBuilder private var repeatField: some View {
        field("Repeat") {
            if details?.ownRepeat == true {
                fixed("It repeats in a way you can only change in the Calendar app.")
            } else {
                RepeatPicker(rule: $draft.repeatRule, start: draft.startDay, today: session.today)
            }
        }
    }

    @ViewBuilder private var alertField: some View {
        field("Alert") {
            if details?.ownAlerts == true {
                fixed("It has alerts you can only change in the Calendar app.")
            } else {
                MiraDropdown("No alert", options: EventAlert.choices(allDay: draft.isAllDay, including: draft.alert).map { .init(id: String($0.minutes), label: $0.label) },
                             selection: Binding(get: { draft.alert.map(String.init) }, set: { draft.alert = $0.flatMap(Int.init) }),
                             noneLabel: "No alert", fixed: true)
            }
        }
    }

    private var notesField: some View {
        field("Notes") { box(TextField("", text: $draft.notes, axis: .vertical).lineLimit(3...10)).accessibilityLabel("Notes") }
    }

    private func box<F: View>(_ f: F) -> some View {
        f.font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink).textFieldStyle(.plain)
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
    }

    private var staysInMira: some View {
        fixed(connections?.calendar.hasAccess == true
              ? "This stays in Mira. To save events to a calendar, switch one on in Settings › Connections."
              : "This stays in Mira. To save events to your calendar, connect it in Settings › Connections.")
    }

    @ViewBuilder private var links: some View {
        if openDay != nil || more != nil {
            FlowLayout(spacing: 8) {
                // Not once something here has changed: opening the rest would lose it.
                if let more, !changed {
                    Button("Project, people and more", action: more).buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
                if let openDay {
                    Button("Open the day") { dismiss(); openDay(original.startDay) }.buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            }
        }
    }

    private var buttons: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let problem { Text(problem).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.danger).fixedSize(horizontal: false, vertical: true) }
            // Side by side where they fit; Delete on its own line with large text.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    deleteButton
                    Spacer(minLength: 0)
                    cancelButton
                    saveButton
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) { saveButton; cancelButton }
                    deleteButton
                }
                VStack(alignment: .leading, spacing: 10) { saveButton; cancelButton; deleteButton }
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 10)
        .background(MiraTheme.paper)
        .overlay(alignment: .top) { rule }
    }

    @ViewBuilder private var deleteButton: some View {
        if canDelete {
            // The word alone was about 18 points tall, so a first tap often landed beside it
            // (build 8 smoke check). The tap reaches 44 each way; the look stays a plain word.
            Button { asking = .delete } label: {
                Text("Delete").hitArea()
            }
            .font(MiraTheme.Fonts.calloutStrong).foregroundStyle(MiraTheme.danger).buttonStyle(.plain)
            .lineLimit(1).fixedSize()
            .accessibilityIdentifier("event.delete")
        }
    }

    private var cancelButton: some View {
        Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).fixedSize().miraShortcut(.cancelAction)
            .accessibilityIdentifier("event.cancel")
    }

    private var saveButton: some View {
        Button(saveLabel, action: save).buttonStyle(MiraButtonStyle(kind: .dark)).fixedSize()
            .accessibilityIdentifier("event.save")
            .miraShortcut(.defaultAction)
    }

    private var saveLabel: String {
        switch mode {
        case .new: "Add"
        case .review: "Done"
        default: "Save"
        }
    }
    private var canDelete: Bool {
        switch mode {
        case .calendar, .mira: true
        default: false
        }
    }

    // MARK: Asking first

    @ViewBuilder
    private func ask(_ a: Ask) -> some View {
        let mira = !inCalendar
        switch a {
        case .saveScope:
            ConfirmSheet(title: "Change which days?",
                         message: mira ? nil : "Changing all future events can't be undone.",
                         confirmLabel: mira ? "This day only" : "This event", danger: false,
                         secondaryLabel: mira ? "Every time" : "All future events", secondary: { commit(.allFuture) }) { commit(.thisEvent) }
        case .saveFuture:
            ConfirmSheet(title: "Change all future events?", message: "A new repeat changes this event and every one after it. This can't be undone.",
                         confirmLabel: "Change them", danger: false) { commit(.allFuture) }
        case .delete:
            if repeats {
                ConfirmSheet(title: "Delete “\(original.title)”?",
                             message: mira ? "Only this day. The rest of the series stays." : "This can't be undone.",
                             confirmLabel: mira ? "Delete this day" : "Delete this event",
                             secondaryLabel: mira ? "Delete the whole series" : "Delete all future events",
                             secondary: { delete(.allFuture) }) { delete(.thisEvent) }
            } else {
                ConfirmSheet(title: "Delete “\(original.title)”?",
                             message: mira ? "\(DeleteWords.goesToTrash) \(DeleteWords.restoreFrom)"
                                 : details?.canBringBack == false ? "Other people are invited, so this can't be undone."
                                 : "It's deleted from your calendar. You can undo this right after.",
                             confirmLabel: "Delete") { delete(.thisEvent) }
            }
        }
    }

    // MARK: Saving

    private func save() {
        // No name: the open picker closes, it says "Give it a name." and the cursor goes there (5.40).
        guard draft.validTitle != nil else { open = nil; titleFlagged = true; titleFocused = true; return }
        if case .calendar = mode, !changed { dismiss(); return }
        if case .mira = mode, !changed { dismiss(); return }
        guard repeats else { commit(.thisEvent); return }
        // A series' repeat can't change for one day of it.
        if inCalendar, draft.choseRepeat(from: original) { asking = .saveFuture } else { asking = .saveScope }
    }

    private func commit(_ scope: EventScope) {
        do {
            switch mode {
            case .new:
                if inCalendar, let source = connections?.calendar {
                    finish(try session.commands.addEvent(draft, to: source))
                    if let id = draft.calendarID { lastCalendar = id }
                } else {
                    var d = EntryDraft(kind: .event)
                    d.take(draft)
                    try session.perform { try $0.add(d).1 }
                }
            case .calendar(let event, _):
                guard let source = connections?.calendar else { return }
                var d = draft
                // Moved for one day only: the series keeps its own days.
                if repeats, scope == .thisEvent { d.repeatRule = original.repeatRule }
                finish(try session.commands.updateEvent(event, from: original, to: d, scope: scope, in: source))
            case .mira(let entry, let day):
                var d = EntryDraft(entry, on: day)
                d.take(draft)
                // One that doesn't repeat (yet) has no "this day only".
                try session.perform { try $0.save(entry, draft: d, scope: scope == .thisEvent && entry.isRepeating ? .thisDayOnly : .everyTime, day: day) }
            case .review(_, let done):
                var d = draft
                d.title = draft.validTitle ?? draft.title
                done(d)
            }
            dismiss()
        } catch {
            problem = words(error, "save")
        }
    }

    private func delete(_ scope: EventScope) {
        do {
            switch mode {
            case .calendar(let event, _):
                guard let source = connections?.calendar else { return }
                finish(try session.commands.deleteEvent(event, scope: scope, in: source))
            case .mira(let entry, let day):
                if entry.isRepeating, scope == .thisEvent, let day { session.perform { $0.deleteOccurrence(entry, on: day) } }
                else { session.perform { $0.delete(entry) } }
            default: return
            }
            dismiss()
        } catch {
            problem = words(error, "delete")
        }
    }

    private func words(_ error: Error, _ what: String) -> String {
        switch error as? CalendarWriteError {
        case .notFound: "This event was changed or deleted somewhere else. Close this and open it again."
        case .readOnly: "This calendar doesn't take changes. Pick another one."
        case nil: "Your calendar couldn't \(what) this. Try again."
        }
    }

    /// Every screen reads the calendars again, and the toast offers Undo where there is one.
    private func finish(_ change: EventChange) {
        connections?.refresh()
        if let undo = change.undo {
            session.show(Undo(change.message) { [connections] in
                try undo.revert()
                connections?.refresh()
            })
        } else {
            session.changed()
            session.toasts.show(message: change.message)
        }
    }
}

extension EntryDraft {
    /// The item as it is on one day of its series, as the item editor opens it.
    @MainActor init(_ entry: Entry, on day: LocalDay?) {
        self.init(entry)
        guard let day, entry.isRepeating else { return }
        self.day = day
        guard let occ = entry.occurrence(on: day) else { return }
        title = occ.titleOverride ?? title
        startMinute = occ.startMinuteOverride ?? startMinute
        durationMinutes = occ.durationOverride ?? durationMinutes
        self.day = occ.movedToDay ?? day
    }
}

// MARK: - Opening it

private struct NewEventKey: EnvironmentKey {
    static let defaultValue: (@MainActor @Sendable (LocalDay, Int?) -> Void)? = nil
}

extension EnvironmentValues {
    /// Opens New event on a day, at a time when she held a slot. Nil where a screen doesn't offer it.
    var newEvent: (@MainActor @Sendable (LocalDay, Int?) -> Void)? {
        get { self[NewEventKey.self] }
        set { self[NewEventKey.self] = newValue }
    }
}

extension View {
    /// Lets everything in this screen open New event.
    func offersNewEvent() -> some View { modifier(NewEventHost()) }
}

private struct NewEventHost: ViewModifier {
    @Environment(MiraSession.self) private var session
    @State private var target: EventFormTarget?

    func body(content: Content) -> some View {
        content
            .environment(\.newEvent) { day, minute in
                target = EventFormTarget(mode: .new(.new(on: day, at: minute, today: session.today, now: session.minuteNow())))
            }
            .sheet(item: $target) { EventForm(mode: $0.mode, today: session.today) }
            .sensoryFeedback(.impact, trigger: target?.id) { _, new in new != nil }
    }
}

/// The empty hours of a schedule: holding one opens New event at that half hour (a double-click on
/// the Mac too). It sits under the events, so holding or tapping those is unchanged.
struct EventSlots: View {
    let day: LocalDay?
    let hours: Range<Int>
    let hourHeight: CGFloat
    /// Where a minute sits, for a ruler that isn't even (Today's folds free stretches); nil for
    /// even hours.
    var place: ((Int) -> CGFloat)? = nil
    @Environment(\.newEvent) private var newEvent

    var body: some View {
        if let day, let newEvent, let place {
            ZStack(alignment: .topLeading) {
                ForEach(Array(hours.lowerBound * 2 ..< hours.upperBound * 2), id: \.self) { half in
                    let top = place(half * 30), h = place(half * 30 + 30) - top
                    if h > 4 {
                        Color.clear
                            .frame(height: h)
                            .contentShape(Rectangle())
                            .onLongPressGesture(minimumDuration: 0.4) { newEvent(day, half * 30) }
                            .offset(y: top)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .accessibilityHidden(true)
        } else if let day, let newEvent {
            VStack(spacing: 0) {
                ForEach(Array(hours.lowerBound * 2 ..< hours.upperBound * 2), id: \.self) { half in
                    Color.clear
                        .frame(height: hourHeight / 2)
                        .contentShape(Rectangle())
                        #if os(macOS)
                        .onTapGesture(count: 2) { newEvent(day, half * 30) }
                        #endif
                        .onLongPressGesture(minimumDuration: 0.4) { newEvent(day, half * 30) }
                }
            }
            // The page's + (Add event) does the same for VoiceOver.
            .accessibilityHidden(true)
        }
    }
}
