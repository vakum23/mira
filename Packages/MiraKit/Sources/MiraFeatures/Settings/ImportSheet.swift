import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign

/// Settings › Data › Import from Nebula and Import a Mira file (Design/nebula-import/importer-spec.md
/// and its mock): read the file, review where it all goes, file it with "x of N filed", then
/// "All in." with one Undo, which the toast carries too. Nothing changes until Import is tapped.
struct ImportSheet: View {
    let kind: ImportJob.Kind
    let url: URL
    /// "Choose another file": opens the picker again (a wrong file is never a dead end).
    var chooseAgain: () -> Void = {}
    @Environment(MiraSession.self) private var session
    @Environment(\.dismiss) private var dismiss

    enum Phase: Equatable { case reading, review, importing, done, failed(String) }
    @State private var phase: Phase = .reading
    @State private var readStage = 0
    @State private var job: ImportJob?
    @State private var on: Set<String> = []
    @State private var filed = 0
    @State private var total = 0
    @State private var undo: Undo?
    @State private var width: CGFloat = 400

    private var wide: Bool { width >= 620 }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            switch phase {
            case .reading:
                progress(readStage == 0 ? 0.3 : 0.75, readStage == 0 ? (kind == .nebula ? "Finding your areas and goals" : "Reading the file")
                         : kind == .nebula ? "Matching tasks to projects" : "Matching it to what's in Mira")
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
                let allIn = job?.allIn ?? ""
                let inbox = job?.inbox().count ?? 0
                Text(inbox == 0 ? allIn : "\(allIn) You have \(inbox) \(inbox == 1 ? "thing" : "things") to sort.")
                    .font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub)
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                Text(phase == .importing ? "Importing" : job?.title ?? (kind == .nebula ? "From Nebula" : "From a Mira file")).font(MiraTheme.Fonts.sheetTitle).foregroundStyle(MiraTheme.ink)
                if phase == .review, let made = job?.madeAt {
                    Text("Backup from \(Self.when(made)). Here's where it all goes.")
                        .font(MiraTheme.Fonts.inter(14)).foregroundStyle(MiraTheme.sub)
                } else if phase == .review {
                    Text("Here's where it all goes.")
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

    private var rows: [ImportJob.Row] { job?.rows ?? [] }
    /// Groups with something to bring in: an empty one shows nothing (CLAUDE.md copy rule).
    private var mainRows: [ImportJob.Row] { rows.filter { $0.onByDefault && $0.under == nil && $0.count > 0 } }
    /// The rows shown under another, by the row they sit under.
    private func nested(_ id: String) -> [ImportJob.Row] { rows.filter { $0.under == id && $0.count > 0 } }
    /// Left out unless she turns them on.
    private var extraRows: [ImportJob.Row] { rows.filter { !$0.onByDefault && $0.under == nil && $0.count > 0 } }
    private var leftovers: [String] { job?.always ?? [] }
    private var chosen: Int { rows.filter { on.contains($0.id) }.reduce(0) { $0 + $1.count } + leftovers.count + repairs }
    private var repairs: Int { job?.repairs ?? 0 }

    private var review: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let already = job?.alreadyIn {
                    Text(already)
                        .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.accentInk)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 12))
                }
                if repairs > 0 && job?.alreadyIn == nil {
                    // Tasks from the last import, back in the order Nebula had them (F: jumbled milestones).
                    Text("It also puts \(ImportJob.plural(repairs, "task", "tasks")) from your last import back in Nebula’s order.")
                        .font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.accentInk)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 12))
                }
                if !mainRows.isEmpty {
                    if wide {
                        let half = ImportColumns.first(mainRows.map { 1 + nested($0.id).count })
                        HStack(alignment: .top, spacing: 16) {
                            groupCard(Array(mainRows.prefix(half)))
                            groupCard(Array(mainRows.dropFirst(half)))
                        }
                    } else {
                        groupCard(mainRows)
                    }
                }
                if wide {
                    HStack(alignment: .top, spacing: 16) {
                        extras.frame(maxWidth: .infinity, alignment: .topLeading)
                        VStack(alignment: .leading, spacing: 12) { inboxNote; notices; importButtons }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                    }
                } else {
                    extras
                    inboxNote
                    notices
                    importButtons
                }
            }
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder
    private var extras: some View {
        if !extraRows.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Kicker("Left out unless you want them")
                groupCard(extraRows)
            }
        }
    }

    /// What didn't come through, and why, so nothing is left out silently.
    @ViewBuilder
    private var notices: some View {
        ForEach(job?.heads ?? []) { h in NoticeCard(heads: h) }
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
            Button(chosen == 0 ? "Turn something on to import"
                   : chosen == repairs ? (job?.repairWords ?? "")
                   : chosen == 1 ? "Import 1 thing" : "Import \(chosen) things") {
                Task { await runImport() }
            }
            .buttonStyle(MiraButtonStyle(kind: .dark))
            .frame(maxWidth: .infinity)
            .disabled(chosen == 0)
            Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost)).frame(maxWidth: .infinity)
        }
    }

    private func groupCard(_ groups: [ImportJob.Row]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(groups.enumerated()), id: \.element.id) { i, g in
                row(g)
                if i < groups.count - 1 { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            }
        }
        .padding(.horizontal, 14)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16))
        .miraCardShadow()
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private func toggle(_ id: String) -> Binding<Bool> {
        Binding(get: { on.contains(id) }, set: { v in if v { on.insert(id) } else { on.remove(id) } })
    }

    @ViewBuilder
    private func row(_ g: ImportJob.Row) -> some View {
        ReviewRow(icon: g.icon, title: "\(g.title) · \(g.count)", detail: g.detail, isOn: toggle(g.id))
        // Past events: their own switch under Events, off to start.
        ForEach(nested(g.id)) { n in
            ReviewRow(icon: n.icon, title: n.title, detail: n.detail, isOn: toggle(n.id)).padding(.leading, 16)
        }
    }

    // MARK: Summary

    private var summary: some View {
        let rows = job?.landed() ?? []
        let inbox: (count: Int, names: [String]) = job?.inbox() ?? (0, [])
        let filed = job?.filed() ?? 0
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !rows.isEmpty {
                    let card = { (part: ArraySlice<ImportJob.Landed>) in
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
                if inbox.count > 0 {
                    landedRow(.inbox, "Inbox · \(inbox.count)", ListFormatter.localizedString(byJoining: inbox.names))
                        .padding(.horizontal, 14)
                        .background(MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 16))
                }
                VStack(spacing: 8) {
                    if inbox.count > 0 {
                        Button(inbox.count == 1 ? "Sort the 1 in Inbox" : "Sort the \(inbox.count) in Inbox") {
                            dismiss()
                            Place.open(.inbox)
                        }
                        .buttonStyle(MiraButtonStyle(kind: .dark)).frame(maxWidth: .infinity)
                    } else {
                        Button("Done") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .dark)).frame(maxWidth: .infinity)
                    }
                    if undo != nil, filed > 0 {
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
        let url = url, kind = kind
        // The file is read and decoded off the main thread, so a large one never freezes the sheet.
        let result: Result<Read, ReadFailure> = await Task.detached(priority: .userInitiated) {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            if let size = values?.fileSize, size > ImportJob.largest { return .failure(.tooBig) }
            guard let data = try? Data(contentsOf: url) else { return .failure(.unreadable) }
            switch kind {
            case .nebula:
                guard let backup = try? NebulaBackup.read(data) else { return .failure(.notNebula) }
                return .success(.nebula(backup, values?.contentModificationDate))
            case .mira:
                do { return .success(.mira(try MiraFile.read(data))) } catch let e as MiraFileError { return .failure(.notMira(e)) } catch { return .failure(.unreadable) }
            }
        }.value
        switch result {
        case .failure(let why):
            withAnimation(MiraTheme.Motion.spring) { phase = .failed(why.words) }
        case .success(let read):
            withAnimation { readStage = 1 }
            let job = switch read {
            case .nebula(let backup, let date): ImportJob.nebula(backup, madeAt: date, session: session)
            case .mira(let reading): ImportJob.mira(reading, session: session)
            }
            on = job.allOn
            self.job = job
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(MiraTheme.Motion.spring) { phase = .review }
        }
    }

    enum Read: Sendable {
        case nebula(NebulaBackup, Date?)
        case mira(MiraReading)
    }

    enum ReadFailure: Error {
        case tooBig, unreadable, notNebula, notMira(MiraFileError)
        var words: String {
            switch self {
            case .tooBig: "That file is too big for Mira to read."
            case .unreadable: "Mira couldn't open that file. Try choosing it again."
            case .notNebula: "That isn't a Nebula backup. In Nebula, make a backup in Settings and pick the .json file it saves."
            case .notMira(let e): e.words
            }
        }
    }

    private func runImport() async {
        guard let job else { return }
        let steps = job.steps(on)
        total = chosen
        filed = 0
        withAnimation(MiraTheme.Motion.spring) { phase = .importing }
        // A few at a time, so the bar moves and the app stays responsive.
        for (i, step) in steps.enumerated() {
            step.run()
            if i % 25 == 24 {
                filed = min(total, job.filed())
                await Task.yield()
            }
        }
        do {
            let once = RevertOnce(try job.finish())
            filed = job.filed()
            job.keep(session)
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
            if await job.covers({ want in
                await catalogues.lookUp(want.title, in: want.source, type: want.type).matches.first?.coverRef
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

/// A short list of what the review wants her to know, folded after a few lines.
private struct NoticeCard: View {
    let heads: ImportJob.Heads
    @State private var all = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(heads.title).font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array((all ? heads.lines : Array(heads.lines.prefix(4))).enumerated()), id: \.offset) { _, line in
                Text(line).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if heads.lines.count > 4 && !all {
                Button("+\(heads.lines.count - 4) more") { withAnimation(MiraTheme.Motion.ease) { all = true } }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 12))
    }
}
