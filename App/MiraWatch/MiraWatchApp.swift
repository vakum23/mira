import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain

/// Mira on the Watch: Now and next, Tasks, Habits and Capture. It syncs the same store
/// through iCloud on its own, so there is no phone link to keep up.
@main
struct MiraWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            TabView {
                NowNextView()
                TasksView()
                HabitsView()
                CaptureView()
            }
            .tabViewStyle(.verticalPage)
            .environment(model)
        }
    }
}

/// The Watch's window onto the store.
@MainActor
@Observable
final class WatchModel {
    let commands = SharedStore.commands
    private(set) var revision = 0
    var queries: Queries { Queries(commands.context) }
    var today: LocalDay { commands.today() }

    var minuteNow: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    func run(_ change: (Commands) -> Undo) {
        _ = change(commands)
        revision += 1
    }

    func refresh() { revision += 1 }
}

enum WatchInk {
    static let accent = Color(red: 0.89, green: 0.48, blue: 0.29)
    static let sub = Color.secondary
}

struct NowNextView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let _ = model.revision
        let minute = model.minuteNow
        let timed = model.queries.items(on: model.today)
            .filter { $0.startMinute != nil && !$0.isDone && $0.status == .open }
            .sorted { $0.startMinute! < $1.startMinute! }
        let now = timed.first { $0.startMinute! <= minute && $0.startMinute! + ($0.durationMinutes ?? 60) > minute }
        let next = timed.first { $0.startMinute! > minute }
        VStack(alignment: .leading, spacing: 8) {
            Text("Now").font(.caption2).foregroundStyle(WatchInk.sub)
            Text(now?.title ?? "Free").font(.headline)
            Text("Next").font(.caption2).foregroundStyle(WatchInk.sub).padding(.top, 6)
            if let next {
                Text(next.title).font(.body)
                Text(Labels.time(minute: next.startMinute!)).font(.caption).foregroundStyle(WatchInk.accent)
            } else {
                Text("Nothing else timed").font(.body).foregroundStyle(WatchInk.sub)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { model.refresh() }
    }
}

struct TasksView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let _ = model.revision
        let tasks = model.queries.items(on: model.today).filter { $0.kind == .task && $0.status != .letGo }
        List {
            Section("Today \(tasks.filter(\.isDone).count) of \(tasks.count)") {
                if tasks.isEmpty { Text("Nothing today").foregroundStyle(WatchInk.sub) }
                ForEach(tasks) { item in
                    Button {
                        model.run { $0.toggleDone(item.entry, on: item.day) }
                    } label: {
                        HStack {
                            Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(item.isDone ? WatchInk.accent : WatchInk.sub)
                            Text(item.title).strikethrough(item.isDone)
                        }
                    }
                }
            }
        }
    }
}

struct HabitsView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let _ = model.revision
        let today = model.today
        let habits = model.queries.habits().filter { !$0.isPaused }
        let done = habits.filter { ($0.valuesByDay[today] ?? 0) > 0 }.count
        List {
            Section("Habits \(done) of \(habits.count)") {
                ForEach(habits) { h in
                    let isDone = (h.valuesByDay[today] ?? 0) > 0
                    Button {
                        if h.source == .manual { model.run { $0.log(h, on: today) } }
                    } label: {
                        HStack {
                            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isDone ? WatchInk.accent : WatchInk.sub)
                            Text(h.title)
                        }
                    }
                }
            }
        }
    }
}

/// Say or scribble a line; it waits in Inbox to be sorted on the phone.
struct CaptureView: View {
    @Environment(WatchModel.self) private var model
    @State private var text = ""
    @State private var saved = false

    var body: some View {
        VStack(spacing: 10) {
            Text("Capture").font(.headline)
            TextField("Say it", text: $text)
                .onSubmit(save)
            if saved { Text("In your Inbox").font(.caption).foregroundStyle(WatchInk.accent) }
        }
    }

    private func save() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, (try? model.commands.add(EntryDraft(title: t, state: .inbox))) != nil else { return }
        text = ""
        saved = true
        model.refresh()
    }
}
