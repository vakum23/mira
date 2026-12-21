import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// Settings › Data › Import from Nebula (Design/nebula-import/importer-spec.md and its mock):
/// read the backup, review where it all goes, file it with "x of N filed", then "All in." with
/// one Undo, which the toast carries too.
struct NebulaImportSheet: View {
    let url: URL
    /// "Choose another file": opens the picker again (a wrong file is never a dead end).
    var chooseAgain: () -> Void = {}
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss

    enum Phase: Equatable { case reading, review, importing, done, failed(String) }
    @State private var phase: Phase = .reading
    @State private var readStage = 0
    @State private var importer: NebulaImporter?
    @State private var counts: [NebulaGroup: Int] = [:]
    @State private var on: Set<NebulaGroup> = Set(NebulaGroup.allCases.filter(\.onByDefault))
    @State private var filed = 0
    @State private var total = 0
    @State private var undo: Undo?
    @State private var backupDate: Date?
    @State private var width: CGFloat = 400

    /// Nebula id → Mira id that older builds kept on this device. Read once, so what they
    /// imported counts as already in; records now carry their Nebula id themselves.
    static let legacyMapKey = "mira.nebulaImportMap"
    /// The most Mira reads in one go.
    nonisolated static let largest = 300 * 1024 * 1024

    private var wide: Bool { width >= 620 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            switch phase {
            case .reading: progress(readStage == 0 ? 0.3 : 0.75, readStage == 0 ? "Finding your areas and goals" : "Matching tasks to projects")
            case .review: review
            case .importing: progress(total == 0 ? 0 : Double(filed) / Double(total), "\(filed) of \(total) filed")
            case .done: summary
            case .failed(let why): failed(why)
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.paper)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        #if os(macOS)
        .frame(minWidth: 760, minHeight: 600)
        #endif
        .interactiveDismissDisabled(phase == .importing)
        .task { await read() }
    }

    // MARK: Header

