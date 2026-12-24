import SwiftUI
import SwiftData
import Observation
import MiraCore
import MiraModel
import MiraDomain
#if canImport(WidgetKit) && !os(watchOS)
import WidgetKit
#endif
import MiraParse

/// What every screen needs to change data: the commands, the queries, the toast, and today.
/// Put one in the environment at the app's root.
@MainActor
@Observable
public final class MiraSession {
    public let commands: MiraDomain.Commands
    public let toasts = ToastCenter()
    /// The user's settings. Saved whenever they change.
    public var preferences: Preferences {
        didSet {
            guard preferences != oldValue else { return }
            preferences.save(defaults)
            Queries.savedWeekStart = preferences.weekStart
            preferences.applyPalette()
            // Widgets read the same store: draw them again when something they show changed.
            if preferences.widgetKey != oldValue.widgetKey { Self.reloadWidgets() }
        }
    }
    /// Where her settings are saved: the shared (App Group) store, or the sample day's own.
    public let defaults: UserDefaults

    nonisolated static func reloadWidgets() {
        #if canImport(WidgetKit) && !os(watchOS)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
    public var weekStart: Weekday { preferences.weekStart }
    /// What went wrong opening the store this launch, if anything, to tell her plainly.
    public var storeProblem: StoreProblem?
    /// The sample day is on for good (test builds): it lives in memory, so a badge says so.
    public var onSampleDay = false
    /// Show Mira's pencil marks and margin notes.
    public var showMarks: Bool {
        get { preferences.showMarks }
        set { preferences.showMarks = newValue }
    }
    /// A person, collection or project another screen asked to show (a card in Ask or a search
    /// result). The Library or Vision opens it and clears this.
    public enum Opening: Equatable, Sendable {
        case person(UUID), collection(UUID), project(UUID)
        /// Calendar on one day ("Plan tomorrow", "Fri ›").
        case day(LocalDay)
        /// Vision's Habits or Anytime tab, or one habit's page.
        case habits, anytime, habit(UUID)
        /// The Library's People or Collections tab, from Search's "Jump to".
        case people, collections
        /// A note's own page in Library › Notes (from Ask and Search).
        case note(UUID)
        /// A collection thing's sheet, over its collection (from Ask and Search).
        case item(UUID)
        /// Calendar on the week holding this day (Search's "Jump to › This week").
        case week(LocalDay)
        /// A notebook page, from a handwriting match in Search or Ask.
        case page(UUID)
        /// A tracker on Today, from its widget: its sheet, or "Mark as finished?" (`finish`).
        case tracker(UUID, finish: Bool)
        /// One task or event, over whatever page she's on (Quick Add's toast "Open").
        case entry(UUID)
        /// A list in Library › Collections, scrolled to a line when given (from Search and Ask).
        case list(UUID, line: Int?)
        /// A routine on Vision › Habits, its steps open (from Search and Ask).
        case routine(UUID)
    }
    public var opening: Opening?
    /// The place (its raw name, "today") a habit's page was opened from, set beside `opening`, so
    /// the page's back link returns there instead of to Habits (build 14, 5.6). Nil from a list.
    public var openedFrom: String?

    /// Makes her own Claude key's helper from the current settings; set by the app at launch
    /// (MiraServices owns the key). Nil, or a key that is off, means everything stays on device.
    @ObservationIgnored public var cloudMaker: (@MainActor (Preferences) -> (any CloudHelper)?)?

    /// Her Claude key's helper while Settings › AI has it on, else nil.
    public var cloud: (any CloudHelper)? {
        guard preferences.claudeKeyOn else { return nil }
        return cloudMaker?(preferences)
    }

    /// The parse refiner: Claude when her key is on, falling back to the on-device model or the rules.
    public var refiner: any LineRefiner {
        let local = ParsePipeline.bestRefiner()
        return cloud.map { CloudRefiner(cloud: $0, fallback: local) } ?? local
    }

    /// One change Ask Mira made: what, when, and its Undo.
    public struct LoggedAction: Identifiable {
        public let id: UUID
        public let message: String
        /// Why, under it in What Mira did: "You asked".
        public let why: String
        public let at: Date
        public let undo: Undo
        public var undone = false
    }

    /// Changes Ask Mira has made, newest first, each with its Undo. Undone ones stay, marked.
    public private(set) var actionLog: [LoggedAction] = []
    /// Bumped after every change and every Undo. Views that list query results read it,
    /// so they redraw when something is added or removed.
    public private(set) var revision = 0
    /// The Settings page that is open, kept here so a theme change (which redraws the screen) stays on it.
    public var settingsPage = ""

    /// The round initial opens the Settings list itself, never the page last open (build 14,
    /// 5.67: it opened Trash). Search's Trash and other links still open their own page.
    public func openSettingsList() { settingsPage = "" }
    /// A question to put to Ask Mira when it opens, from Search's "Ask Mira" button.
    public var pendingQuestion: String?
    /// Ask Mira opens on its What Mira did list, from Settings › AI privacy (build 13, 3.5).
    public var pendingAskLog = false
    /// Words to search for when Search opens, from Ask's "Search instead".
    public var pendingSearch: String?
    /// Minutes after midnight now. Injected so previews can sit at 2:20 PM on Dec 17.
    public var minuteNow: () -> Int
    /// The Mac window's undo manager, set by RootView (Mac review 10). Each change that shows an
    /// Undo is registered with it too, named by the toast ("Undo Moved to Friday"), so ⌘Z and
    /// Edit › Undo reach it after the toast has gone. The toast's Undo and ⌘Z share one handle,
    /// so a change is never reverted twice. Mira's Undo has no redo, so ⇧⌘Z stays greyed out
    /// after a Mira undo rather than doing anything.
    @ObservationIgnored public weak var undoManager: UndoManager?

    public var today: LocalDay { commands.today() }
    public var queries: Queries { Queries(commands.context, weekStart: preferences.weekStart) }

    /// `defaults`: the sample day passes its own suite, so it never writes into her real settings.
    public init(context: ModelContext, today: @escaping () -> LocalDay = { LocalDay.today() },
                minuteNow: @escaping () -> Int = MiraSession.clockMinute, defaults: UserDefaults = MiraDefaults.shared) {
        self.commands = MiraDomain.Commands(context: context, today: today)
        commands.minuteNow = minuteNow
        self.minuteNow = minuteNow
        self.defaults = defaults
        self.preferences = Preferences.load(defaults)
        preferences.applyPalette()
        Queries.savedWeekStart = preferences.weekStart
    }

    /// Delete everything (settings architect 6): the data, then everything this device kept
    /// about her, and every Undo that pointed at the deleted records (Mira did list, the toast).
    /// Her name and settings go too; she has used Mira, so only the welcome's name step is shown (Q20).
    public func deleteEverything(suites: [UserDefaults]? = nil) {
        commands.deleteEverything()
        MiraDefaults.forgetDevice(suites ?? [defaults, .standard])
        actionLog = []
        undoManager?.removeAllActions()
        toasts.dismiss()
        var fresh = Preferences()
        fresh.finishedOnboarding = true
        fresh.askName = true
        preferences = fresh
        changed()
    }

    /// Runs a change Ask Mira made, shows its Undo, and keeps it in the action log. The toast's
    /// Undo and the log's are one handle: whichever is tapped first marks the row undone, and
    /// the other then does nothing, so a change is never reverted twice. Returns the row's id.
    /// - Parameter toast: false in Ask itself, where the reply and its Undo say it already and a
    ///   toast would sit over the Ask box (build 14, 5.63).
    @discardableResult
    public func performFromAsk(why: String = "You asked", toast: Bool = true,
                               _ command: (MiraDomain.Commands) throws -> Undo) rethrows -> UUID {
        let undo = try command(commands)
        let id = UUID()
        actionLog.insert(LoggedAction(id: id, message: undo.message, why: why, at: Date(), undo: undo), at: 0)
        changed()
        let entry = UndoEntry(Undo(undo.message) { [weak self] in self?.undoLogged(id) })
        if toast { entry.toastID = toasts.show(entry.fromToast(undoManager)) }
        register(entry)
        return id
    }

    /// Undoes one entry in Mira's action log, once.
    public func undoLogged(_ id: UUID) {
        guard let i = actionLog.firstIndex(where: { $0.id == id }), !actionLog[i].undone else { return }
        try? actionLog[i].undo.revert()
        actionLog[i].undone = true
        changed()
    }

    /// True when the logged change has been undone, from the toast or the log.
    public func isUndone(_ id: UUID) -> Bool { actionLog.first { $0.id == id }?.undone ?? false }

    nonisolated public static func clockMinute() -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    /// Runs a command and shows its Undo.
    public func perform(_ command: (MiraDomain.Commands) throws -> Undo) rethrows {
        let undo = try command(commands)
        changed()
        showTracked(undo)
    }

    /// Runs a command with no toast, where the change shows for itself and tapping again undoes it
    /// (a check ticked on iPad, a habit ring, reopening the day). Returns the Undo for callers that
    /// decide later whether to show it.
    @discardableResult
    public func performQuietly(_ command: (MiraDomain.Commands) throws -> Undo) rethrows -> Undo {
        let undo = try command(commands)
        changed()
        return undo
    }

    /// One rule for ticks, the most common change there is: ticking and unticking each show the
    /// shared toast with Undo, like every other change (UX review W2). `leaves` is kept for callers
    /// whose row leaves the screen; the toast is the same either way.
    public func tick(_ entry: Entry, on day: LocalDay? = nil, leaves: Bool = false) {
        let undo = commands.toggleDone(entry, on: day)
        changed()
        showTracked(Undo(Self.tickMessage(entry.title, done: undo.message == "Done"), revert: undo.revert))
    }

    /// "Call the bank · done", "Call the bank · not done".
    public static func tickMessage(_ title: String, done: Bool) -> String {
        "\(title.trimmingCharacters(in: .whitespacesAndNewlines)) · \(done ? "done" : "not done")"
    }

    /// One rule for a habit's circle on every page and every day (build 13, spec 1.10 and 1.6):
    /// a check ticks or unticks, an amount adds its quick step, and each shows the shared toast
    /// with Undo, naming the day when it isn't today ("Read · logged for Mon"). A habit Apple
    /// Health fills takes no tap. Streaks recount from the logs.
    public func tapHabit(_ habit: Habit, on day: LocalDay) {
        let wasMet = queries.isMet(habit, on: day)
        guard let undo = commands.tap(habit, on: day) else { return }
        changed()
        let step = habit.rhythm.quickStep
        let message = HabitTapWords.message(title: habit.title, done: step != nil || !wasMet,
                                            added: step.map { HabitTapWords.added($0, unit: habit.unit) },
                                            day: day, today: today)
        showTracked(Undo(message, revert: undo.revert))
    }

    /// "Log anyway" on a rest day: one log, with the toast and Undo.
    public func logHabitAnyway(_ habit: Habit, on day: LocalDay) {
        let undo = commands.log(habit, on: day, value: habit.rhythm.quickStep)
        changed()
        showTracked(Undo(HabitTapWords.message(title: habit.title, done: true, day: day, today: today), revert: undo.revert))
    }

    /// Shows a toast for an Undo made elsewhere (a parse, say), and keeps views in step.
    /// `open` adds "Open" beside Undo, to go to what was just added.
    public func show(_ undo: Undo, onExpire: (() -> Void)? = nil, open: (() -> Void)? = nil) {
        changed()
        if let open, onExpire == nil {
            let entry = UndoEntry(tracked(undo))
            entry.toastID = toasts.show(entry.fromToast(undoManager), open: open)
            register(entry)
            return
        }
        // A toast that finishes something when it closes (emptying Trash for good) can't be undone
        // after that, so it stays off the ⌘Z stack.
        if onExpire != nil { toasts.show(tracked(undo), onExpire: onExpire) } else { showTracked(undo) }
    }

    public func emptyTrash() {
        show(commands.emptyAllTrash(), onExpire: { [commands] in commands.commitPendingPurge() })
    }

    /// Call after any change made outside `perform`.
    public func changed() { revision += 1 }

    private func tracked(_ undo: Undo) -> Undo {
        Undo(undo.message) { [weak self] in
            try undo.revert()
            self?.changed()
        }
    }

    /// Shows an Undo as a toast and puts the same handle on the window's ⌘Z stack.
    private func showTracked(_ undo: Undo) {
        let entry = UndoEntry(tracked(undo))
        entry.toastID = toasts.show(entry.fromToast(undoManager))
        register(entry)
    }

    private func register(_ entry: UndoEntry) {
        guard let undoManager else { return }
        undoManager.registerUndo(withTarget: entry) { [weak self] entry in
            MainActor.assumeIsolated {
                entry.run()
                // The toast for this change, if it is still up, goes with it.
                if let self, let id = entry.toastID, self.toasts.current?.id == id { self.toasts.withdraw() }
            }
        }
        undoManager.setActionName(entry.undo.message)
    }
}

/// One change's Undo, shared by its toast and the window's undo manager: whichever runs first
/// reverts it, and the other then does nothing.
@MainActor
final class UndoEntry {
    /// Held strongly: the closure holds the commands it reverts with.
    let undo: Undo
    var toastID: UUID?
    private var done = false

    init(_ undo: Undo) { self.undo = undo }

    func run() {
        guard !done else { return }
        done = true
        try? undo.revert()
    }

    /// The toast's Undo: reverts, and takes the change off the ⌘Z stack.
    func fromToast(_ manager: UndoManager?) -> Undo {
        Undo(undo.message) { [self, weak manager] in
            run()
            manager?.removeAllActions(withTarget: self)
        }
    }
}
