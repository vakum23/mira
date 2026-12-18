import SwiftUI
import UniformTypeIdentifiers
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// Settings: a list of sections, each opening its own page.
public struct SettingsView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var page: SettingsPage?

    enum SettingsPage: String, CaseIterable, Identifiable {
        case appearance = "Appearance"
        case rituals = "Day and rituals"
        case notebook = "Notebook"
        case notifications = "Nudges"
        case connections = "Connections"
        case ask = "Ask Mira"
        case data = "Data and Trash"
        var id: String { rawValue }
    }

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let page {
                    Button { self.page = nil } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold))
                            Text("Settings").font(MiraTheme.Fonts.callout)
                        }
                        .foregroundStyle(MiraTheme.sub)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    Text(page.rawValue).font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
                    switch page {
                    case .appearance: AppearanceSettings()
                    case .rituals: RitualSettings()
                    case .notebook: NotebookSettings()
                    case .notifications: NudgeSettingsPage()
                    case .connections: ConnectionSettings()
                    case .ask: AskSettings()
                    case .data: DataSettings()
                    }
                } else {
                    Text("Settings").font(MiraTheme.Fonts.display).foregroundStyle(MiraTheme.ink)
                    Card {
                        ForEach(SettingsPage.allCases) { p in
                            Button { page = p } label: {
                                HStack {
                                    Text(p.rawValue).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(MiraTheme.faint)
                                }
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if p != SettingsPage.allCases.last { Divider().overlay(MiraTheme.line) }
                        }
                    }
                }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, sizeClass == .compact ? 16 : 28)
            .padding(.vertical, 20)
        }
        .background(MiraTheme.paper)
    }
}

/// A labelled row of chips for one choice.
struct ChoiceRow<T: Hashable>: View {
    let title: String
    let options: [(T, String)]
    @Binding var selection: T

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldLabel(title)
            FlowLayout(spacing: 6) {
                ForEach(options, id: \.0) { value, label in
                    ChipButton(label, isOn: selection == value) { selection = value }
                }
            }
        }
    }
}

/// An on/off row drawn with Mira's check, since sheets and settings use no system toggles' look.
struct SwitchRow: View {
    let title: String
    var detail: String?
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                    if let detail { Text(detail).font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub) }
                }
                Spacer()
                Capsule()
                    .fill(isOn ? MiraTheme.accent : MiraTheme.chip)
                    .frame(width: 44, height: 26)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        Circle().fill(MiraTheme.card).frame(width: 22, height: 22).padding(2)
                    }
                    .animation(MiraTheme.Motion.spring, value: isOn)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }
}

extension MiraSession {
    /// A binding into the preferences, for settings rows.
    func pref<T>(_ key: WritableKeyPath<Preferences, T>) -> Binding<T> {
        Binding(get: { self.preferences[keyPath: key] }, set: { self.preferences[keyPath: key] = $0 })
    }
}

// MARK: - Pages

struct AppearanceSettings: View {
    @Environment(MiraSession.self) private var session
    var body: some View {
        Card {
            ChoiceRow(title: "Appearance", options: [(.auto, "Auto"), (.light, "Light"), (.dark, "Dark")],
                      selection: session.pref(\.appearance))
            ChoiceRow(title: "Week starts on", options: [(Weekday.monday, "Monday"), (.sunday, "Sunday"), (.saturday, "Saturday")],
                      selection: session.pref(\.weekStart))
        }
    }
}

struct RitualSettings: View {
    @Environment(MiraSession.self) private var session
    var body: some View {
        Card {
            SwitchRow(title: "Start the day", detail: "A morning card to set an intention", isOn: session.pref(\.startRitual))
            SwitchRow(title: "Close out the night", detail: "Open tasks move to tomorrow", isOn: session.pref(\.closeRitual))
            FieldLabel("Close-out card shows from")
            TimePicker(minute: Binding(get: { session.preferences.closeFrom }, set: { session.preferences.closeFrom = $0 ?? 17 * 60 }),
                       noneLabel: nil)
        }
    }
}

