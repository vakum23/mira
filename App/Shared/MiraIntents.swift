import AppIntents
import SwiftData
import WidgetKit
import MiraCore
import MiraModel
import MiraDomain
#if !os(watchOS)
import MiraServices
#endif

// Siri, Shortcuts, Spotlight and widget buttons. Each intent calls the same commands as the app.

struct AddItemIntent: AppIntent {
    static let title: LocalizedStringResource = "Add to Mira"
    static let description = IntentDescription("Adds a task, event or note. Mira reads the words the same way as the notebook.")

    @Parameter(title: "What", requestValueDialog: "What should I add?")
    var text: String

    static var parameterSummary: some ParameterSummary { Summary("Add \(\.$text) to Mira") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // No shared store yet: say so, and add nothing (never "Added." for a line that went nowhere).
        let commands = try SharedStore.writer()
        let engine = AskEngine(queries: Queries(commands.context), today: commands.today(), minute: Self.minuteNow())
        let (entry, added) = try engine.add(text, with: commands)
        // Listed in What Mira did, with Undo, like a filing; and on the widgets now.
        commands.recordAdded(entry, why: "You asked Siri")
        try SharedStore.didWrite(commands)
        // What and where: "Added “milk” to Anytime." (build 14, 5.62).
        return .result(dialog: IntentDialog(stringLiteral: added.message + "."))
    }

    static func minuteNow() -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}

#if !os(watchOS)
/// "Ask Mira": a question about her own things, answered aloud by the same rules as Ask in the
/// app, with her calendars and Settings › What Ask may read. It changes nothing. Not on the
/// Watch, which can't read her calendars and would leave those events out.
struct AskMiraIntent: AppIntent {
    static let title: LocalizedStringResource = "Ask Mira"
    static let description = IntentDescription("Answers a question about your day, projects, habits or people.")
    /// Her plans are read aloud, so the device has to be unlocked.
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Question", requestValueDialog: "What do you want to ask?")
    var question: String

    static var parameterSummary: some ParameterSummary { Summary("Ask Mira \(\.$question)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard SharedStore.isReady else { throw NotSetUp() }
        let prefs = Preferences.load()
        let commands = SharedStore.commands
        let queries = Queries(commands.context, weekStart: prefs.weekStart)
        let today = commands.today()
        let minute = AddItemIntent.minuteNow()
        let calendars = VisibleCalendarSource(EventKitCalendarSource())
        calendars.shown = { queries.shownCalendarIDs() }
        // Events that start on the day, as Ask and Plan my day read them in the app.
        func events(on day: LocalDay) -> [CalendarEvent] {
            calendars.hasAccess ? calendars.events(from: day, through: day).filter { $0.day == day } : []
        }
        var engine = AskEngine(queries: queries, today: today, minute: minute, weekStart: prefs.weekStart,
                               readsNotes: prefs.askReadsNotes, readsPeople: prefs.askReadsPeople)
        engine.calendarEvents = { day in
            events(on: day).map { AskEvent(title: $0.title, startMinute: $0.startMinute, durationMinutes: $0.durationMinutes) }
        }
        engine.planToday = {
            queries.planMyDay(on: today, now: minute, awake: prefs.awake, events: events(on: today), weekStart: prefs.weekStart)
        }
        let said = engine.spoken(question)
        return .result(dialog: "\(said)")
    }
}
#endif

struct OpenTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Today"
    static let openAppWhenRun = true

    #if os(watchOS)
    func perform() async throws -> some IntentResult { .result() }
    #else
    /// Opens Mira on Today, wherever it was left.
    @MainActor
    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(URL(string: "mira://today")!))
    }
    #endif
}

struct ItemEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Item"
    static let defaultQuery = ItemQuery()
    var id: String
    var title: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }
}

struct ItemQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [ItemEntity] {
        guard SharedStore.isReady else { return [] }
        let q = Queries(SharedStore.container.mainContext)
        return identifiers.compactMap { id in q.entry(id: id).map { ItemEntity(id: id, title: $0.title) } }
    }

    @MainActor
    func suggestedEntities() async throws -> [ItemEntity] {
        guard SharedStore.isReady else { return [] }
        let commands = SharedStore.commands
        return Queries(commands.context).items(on: commands.today())
            .filter { $0.kind == .task && !$0.isDone }
            .map { ItemEntity(id: $0.entry.id.uuidString, title: $0.title) }
    }
}

