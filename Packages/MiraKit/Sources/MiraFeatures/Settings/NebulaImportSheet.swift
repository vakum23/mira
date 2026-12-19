import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Settings › Data › Import from Nebula (Design/nebula-import/importer-spec.md): read the backup,
/// review what goes where, file it with "x of N filed", then "All in." with one Undo.
struct NebulaImportSheet: View {
    let url: URL
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass

    enum Phase { case reading, review, importing, done, failed }
    @State private var phase: Phase = .reading
    @State private var readProgress: Double = 0
    @State private var importer: NebulaImporter?
    @State private var counts: [NebulaGroup: Int] = [:]
    @State private var on: Set<NebulaGroup> = Set(NebulaGroup.allCases.filter(\.onByDefault))
    @State private var filed = 0
    @State private var total = 0
    @State private var undo: Undo?

    /// Nebula id → Mira id from earlier imports, kept on this device so a second import makes no doubles.
    static let mapKey = "mira.nebulaImportMap"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(title).font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                Spacer()
                if phase != .importing {
                    Button(phase == .done ? "Done" : "Cancel") { dismiss() }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            }
            switch phase {
            case .reading: progress(readProgress, "Reading your backup…")
            case .review: review
            case .importing: progress(total == 0 ? 0 : Double(filed) / Double(total), "\(filed) of \(total) filed")
            case .done: summary
            case .failed:
                Text("Mira couldn't read that file. In Nebula, make a backup in Settings and pick the .json file it saves.")
                    .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            }
            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.paper)
        .interactiveDismissDisabled(phase == .importing)
        .task { await read() }
    }

    private var title: String {
        switch phase {
        case .reading, .failed: "Import from Nebula"
        case .review: "Here's what's coming over"
        case .importing: "Filing it all"
        case .done: "All in."
        }
    }

    private func progress(_ value: Double, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in
                Capsule().fill(MiraTheme.line)
                    .overlay(alignment: .leading) {
                        Capsule().fill(MiraTheme.accent).frame(width: max(8, g.size.width * min(1, value)))
                    }
            }
            .frame(height: 6)
            Text(label).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
                .contentTransition(.numericText())
        }
        .animation(MiraTheme.Motion.ease, value: value)
        .accessibilityElement(children: .combine)
    }

    // MARK: Review

    private var mainGroups: [NebulaGroup] { NebulaGroup.allCases.filter(\.onByDefault) }
    /// Past events sit under Events, so they're not in the "left out" group.
    private var extraGroups: [NebulaGroup] { NebulaGroup.allCases.filter { !$0.onByDefault && $0 != .pastEvents } }
    private var leftovers: [String] { on.contains(.trackers) ? importer?.inboxLeftovers ?? [] : [] }
    private var chosen: Int { on.reduce(0) { $0 + (counts[$1] ?? 0) } + leftovers.count }

    private var review: some View {
        let wide = sizeClass == .regular
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Everything files straight into its place. Inbox only gets what Mira has no home for yet.")
                    .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                if wide {
                    HStack(alignment: .top, spacing: 18) {
                        VStack(spacing: 0) { ForEach(mainGroups.prefix(5), id: \.self, content: row) }
                        VStack(spacing: 0) { ForEach(mainGroups.dropFirst(5), id: \.self, content: row) }
                    }
                } else {
                    VStack(spacing: 0) { ForEach(mainGroups, id: \.self, content: row) }
                }
                HStack(alignment: .bottom, spacing: 18) {
                    VStack(alignment: .leading, spacing: 0) {
                        Kicker("Left out unless you want them")
                        ForEach(extraGroups, id: \.self, content: row)
                        if !leftovers.isEmpty {
                            Kicker("Waits in Inbox").padding(.top, 12)
                            ForEach(leftovers, id: \.self) { name in
                                Text(name).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink).padding(.vertical, 3)
                            }
                        }
                    }
                    if wide { importButton.frame(maxWidth: 260) }
                }
                if !wide { importButton }
            }
        }
    }

    @ViewBuilder
    private func row(_ g: NebulaGroup) -> some View {
        let n = counts[g] ?? 0
        SwitchRow(title: "\(g.label) · \(n)", detail: g.destination, isOn: Binding(
            get: { on.contains(g) && n > 0 },
            set: { v in if v { on.insert(g) } else { on.remove(g) } }))
            .disabled(n == 0)
            .opacity(n == 0 ? 0.5 : 1)
        // Events that are over: their own switch under Events, off to start.
        if g == .events, let past = counts[.pastEvents], past > 0 {
            SwitchRow(title: past == 1 ? "+1 past event" : "+\(past) past events", detail: "Brought in as they were",
                      isOn: Binding(get: { on.contains(.pastEvents) },
                                    set: { v in if v { on.insert(.pastEvents) } else { on.remove(.pastEvents) } }))
                .padding(.leading, 16)
        }
    }

    private var importButton: some View {
        Button(chosen == 1 ? "Import 1 thing" : "Import \(chosen) things") { Task { await runImport() } }
            .buttonStyle(MiraButtonStyle(kind: .dark))
            .frame(maxWidth: .infinity, alignment: .leading)
            .disabled(chosen == 0)
    }

    // MARK: Summary

    private var summary: some View {
        let s = importer?.summary ?? .init()
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(NebulaGroup.allCases.filter { (s.filed[$0] ?? 0) > 0 }, id: \.self) { g in
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(g.label).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                            Text(g.destination).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                        }
                        Spacer()
                        Text("\(s.filed[g] ?? 0)").font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink)
                    }
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
                }
                if s.total == 0 {
                    Text("Everything in this backup is already in Mira.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
                }
                HStack(spacing: 10) {
                    if s.inbox > 0 {
                        Button(s.inbox == 1 ? "Sort the 1 in Inbox" : "Sort the \(s.inbox) in Inbox") {
                            dismiss()
                            Place.open(.inbox)
                        }
                        .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    }
                    if let undo, s.total > 0 {
                        Button("Undo the import") {
                            try? undo.revert()
                            session.changed()
                            session.toasts.show(message: "Import undone")
                            self.undo = nil
                            dismiss()
                        }
                        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    }
                }
                .padding(.top, 16)
            }
        }
    }

    // MARK: Work

    private func read() async {
        guard phase == .reading else { return }
        withAnimation { readProgress = 0.3 }
        let access = url.startAccessingSecurityScopedResource()
        let data = try? Data(contentsOf: url)
        if access { url.stopAccessingSecurityScopedResource() }
        withAnimation { readProgress = 0.7 }
        guard let data, let backup = try? await Task.detached(priority: .userInitiated, operation: { try NebulaBackup.read(data) }).value else {
            phase = .failed
            return
        }
        let map = (UserDefaults.standard.dictionary(forKey: Self.mapKey) as? [String: String]) ?? [:]
        let importer = NebulaImporter(backup: backup, commands: session.commands, today: session.today, map: map)
        counts = importer.counts()
        self.importer = importer
        withAnimation { readProgress = 1 }
        try? await Task.sleep(for: .milliseconds(250))
        withAnimation(MiraTheme.Motion.spring) { phase = .review }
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
            if i % 40 == 39 {
                filed = min(total, importer.summary.total)
                await Task.yield()
            }
        }
        let undo = importer.finish()
        filed = total
        UserDefaults.standard.set(importer.map, forKey: Self.mapKey)
        self.undo = undo
        session.changed()
        try? await Task.sleep(for: .milliseconds(300))
        withAnimation(MiraTheme.Motion.spring) { phase = .done }
    }
}