    @ViewBuilder
    private var header: some View {
        switch phase {
        case .done:
            VStack(alignment: .leading, spacing: 6) {
                Text("All in.").font(MiraTheme.Fonts.serifItalic(46)).foregroundStyle(MiraTheme.ink)
                let inbox = importer?.summary.inbox ?? 0
                Text(inbox == 0 ? "Your Nebula is now in Mira."
                     : "Your Nebula is now in Mira. You have \(inbox) \(inbox == 1 ? "thing" : "things") to sort.")
                    .font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub)
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                Text(phase == .importing ? "Importing" : "From Nebula").font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
                if phase == .review, let backupDate {
                    Text("Backup from \(Self.when(backupDate)). Here's where it all goes.")
                        .font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub)
                } else if phase == .importing {
                    Text("This takes a moment. You can undo it after.").font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub)
                }
            }
        }
    }

    static func when(_ d: Date) -> String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMM d, h:mm a")
        return f.string(from: d)
    }

    private func progress(_ value: Double, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in
                RoundedRectangle(cornerRadius: 4).fill(MiraTheme.paper2)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4).fill(MiraTheme.accent).frame(width: max(8, g.size.width * min(1, value)))
                    }
            }
            .frame(height: 8)
            Text(label).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                .contentTransition(.numericText())
        }
        .animation(MiraTheme.Motion.ease, value: value)
        .accessibilityElement(children: .combine)
    }

    private func failed(_ why: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(why).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button("Choose another file") { dismiss(); chooseAgain() }
                    .buttonStyle(MiraButtonStyle(kind: .dark))
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost))
            }
        }
    }

    // MARK: Review

    /// Groups with something to bring in: an empty one shows nothing (CLAUDE.md copy rule).
    private var mainGroups: [NebulaGroup] { NebulaGroup.allCases.filter { $0.onByDefault && (counts[$0] ?? 0) > 0 } }
    /// Past events sit under Events, so they're not in the "left out" group.
    private var extraGroups: [NebulaGroup] {
        NebulaGroup.allCases.filter { !$0.onByDefault && $0 != .pastEvents && (counts[$0] ?? 0) > 0 }
    }
    private var leftovers: [String] { importer?.inboxLeftovers ?? [] }
    private var chosen: Int { on.reduce(0) { $0 + (counts[$1] ?? 0) } + leftovers.count }

    private var review: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if importer?.everythingAlreadyIn == true {
                    Text("Everything in this backup is already in Mira from your last import.")
                        .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.accentInk)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 12))
                }
                if !mainGroups.isEmpty {
                    if wide {
                        let half = NebulaGroup.firstColumn(mainGroups, pastEvents: (counts[.pastEvents] ?? 0) > 0)
                        HStack(alignment: .top, spacing: 16) {
                            groupCard(Array(mainGroups.prefix(half)))
                            groupCard(Array(mainGroups.dropFirst(half)))
                        }
                    } else {
                        groupCard(mainGroups)
                    }
                }
                if wide {
                    HStack(alignment: .top, spacing: 16) {
                        extras.frame(maxWidth: .infinity, alignment: .topLeading)
                        VStack(alignment: .leading, spacing: 12) { inboxNote; importButtons }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                } else {
                    extras
                    inboxNote
                    importButtons
                }
            }
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder
    private var extras: some View {
        if !extraGroups.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Kicker("Left out unless you want them")
                groupCard(extraGroups)
            }
        }
    }

    @ViewBuilder
    private var inboxNote: some View {
        if !leftovers.isEmpty {
            let n = leftovers.count
            Text("\(n == 1 ? "1 thing goes" : "\(n) things go") to Inbox for you: \(ListFormatter.localizedString(byJoining: leftovers)). Mira has no home for those yet.")
                .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.accentInk)
                .fixedSize(horizontal: false, vertical: true)
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private var importButtons: some View {
        VStack(spacing: 8) {
            Button(chosen == 0 ? "Turn something on to import" : chosen == 1 ? "Import 1 thing" : "Import \(chosen) things") {
                Task { await runImport() }
            }
            .buttonStyle(MiraButtonStyle(kind: .dark))
            .frame(maxWidth: .infinity)
            .disabled(chosen == 0)
            Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).frame(maxWidth: .infinity)
        }
    }

    private func groupCard(_ groups: [NebulaGroup]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(groups.enumerated()), id: \.element) { i, g in
                row(g)
                if i < groups.count - 1 { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            }
        }
        .padding(.horizontal, 14)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16))
        .miraCardShadow()
        .frame(maxWidth: .infinity, alignment: .top)
    }

    @ViewBuilder
    private func row(_ g: NebulaGroup) -> some View {
        let n = counts[g] ?? 0
        ReviewRow(icon: Self.icon(g), title: "\(Self.label(g)) · \(n)", detail: importer.map { Self.subtitle(g, $0) } ?? g.destination,
                  isOn: Binding(get: { on.contains(g) }, set: { v in if v { on.insert(g) } else { on.remove(g) } }))
        // Events that are over: their own switch under Events, off to start.
        if g == .events, let past = counts[.pastEvents], past > 0 {
            ReviewRow(icon: .calendar, title: past == 1 ? "+1 past event" : "+\(past) past events", detail: "Brought in as they were",
                      isOn: Binding(get: { on.contains(.pastEvents) },
                                    set: { v in if v { on.insert(.pastEvents) } else { on.remove(.pastEvents) } }))
                .padding(.leading, 16)
        }
    }

    static func label(_ g: NebulaGroup) -> String {
        switch g {
        case .chats: "Old chats with Nebula"
        default: g.label
        }
    }

    static func icon(_ g: NebulaGroup) -> MiraIcon {
        switch g {
        case .areas, .projects: .spark
        case .openTasks, .doneTasks: .check
        case .events, .pastEvents: .calendar
        case .habits, .routines: .loop
        case .people: .person
        case .lists: .text
        case .collections: .book
        case .trackers: .data
        case .notes: .notebook
        case .chats: .globe
        }
    }

    /// The mock's subtitles carry the numbers that matter, read from the backup.
    static func subtitle(_ g: NebulaGroup, _ i: NebulaImporter) -> String {
        let b = i.backup
        func plural(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? "1 \(one)" : "\(n) \(many)" }
        switch g {
        case .projects:
            let n = (b.milestones ?? []).count
            return n == 0 ? g.destination : "With their \(plural(n, "milestone", "milestones"))"
        case .habits:
            let n = b.habitList.reduce(0) { $0 + ($1.completedDates ?? []).count }
            return n == 0 ? g.destination : "With \(plural(n, "done day", "done days")), so streaks carry over"
        case .routines:
            let n = (b.routineSteps ?? []).count
            return n == 0 ? g.destination : "With their \(plural(n, "step", "steps"))"
        case .notes:
            let n = b.noteList.filter { !($0.drawingData ?? Data()).isEmpty }.count
            return n == 0 ? "Library notes" : "\(n) handwritten go to Notebook"
        case .people: return "With how often to check in"
        case .doneTasks: return "History, for your stats"
        case .chats: return "Mira starts fresh"
        default: return g.destination
        }
    }

    // MARK: Summary

    /// Each row is named for where things landed, with what came.
    private var landed: [(icon: MiraIcon, place: String, what: String)] {
        guard let s = importer?.summary else { return [] }
        func n(_ g: NebulaGroup) -> Int { s.filed[g] ?? 0 }
        func plural(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? "1 \(one)" : "\(n) \(many)" }
        var out: [(MiraIcon, String, String)] = []
        if n(.areas) > 0 { out.append((.spark, "Vision", plural(n(.areas), "area", "areas"))) }
        if n(.projects) > 0 {
            out.append((.spark, "Projects", plural(n(.projects), "project", "projects")
                        + (s.milestones > 0 ? ", " + plural(s.milestones, "milestone", "milestones") : "")))
        }
        let tasks = n(.openTasks) + n(.doneTasks)
        if tasks > 0 { out.append((.check, "Tasks", plural(tasks, "task", "tasks") + (n(.doneTasks) > 0 ? ", \(n(.doneTasks)) of them done" : ""))) }
        let events = n(.events) + n(.pastEvents)
        if events > 0 { out.append((.calendar, "Calendar", plural(events, "event", "events"))) }
        if n(.habits) + n(.routines) > 0 {
            var parts: [String] = []
            if n(.habits) > 0 { parts.append(plural(n(.habits), "habit", "habits") + (s.habitDays > 0 ? " with \(plural(s.habitDays, "done day", "done days"))" : "")) }
            if n(.routines) > 0 { parts.append(plural(n(.routines), "routine", "routines")) }
            out.append((.loop, "Habits", parts.joined(separator: ", ")))
        }
        if n(.people) > 0 { out.append((.person, "People", plural(n(.people), "person", "people"))) }
        if n(.lists) > 0 { out.append((.text, "Lists", plural(n(.lists), "list", "lists"))) }
        if n(.collections) > 0 { out.append((.book, "Collections", plural(n(.collections), "list or book", "lists and books"))) }
        if n(.trackers) > 0 { out.append((.data, "Trackers", plural(n(.trackers), "tracker", "trackers") + (s.trackerLogs > 0 ? ", " + plural(s.trackerLogs, "log", "logs") : ""))) }
        if n(.notes) > 0 {
            out.append((.notebook, "Notebook and notes", plural(n(.notes), "note", "notes") + (s.handwritten > 0 ? ", \(s.handwritten) handwritten" : "")))
        }
        if n(.chats) > 0 { out.append((.globe, "Library notes", plural(n(.chats), "old chat", "old chats"))) }
        return out
    }

    private var summary: some View {
        let s = importer?.summary ?? .init()
        let rows = landed
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !rows.isEmpty {
                    let card = { (part: ArraySlice<(icon: MiraIcon, place: String, what: String)>) in
                        VStack(spacing: 0) {
                            ForEach(Array(part.enumerated()), id: \.offset) { i, r in
                                landedRow(r.icon, r.place, r.what)
                                if i < part.count - 1 { Rectangle().fill(MiraTheme.line).frame(height: 1) }
                            }
                        }
                        .padding(.horizontal, 14)
                        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16))
                        .miraCardShadow()
                        .frame(maxWidth: .infinity, alignment: .top)
                    }
                    if wide {
                        let half = (rows.count + 1) / 2
                        HStack(alignment: .top, spacing: 16) { card(rows.prefix(half)); card(rows.dropFirst(half)) }
                    } else {
                        card(rows[...])
                    }
                }
                if s.inbox > 0, let leftovers = importer?.backup.inboxCards.map(NebulaBackup.inboxTitle) {
                    landedRow(.inbox, "Inbox · \(s.inbox)", ListFormatter.localizedString(byJoining: leftovers))
                        .padding(.horizontal, 14)
                        .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 16))
                }
                VStack(spacing: 8) {
                    if s.inbox > 0 {
                        Button(s.inbox == 1 ? "Sort the 1 in Inbox" : "Sort the \(s.inbox) in Inbox") {
                            dismiss()
                            Place.open(.inbox)
                        }
                        .buttonStyle(MiraButtonStyle(kind: .dark)).frame(maxWidth: .infinity)
                    } else {
                        Button("Done") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .dark)).frame(maxWidth: .infinity)
                    }
                    if undo != nil, s.total > 0 {
                        Button("Undo the import", action: undoImport)
                            .buttonStyle(MiraButtonStyle(kind: .ghost)).frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.bottom, 8)
        }
    }

    private func landedRow(_ icon: MiraIcon, _ place: String, _ what: String) -> some View {
        HStack(spacing: 12) {
            IconTile(icon: icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(place).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                Text(what).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
    }

    // MARK: Work

    private func read() async {
        guard phase == .reading else { return }
        let url = url
        // The file is read and decoded off the main thread, so a large backup never freezes the sheet.
        let result: Result<(NebulaBackup, Date?), ReadFailure> = await Task.detached(priority: .userInitiated) {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            if let size = values?.fileSize, size > Self.largest { return .failure(.tooBig) }
            guard let data = try? Data(contentsOf: url) else { return .failure(.unreadable) }
            guard let backup = try? NebulaBackup.read(data) else { return .failure(.notNebula) }
            return .success((backup, values?.contentModificationDate))
        }.value
        switch result {
        case .failure(let why):
            withAnimation(MiraTheme.Motion.spring) { phase = .failed(why.words) }
        case .success(let (backup, date)):
            withAnimation { readStage = 1 }
            backupDate = date
            let legacy = (UserDefaults.standard.dictionary(forKey: Self.legacyMapKey) as? [String: String]) ?? [:]
            let importer = NebulaImporter(backup: backup, commands: session.commands, today: session.today, legacyMap: legacy)
            counts = importer.counts()
            self.importer = importer
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(MiraTheme.Motion.spring) { phase = .review }
        }
    }

    enum ReadFailure: Error {
        case tooBig, unreadable, notNebula
        var words: String {
            switch self {
            case .tooBig: "That file is too big for Mira to read. In Nebula, make a new backup and pick the .json file it saves."
            case .unreadable: "Mira couldn't open that file. Try choosing it again."
            case .notNebula: "That isn't a Nebula backup. In Nebula, make a backup in Settings and pick the .json file it saves."
            }
        }
    }

    private func runImport() async {
        guard let importer else { return }
        let steps = importer.steps(for: on)
        total = chosen
        filed = 0
        withAnimation(MiraTheme.Motion.spring) { phase = .importing }
        // A few at a time, so the bar moves and the app stays responsive.
        for (i, step) in steps.enumerated() {
            step.run()
            if i % 25 == 24 {
                filed = min(total, importer.summary.total)
                await Task.yield()
            }
        }
        do {
            let once = RevertOnce(try importer.finish())
            filed = importer.summary.total
            // Kept so "Remove what came from Nebula" can tell these from her own (Q22).
            session.preferences.nebulaMade = (session.preferences.nebulaMade ?? []) + importer.madeIDs
            let undo = Undo(once.message) { try once.revert() }
            self.undo = undo
            // The toast carries the Undo too, so closing the sheet never loses it. Both share one
            // revert, so taking it back twice does nothing the second time.
            session.show(undo)
        } catch {
            withAnimation(MiraTheme.Motion.spring) {
                phase = .failed("Mira couldn't save the import, so nothing changed. Try again.")
            }
            return
        }
        try? await Task.sleep(for: .milliseconds(300))
        withAnimation(MiraTheme.Motion.spring) { phase = .done }
        // Covers for the things that came without one, as adding them by hand does.
        let catalogues = Catalogues()
        Task {
            if await importer.fetchCovers({ job in
                await catalogues.lookUp(job.title, in: job.source, type: job.type).matches.first?.coverRef
            }) > 0 { session.changed() }
        }
    }

    private func undoImport() {
        guard let undo else { return }
        do {
            try undo.revert()
            session.changed()
            session.toasts.show(message: "Import undone. Mira is back to how it was.")
            self.undo = nil
            dismiss()
        } catch {
            session.toasts.show(message: "Mira couldn't undo the import. Try again.")
        }
    }
}

/// One import, taken back at most once, from the toast or the summary's button.
@MainActor
private final class RevertOnce {
    private let undo: Undo
    private var done = false
    init(_ undo: Undo) { self.undo = undo }
    var message: String { undo.message }
    func revert() throws {
        guard !done else { return }
        try undo.revert()
        done = true
    }
}

/// A review row: an icon tile, a serif title and a small line, and the shared switch.
private struct ReviewRow: View {
    let icon: MiraIcon
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            IconTile(icon: icon)
            SwitchRow(title: title, detail: detail, isOn: $isOn)
        }
    }
}

private struct IconTile: View {
    let icon: MiraIcon
    var body: some View {
        LineIcon(icon, size: 16)
            .foregroundStyle(MiraTheme.ink)
            .frame(width: 34, height: 34)
            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 10))
            .accessibilityHidden(true)
    }
}