struct NotebookSettings: View {
    @Environment(MiraSession.self) private var session
    var body: some View {
        Card {
            ChoiceRow(title: "Paper", options: [(.dot, "Dots"), (.lined, "Lines"), (.plain, "Plain")], selection: session.pref(\.paper))
            ChoiceRow(title: "I write with my", options: [(.right, "Right hand"), (.left, "Left hand")], selection: session.pref(\.handedness))
            SwitchRow(title: "Mira's pencil marks", detail: "Notes beside lines after Parse", isOn: session.pref(\.showMarks))
        }
    }
}

struct NudgeSettingsPage: View {
    @Environment(Connections.self) private var connections: Connections?
    @State private var settings = NudgePreferences.load()
    @State private var asked = false

    var body: some View {
        Card {
            Text("Mira nudges you before timed items, when a project falls behind, and about things waiting in Anytime.")
                .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            Button(asked ? "Asked" : "Allow nudges") {
                Task { _ = await connections?.nudges?.scheduler.requestAccess(); asked = true }
            }
            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            .disabled(asked)
            SwitchRow(title: "Reminders", detail: "Before timed tasks and events", isOn: kind(.reminder))
            SwitchRow(title: "Pacing", detail: "When a project with a deadline falls behind", isOn: kind(.pacing))
            SwitchRow(title: "Resurfacing", detail: "Old things in Anytime", isOn: kind(.resurfacing))
            FieldLabel("Quiet from")
            TimePicker(minute: Binding(get: { settings.quietStart }, set: { settings.quietStart = $0 ?? 22 * 60 }), noneLabel: nil)
            FieldLabel("Quiet until")
            TimePicker(minute: Binding(get: { settings.quietEnd }, set: { settings.quietEnd = $0 ?? 7 * 60 }), noneLabel: nil)
            FieldLabel("Most nudges in a day")
            Stepper3(value: $settings.dailyMaximum, range: 1...20, label: { "\($0) a day" })
        }
        .onChange(of: settings) { _, new in
            if let nudges = connections?.nudges { nudges.settings = new } else { NudgePreferences.save(new) }
        }
    }

    private func kind(_ k: NudgeKind) -> Binding<Bool> {
        Binding(get: { settings.enabled.contains(k) }, set: { on in
            if on { settings.enabled.insert(k) } else { settings.enabled.remove(k) }
        })
    }
}

struct ConnectionSettings: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?

    var body: some View {
        let _ = session.revision
        let _ = connections?.revision
        let hidden = session.queries.hiddenCalendarIDs()
        Card {
            CardHeader("Calendars")
            if let connections, connections.calendar.hasAccess {
                ForEach(connections.calendar.calendars()) { cal in
                    SwitchRow(title: cal.title, isOn: Binding(get: { !hidden.contains(cal.id) }, set: { on in
                        session.perform { $0.setHidden(!on, calendarID: cal.id, title: cal.title) }
                    }))
                }
            } else {
                Text("Show your calendar events beside your plans. Mira never copies them.")
                    .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                Button("Connect calendars") { Task { await connections?.connectCalendar() } }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            }
        }
        Card {
            CardHeader("Health")
            Text("Steps, sleep and mindful minutes for your trackers. Read only, never stored.")
                .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            Button("Connect Health") { Task { await connections?.connectHealth() } }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        Card {
            CardHeader("Book covers")
            Text("Covers and book search come from Open Library. Only your search words are sent.")
                .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
        }
    }
}

struct AskSettings: View {
    @Environment(MiraSession.self) private var session
    var body: some View {
        Card {
            ChoiceRow(title: "How much Mira speaks up", options: [(.quiet, "Quiet"), (.gentle, "Gentle"), (.chatty, "Chatty")],
                      selection: session.pref(\.proactivity))
            Text("Ask Mira answers from your own data on this device. The on-device model only rewords answers.")
                .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            SwitchRow(title: "Ask can read notes", isOn: session.pref(\.askReadsNotes))
            SwitchRow(title: "Ask can read people", isOn: session.pref(\.askReadsPeople))
        }
    }
}