struct MarkDoneIntent: AppIntent {
    static let title: LocalizedStringResource = "Mark done in Mira"

    @Parameter(title: "Item")
    var item: ItemEntity

    init() {}
    init(item: ItemEntity) { self.item = item }

    /// Marks it done for today and never un-ticks: a repeating item already done today stays done.
    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let commands = try SharedStore.writer()
        guard let e = Queries(commands.context).entry(id: item.id) else { return .result(dialog: "That's gone now.") }
        do {
            _ = try commands.markDone(e, on: commands.today())
        } catch DomainError.alreadyDone {
            return .result(dialog: "Already done today.")
        }
        try SharedStore.didWrite(commands, about: [item.id])
        return .result(dialog: "Done.")
    }
}

/// "Just this one" or "All future", for moving a repeating item.
enum MoveScope: String, AppEnum {
    case justThisOne, allFuture
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Which"
    static let caseDisplayRepresentations: [MoveScope: DisplayRepresentation] = [
        .justThisOne: "Just this one",
        .allFuture: "All future",
    ]
}

/// "Move gym to Friday": a repeating item asks "Just this one / All future", as the editor and
/// Ask do; Ask's own rules carry out the move.
struct MoveItemIntent: AppIntent {
    static let title: LocalizedStringResource = "Move in Mira"

    @Parameter(title: "Item")
    var item: ItemEntity

    @Parameter(title: "Day")
    var day: Date

    @Parameter(title: "Which")
    var scope: MoveScope?

    static var parameterSummary: some ParameterSummary { Summary("Move \(\.$item) to \(\.$day)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let commands = try SharedStore.writer()
        let queries = Queries(commands.context)
        let today = commands.today()
        guard let e = queries.entry(id: item.id) else { return .result(dialog: "That's gone now.") }
        let to = LocalDay(day)
        let engine = AskEngine(queries: queries, today: today, minute: AddItemIntent.minuteNow())
        if e.isRepeating {
            guard let scope else { throw $scope.needsValueError("Just this one, or all future?") }
            guard let from = engine.nextOpenDay(of: e) else { return .result(dialog: "There's nothing left to move.") }
            _ = try engine.apply(.move(entryID: e.id, to: to, from: from), scope: scope == .justThisOne ? .thisDayOnly : .everyTime,
                                 with: commands)
        } else {
            _ = try engine.apply(.move(entryID: e.id, to: to), with: commands)
        }
        try SharedStore.didWrite(commands, about: [item.id])
        return .result(dialog: "Moved.")
    }
}

struct HabitEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Habit"
    static let defaultQuery = HabitQuery()
    var id: String
    var title: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }
}

struct HabitQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [HabitEntity] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    @MainActor
    func suggestedEntities() async throws -> [HabitEntity] {
        guard SharedStore.isReady else { return [] }
        return Queries(SharedStore.container.mainContext).habits()
            .filter { !$0.isPaused && $0.source == .manual }
            .map { HabitEntity(id: $0.id.uuidString, title: $0.title) }
    }
}

struct LogHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a habit in Mira"

    @Parameter(title: "Habit")
    var habit: HabitEntity

    init() {}
    init(habit: HabitEntity) { self.habit = habit }

    static var parameterSummary: some ParameterSummary { Summary("Log \(\.$habit)") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let commands = try SharedStore.writer()
        let today = commands.today()
        guard let h = Queries(commands.context).habits().first(where: { $0.id.uuidString == habit.id }) else {
            return .result(dialog: "I couldn't find that habit.")
        }
        // The same tap as Today's ring: an amount habit adds its step, a tick ticks or unticks,
        // and a habit read from Apple Health takes no tap.
        guard let undo = commands.tap(h, on: today) else {
            return .result(dialog: "\(h.title) comes from Apple Health.")
        }
        try SharedStore.didWrite(commands, about: [h.id.uuidString])
        return .result(dialog: "\(undo.message == "Not done" ? "Unticked" : "Logged") \(h.title).")
    }
}

// MARK: - Trackers and projects (widget buttons and "Edit widget" dropdowns)

struct TrackerEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Tracker"
    static let defaultQuery = TrackerEntityQuery()
    var id: String
    var name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct TrackerEntityQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [TrackerEntity] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    /// Every tracker, in Today's order, so the dropdown grows with hers.
    @MainActor
    func suggestedEntities() async throws -> [TrackerEntity] {
        guard SharedStore.isReady else { return [] }
        return Queries(SharedStore.container.mainContext).trackers().map { TrackerEntity(id: $0.id.uuidString, name: $0.name) }
    }
}

