import AppIntents
import SwiftData
import MiraCore
import MiraModel
import MiraDomain

// Siri, Shortcuts, Spotlight and widget buttons. Each intent calls the same commands as the app.

struct AddItemIntent: AppIntent {
    static let title: LocalizedStringResource = "Add to Mira"
    static let description = IntentDescription("Adds a task, event or note. Mira reads the words the same way as the notebook.")

    @Parameter(title: "What", requestValueDialog: "What should I add?")
    var text: String

    static var parameterSummary: some ParameterSummary { Summary("Add \(\.$text) to Mira") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let commands = SharedStore.commands
        let engine = AskEngine(queries: Queries(commands.context), today: commands.today(), minute: Self.minuteNow())
        _ = try engine.apply(.add(text: text), with: commands)
        return .result(dialog: "Added.")
    }

    static func minuteNow() -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}

struct OpenTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Today"
    static let openAppWhenRun = true
    func perform() async throws -> some IntentResult { .result() }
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
        let q = Queries(SharedStore.container.mainContext)
        return identifiers.compactMap { id in q.entry(id: id).map { ItemEntity(id: id, title: $0.title) } }
    }

    @MainActor
    func suggestedEntities() async throws -> [ItemEntity] {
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

    @MainActor
    func perform() async throws -> some IntentResult {
        let commands = SharedStore.commands
        if let e = Queries(commands.context).entry(id: item.id), !e.isDone {
            _ = commands.toggleDone(e, on: e.isRepeating ? commands.today() : nil)
        }
        return .result()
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
        Queries(SharedStore.container.mainContext).habits()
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
        let commands = SharedStore.commands
        let today = commands.today()
        guard let h = Queries(commands.context).habits().first(where: { $0.id.uuidString == habit.id }) else {
            return .result(dialog: "I couldn't find that habit.")
        }
        if (h.valuesByDay[today] ?? 0) == 0 { _ = commands.log(h, on: today) }
        return .result(dialog: "Logged \(h.title).")
    }
}

struct MiraShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AddItemIntent(), phrases: ["Add to \(.applicationName)", "Tell \(.applicationName)"],
                    shortTitle: "Add", systemImageName: "plus.circle")
        AppShortcut(intent: LogHabitIntent(), phrases: ["Log \(\.$habit) in \(.applicationName)"],
                    shortTitle: "Log habit", systemImageName: "checkmark.circle")
        AppShortcut(intent: OpenTodayIntent(), phrases: ["Open \(.applicationName) Today"],
                    shortTitle: "Today", systemImageName: "sun.max")
    }
}