struct DataSettings: View {
    @Environment(MiraSession.self) private var session
    @State private var importing = false
    @State private var exportURL: URL?
    @State private var confirmText = ""
    @State private var showDelete = false

    var body: some View {
        let _ = session.revision
        let trash = session.queries.trash()
        Card {
            CardHeader("Export")
            Text("A readable copy of everything, as a JSON file.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            if let exportURL {
                ShareLink(item: exportURL) { Text("Share the file") }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            } else {
                Button("Make the file", action: makeExport).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            }
        }
        Card {
            CardHeader("Import")
            Text("A text or CSV file, one thing per line, such as an export from Nebula. Lines wait in Inbox for you to sort.")
                .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            Button("Choose a file") { importing = true }.buttonStyle(MiraButtonStyle(kind: .dark, small: true))
        }
        Card {
            CardHeader("Trash", detail: trash.isEmpty ? nil : "\(trash.count)")
            if trash.isEmpty {
                Text("Trash is empty.").font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            }
            ForEach(trash) { e in
                HStack {
                    Text(e.title).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                    Spacer()
                    Button("Restore") { session.perform { $0.restore(e) } }.buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            }
            if !trash.isEmpty {
                Button("Empty Trash") { session.emptyTrash() }.buttonStyle(MiraButtonStyle(kind: .danger, small: true))
            }
        }
        #if DEBUG
        SampleDayCard()
        #endif
        Card {
            CardHeader("Delete everything")
            Text("Removes all your data from this device and iCloud. This can't be undone.")
                .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
            Button("Delete everything…") { showDelete = true }.buttonStyle(MiraButtonStyle(kind: .danger, small: true))
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .commaSeparatedText, .text]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { return }
            let (_, undo) = session.commands.importLines(text)
            session.show(undo)
        }
        .sheet(isPresented: $showDelete) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Delete everything?").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                Text("Type delete to confirm.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
                PlainField(placeholder: "delete", text: $confirmText)
                HStack {
                    Button("Cancel") { showDelete = false }.buttonStyle(MiraButtonStyle(kind: .ghost)).keyboardShortcut(.cancelAction)
                    Spacer()
                    Button("Delete everything") {
                        session.commands.deleteEverything()
                        session.changed()
                        showDelete = false
                    }
                    .buttonStyle(MiraButtonStyle(kind: .danger))
                    .disabled(confirmText.lowercased() != "delete")
                }
            }
            .padding(24)
            .background(MiraTheme.paper)
            .presentationDetents([.height(260)])
        }
    }

    private func makeExport() {
        let export = session.queries.export(today: session.today)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(export) else { return }
        let url = FileManager.default.temporaryDirectory.appending(path: "Mira export \(session.today.iso).json")
        try? data.write(to: url)
        exportURL = url
    }
}

#if DEBUG
/// Test builds only: open on the prototype's sample day (Thu Dec 17), or see the welcome again.
struct SampleDayCard: View {
    @Environment(MiraSession.self) private var session
    @State private var on = UserDefaults.standard.bool(forKey: "MiraPreviewWorld")
    @State private var changed = false

    var body: some View {
        Card {
            CardHeader("Testing")
            SwitchRow(title: "Sample day", detail: "Open on Thursday, Dec 17 with sample tasks, projects and habits. Your own planner is kept as it is.",
                      isOn: Binding(get: { on }, set: { value in
                          on = value
                          changed = true
                          UserDefaults.standard.set(value, forKey: "MiraPreviewWorld")
                          UserDefaults.standard.set(value, forKey: "MiraKeepSampleDay")
                      }))
            if changed {
                Text("Close Mira and open it again to switch.")
                    .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.accentInk)
            }
            Button("Show the welcome again") {
                session.preferences.finishedOnboarding = false
            }
            .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
        }
    }
}
#endif