/// Logs a value for today: a mood face, a yes for the day, or an amount.
struct LogTrackerIntent: AppIntent {
    static let title: LocalizedStringResource = "Log a tracker in Mira"
    static let isDiscoverable = false

    @Parameter(title: "Tracker") var trackerID: String
    @Parameter(title: "Value") var value: Double
    /// For mood: the face picked, such as "calm".
    @Parameter(title: "Label") var label: String?

    init() {}
    init(trackerID: String, value: Double, label: String? = nil) {
        self.trackerID = trackerID
        self.value = value
        self.label = label
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let commands = try SharedStore.writer()
        let today = commands.today()
        if let t = Queries(commands.context).trackers().first(where: { $0.id.uuidString == trackerID }), t.takesManualLogs {
            // A yes for the day: the latest answer counts, as on Today. Saying yes when the
            // answer is already yes changes nothing. A mood picked again replaces the face shown.
            let alreadyYes = label == nil && t.config.check == .yesNo && (Queries(commands.context).answer(t, on: today) ?? 0) > 0
            if !alreadyYes { _ = commands.log(t, on: today, value: value, label: label) }
            try SharedStore.didWrite(commands, about: [trackerID])
        }
        return .result()
    }
}

/// The + button: adds the tracker's step for today (a glass, ten pages, an episode).
struct IncrementTrackerIntent: AppIntent {
    static let title: LocalizedStringResource = "Add to a tracker in Mira"
    static let isDiscoverable = false

    @Parameter(title: "Tracker") var trackerID: String
    @Parameter(title: "By") var by: Double

    init() {}
    init(trackerID: String, by: Double) {
        self.trackerID = trackerID
        self.by = by
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let commands = try SharedStore.writer()
        let today = commands.today()
        if let t = Queries(commands.context).trackers().first(where: { $0.id.uuidString == trackerID }), t.takesManualLogs {
            if t.mode == .thing {
                // "Mark as finished?" is asked in the app, from the tile, once it reaches the end.
                _ = commands.logThing(t, amount: by, on: today)
            } else {
                _ = commands.log(t, on: today, value: by)
            }
            try SharedStore.didWrite(commands, about: [trackerID])
        }
        return .result()
    }
}

struct ProjectEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Project"
    static let defaultQuery = ProjectEntityQuery()
    var id: String
    var title: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }
}

struct ProjectEntityQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [ProjectEntity] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    @MainActor
    func suggestedEntities() async throws -> [ProjectEntity] {
        guard SharedStore.isReady else { return [] }
        return Queries(SharedStore.container.mainContext).projects().filter { $0.status != .done }
            .map { ProjectEntity(id: $0.id.uuidString, title: $0.title) }
    }
}

#if os(iOS)
/// "Jot it down" from Control Center, the Action button or Shortcuts: opens Mira ready to
/// write. What she writes lands in the Inbox.
struct JotItDownIntent: AppIntent {
    static let title: LocalizedStringResource = "Jot it down"
    static let description = IntentDescription("Opens Mira ready to write something down. It lands in your Inbox.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(URL(string: "mira://capture/write")!))
    }
}
#endif

struct MiraShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AddItemIntent(), phrases: ["Add to \(.applicationName)", "Tell \(.applicationName)"],
                    shortTitle: "Add", systemImageName: "plus.circle")
        #if !os(watchOS)
        AppShortcut(intent: AskMiraIntent(), phrases: ["Ask \(.applicationName)", "Ask \(.applicationName) a question"],
                    shortTitle: "Ask Mira", systemImageName: "questionmark.bubble")
        #endif
        AppShortcut(intent: MoveItemIntent(), phrases: ["Move \(\.$item) in \(.applicationName)"],
                    shortTitle: "Move", systemImageName: "calendar")
        AppShortcut(intent: LogHabitIntent(), phrases: ["Log \(\.$habit) in \(.applicationName)"],
                    shortTitle: "Log habit", systemImageName: "checkmark.circle")
        AppShortcut(intent: OpenTodayIntent(), phrases: ["Open \(.applicationName) Today"],
                    shortTitle: "Today", systemImageName: "sun.max")
        #if os(iOS)
        AppShortcut(intent: JotItDownIntent(), phrases: ["Jot it down in \(.applicationName)"],
                    shortTitle: "Jot it down", systemImageName: "pencil.line")
        #endif
    }
}
