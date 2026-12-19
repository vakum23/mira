import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Inbox (prototype `/inbox`): lines Mira wasn't sure about, each as its own card: not sure how to
/// file (with Mira's guess), a possible duplicate (Merge or Keep both), couldn't read this (type
/// it), couldn't file. Beside them, what Mira filed today and the older unsorted lines.
/// Every action has an Undo.
public struct InboxView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var editing: EditorTarget?
    @State private var moving: Entry?
    /// The As and Project chips chosen before "Pick a day…", kept for when the day is picked.
    @State private var movingAs: InboxCard.Drawer?
    @State private var tab: Tab = .waiting
    @State private var width: CGFloat = 1000

    enum Tab: Hashable { case waiting, filed, unsorted }

    public init() {}

    public var body: some View {
        let _ = session.revision
        let all = session.queries.inbox()
        let weekAgo = session.today.adding(days: -7)
        let waiting = all.filter { LocalDay($0.createdAt) >= weekAgo }
        let older = all.filter { LocalDay($0.createdAt) < weekAgo }
        let wide = width >= 900
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Inbox").font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink)
                        // Erased lines still to settle count as waiting too, so the header never
                        // says "All sorted" above them.
                        let open = waiting.count + session.queries.erasedButOpen().count
                        Text(open == 0 ? "All sorted" : "\(open) waiting").font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.sub)
                    }
                    Spacer()
                    let readable = waiting.filter { $0.suggestion != nil && $0.suggestion != "illegible" }
                    if readable.count > 1 {
                        Button { session.perform { $0.fileAll(readable) } } label: {
                            HStack(spacing: 6) { LineIcon(.check, size: 12); Text("Accept every guess") }
                        }
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                    }
                }
                if wide {
                    // Mac and iPad landscape: the list beside Filed today and Unsorted.
                    HStack(alignment: .top, spacing: 22) {
                        waitingList(waiting).frame(maxWidth: .infinity)
                        VStack(spacing: 18) { FiledTodayCard(); InboxMiraDidCard(); UnsortedCard(entries: older) }.frame(width: Device.isMac ? 380 : 320)
                    }
                } else if sizeClass != .compact {
                    // iPad portrait: Filed today, then what's waiting, then Unsorted.
                    FiledTodayCard(columns: 2)
                    InboxMiraDidCard()
                    waitingList(waiting)
                    UnsortedCard(entries: older)
                } else {
                    SectionTabs([(Tab.waiting, waiting.isEmpty ? "Waiting" : "Waiting · \(waiting.count)"), (.filed, "Filed"), (.unsorted, "Unsorted")], selection: $tab)
                    switch tab {
                    case .waiting: waitingList(waiting)
                    case .filed: FiledTodayCard(); InboxMiraDidCard()
                    case .unsorted: UnsortedCard(entries: older)
                    }
                }
            }
            .frame(maxWidth: 1180, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, sizeClass == .compact ? 16 : 28)
            .padding(.vertical, 20)
            .padding(.bottom, 60)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(MiraTheme.paper)
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(item: $moving) { entry in
            MoveToSheet(title: entry.title, today: session.today, current: entry.day,
                        startMinute: entry.startMinute, durationMinutes: entry.durationMinutes) { target in
                let chosen = movingAs
                try? session.perform { c in
                    let moved = c.move(entry, to: target)
                    if let chosen {
                        let filed = try c.fileAs(entry, kind: chosen.kind, when: nil, project: chosen.project, weekStart: session.weekStart)
                        return Undo.combined("Moved", [moved, filed])
                    }
                    return Undo.combined("Moved", [moved, c.file(entry)])
                }
            }
        }
    }

    @ViewBuilder
    private func waitingList(_ items: [Entry]) -> some View {
        let erased = session.queries.erasedButOpen()
        if !erased.isEmpty {
            VStack(spacing: 14) {
                ForEach(erased, id: \.line.id) { pair in ErasedCard(line: pair.line, entry: pair.entry) }
            }
        }
        if items.isEmpty && erased.isEmpty {
            VStack(spacing: 8) {
                Orb(size: 44)
                Text("All sorted.").font(MiraTheme.Fonts.hand(22)).foregroundStyle(MiraTheme.pencil)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 40)
        } else {
            VStack(spacing: 14) {
                ForEach(Array(items.enumerated()), id: \.element.id) { i, entry in
                    InboxCard(entry: entry, first: i == 0,
                              change: { movingAs = $0; moving = entry },
                              edit: { editing = EditorTarget(mode: .edit(entry, day: entry.day), direct: true) })
                        .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                }
            }
            .animation(MiraTheme.Motion.pop, value: items.map(\.id))
        }
    }
}

/// One line to sort, as a card in the way that fits it.
struct InboxCard: View {
    let entry: Entry
    let first: Bool
    /// Opens the day picker, carrying the drawer's As and Project chips when it's open.
    let change: (Drawer?) -> Void
    let edit: () -> Void
    @Environment(MiraSession.self) private var session
    @State private var typed = ""
    @State private var failed = false
    @State private var typing = false
    /// The change drawer (prototype `ib.change`): As, When and Project chips; nil while closed.
    @State private var drawer: Drawer?

    struct Drawer { var kind: EntryKind; var when: InboxWhen?; var project: Project? }

    enum Kind { case notSure, duplicate(Entry), illegible, couldntFile }

    private var kind: Kind {
        if entry.suggestion == "illegible" { return .illegible }
        if let twin = duplicate { return .duplicate(twin) }
        if entry.suggestion == nil || entry.suggestion?.isEmpty == true { return .couldntFile }
        return .notSure
    }

    /// An open item this line starts with the same words as, such as "venue shortlist, 3 max".
    private var duplicate: Entry? {
        let mine = entry.title.lowercased()
        let dayItems: [Entry] = session.queries.items(on: session.today).map(\.entry)
        let open: [Entry] = session.queries.anytime() + dayItems
        for e in open where e.id != entry.id && e.status == .open && e.title.count > 6 {
            if mine.hasPrefix(e.title.lowercased()) { return e }
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(label).font(MiraTheme.Fonts.inter(10.5).weight(.bold)).tracking(1.4).foregroundStyle(MiraTheme.accentInk)
                if let from = source {
                    HStack(spacing: 4) { LineIcon(.pencil, size: 10); Text(from) }.font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                }
                Spacer()
                Button {
                    let u = session.performQuietly { $0.delete(entry) }
                    session.show(Undo("Deleted from Inbox", revert: u.revert))
                } label: { LineIcon(.close, size: 12).foregroundStyle(MiraTheme.faint) }
                    .buttonStyle(.plain).accessibilityLabel("Delete \(entry.title)")
            }
            switch kind {
            case .notSure:
                hand(entry.sourceLine?.shownText ?? entry.title)
                guess
                if let why = entry.sourceLine?.marginNote { Text(why).font(MiraTheme.Fonts.hand(17)).foregroundStyle(MiraTheme.accentInk) }
                if drawer != nil { drawerView }
                HStack(spacing: 8) { acceptButton; changeButton; editLink }
            case .duplicate(let twin):
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("NEW").font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1.2).foregroundStyle(MiraTheme.faint)
                        Text(entry.title).font(MiraTheme.Fonts.hand(19)).foregroundStyle(Color.miraNavy)
                    }
                    .padding(12).background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 12))
                    Text("≈").font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.faint)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ALREADY HAVE").font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1.2).foregroundStyle(MiraTheme.faint)
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 3).strokeBorder(MiraTheme.ink, lineWidth: 1.4).frame(width: 12, height: 12)
                            Text(twin.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                        }
                        if let p = twin.project {
                            Text(p.title).font(MiraTheme.Fonts.inter(10.5).weight(.semibold)).foregroundStyle(MiraTheme.chipInk)
                                .padding(.horizontal, 8).padding(.vertical, 2).background(MiraTheme.chip, in: Capsule())
                        }
                    }
                    .padding(12).background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 12))
                }
                HStack(spacing: 8) {
                    Button { session.perform { Undo("Merged into \(twin.title)", revert: $0.delete(entry).revert) } } label: { HStack(spacing: 5) { LineIcon(.check, size: 11); Text("Merge") } }
                        .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    Button("Keep both") { session.perform { Undo("Kept both", revert: $0.file(entry).revert) } }.buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            case .illegible:
                InboxScribble().stroke(Color.miraNavy, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .frame(width: 170, height: 30)
                if typing {
                    HStack(spacing: 8) {
                        PlainField(placeholder: "Type it out", text: $typed, failed: failed, submit: retype)
                        Button("File", action: retype).buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    }
                } else {
                    HStack(spacing: 8) {
                        Button { typing = true } label: { HStack(spacing: 5) { LineIcon(.pencil, size: 11); Text("Type it") } }
                            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                        Button("Let it go") { session.perform { $0.delete(entry) } }.buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                    }
                }
            case .couldntFile:
                Text(entry.title).font(MiraTheme.Fonts.serif(18)).foregroundStyle(MiraTheme.ink)
                Text(hint).font(MiraTheme.Fonts.hand(17)).foregroundStyle(MiraTheme.accentInk)
                if drawer != nil {
                    drawerView
                    HStack(spacing: 8) { acceptButton; changeButton; editLink }
                } else {
                    HStack(spacing: 8) {
                        Button(action: openDrawer) { HStack(spacing: 5) { LineIcon(.pencil, size: 11); Text("File it") } }
                            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                        editLink
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .overlay(alignment: .leading) {
            if first { UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 18).fill(MiraTheme.accent).frame(width: 3) }
        }
        .shadow(color: Color(red: 0.35, green: 0.24, blue: 0.08).opacity(0.07), radius: 10, y: 6)
        .accessibilityElement(children: .contain)
    }

    private var label: String {
        switch kind {
        case .notSure: return "NOT SURE HOW TO FILE"
        case .duplicate: return "POSSIBLE DUPLICATE"
        case .illegible: return "COULDN’T READ THIS"
        case .couldntFile: return "COULDN’T FILE"
        }
    }

    /// Mira's question when she has no guess: a person named in it makes it "a note about Maria, or a task?".
    private var hint: String {
        let people = session.queries.people(today: session.today)
        if let p = people.first(where: { entry.title.lowercased().contains($0.name.lowercased()) }) {
            return "a note about \(p.name), or a task?"
        }
        return "a task, an event or a note?"
    }

    private var source: String? {
        guard let p = entry.sourceLine?.page, let d = LocalDay(iso: p.dayISO) else { return nil }
        let today = session.today
        if d == today { return "from today’s page" }
        if d.days(until: today) < 7 { return "from \(d.weekdayName)’s page" }
        return "from your page of \(Labels.shortMonthName(d.month)) \(d.day)"
    }

    private func hand(_ t: String) -> some View {
        Text(t).font(MiraTheme.Fonts.hand(23)).foregroundStyle(Color.miraNavy)
    }

    @ViewBuilder
    private var guess: some View {
        if let g = entry.suggestion, !g.isEmpty {
            HStack(spacing: 10) {
                Text("MIRA’S GUESS").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.3).foregroundStyle(MiraTheme.faint)
                HStack(spacing: 6) {
                    if g.hasPrefix("event") { Circle().fill(MiraTheme.ink).frame(width: 6, height: 6) }
                    else { RoundedRectangle(cornerRadius: 2.5).strokeBorder(MiraTheme.ink, lineWidth: 1.3).frame(width: 10, height: 10) }
                    Text(g).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.ink)
                }
                .padding(.horizontal, 10).frame(height: 26)
                .overlay(Capsule().strokeBorder(MiraTheme.faint, style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
            }
        }
    }

    private var acceptButton: some View {
        Button {
            if let d = drawer {
                try? session.perform { try $0.fileAs(entry, kind: d.kind, when: d.when, project: d.project, weekStart: session.weekStart) }
            } else {
                session.perform { $0.file(entry) }
            }
        } label: { HStack(spacing: 5) { LineIcon(.check, size: 11); Text("Accept") } }
            .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            .accessibilityLabel("Accept")
            .accessibilityIdentifier("Accept")
    }

    private var changeButton: some View {
        Button { if drawer == nil { openDrawer() } else { withAnimation(MiraTheme.Motion.ease) { drawer = nil } } } label: {
            HStack(spacing: 5) { LineIcon(.pencil, size: 11); Text(drawer == nil ? "Change" : "Close") }
        }
        .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
    }

    /// Opens the drawer set to Mira's guess, so a chip or two is all it takes.
    private func openDrawer() {
        let g = (entry.suggestion ?? "").lowercased()
        let kind: EntryKind = g.hasPrefix("event") ? .event : g.hasPrefix("note") ? .note : entry.kind
        let when: InboxWhen? = entry.isAnytime || g.contains("anytime") ? .anytime
            : InboxWhen.allCases.first { $0 != .anytime && entry.day != nil && $0.day(today: session.today, weekStart: session.weekStart) == entry.day }
        withAnimation(MiraTheme.Motion.ease) { drawer = Drawer(kind: kind, when: when, project: entry.project) }
    }

    @ViewBuilder private var drawerView: some View {
        let projects = Array(session.queries.projects().prefix(5))
        VStack(alignment: .leading, spacing: 8) {
            drawerRow("As") {
                ForEach([EntryKind.task, .event, .note], id: \.self) { k in
                    chip(k.label, on: drawer?.kind == k) { drawer?.kind = k }
                }
            }
            drawerRow("When") {
                ForEach(InboxWhen.allCases, id: \.self) { w in
                    chip(w.label, on: drawer?.when == w) { drawer?.when = drawer?.when == w ? nil : w }
                }
                Button("Pick a day…") { change(drawer) }.font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).buttonStyle(.plain)
            }
            if !projects.isEmpty {
                drawerRow("Project") {
                    ForEach(projects) { p in
                        chip(p.title, on: drawer?.project?.id == p.id) { drawer?.project = drawer?.project?.id == p.id ? nil : p }
                    }
                }
            }
        }
        .padding(12)
        .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 12))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func drawerRow<C: View>(_ label: String, @ViewBuilder _ chips: () -> C) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(label).font(MiraTheme.Fonts.inter(11).weight(.semibold)).foregroundStyle(MiraTheme.faint).frame(width: 54, alignment: .leading)
            FlowLayout(spacing: 6) { chips() }
        }
    }

    private func chip(_ t: String, on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(t).font(MiraTheme.Fonts.inter(12).weight(on ? .semibold : .regular))
                .foregroundStyle(on ? MiraTheme.card : MiraTheme.ink)
                .padding(.horizontal, 10).frame(height: 26)
                .background(on ? MiraTheme.ink : MiraTheme.card, in: Capsule())
                .overlay(Capsule().strokeBorder(on ? .clear : MiraTheme.line))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var editLink: some View {
        Button("Edit…", action: edit).font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).buttonStyle(.plain)
    }

    private func retype() {
        do {
            try session.perform { try $0.retype(entry, as: typed) }
            typed = ""
            failed = false
        } catch {
            failed = true
        }
    }
}

/// A pencil scribble for a line Mira couldn't read.
struct InboxScribble: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY + 6))
        let n = 9
        for i in 1...n {
            let x = r.minX + r.width * CGFloat(i) / CGFloat(n)
            let y = r.midY + (i % 2 == 0 ? 8 : -10) * (i % 3 == 0 ? 0.6 : 1)
            p.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - r.width / CGFloat(n) / 2, y: i % 2 == 0 ? r.minY : r.maxY))
        }
        return p
    }
}

/// "Filed today": a ring with the count and each line Mira filed, with where it went.
struct FiledTodayCard: View {
    /// iPad portrait: the lines in two columns (`.dev-padP .sy-flist`).
    var columns = 1
    @Environment(MiraSession.self) private var session
    var body: some View {
        let filed = session.queries.recentFilings(since: session.today)
        Card {
            Text("Filed today").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
            ZStack {
                Circle().stroke(MiraTheme.line, lineWidth: 3)
                Circle().trim(from: 0, to: filed.isEmpty ? 0 : 0.85).stroke(MiraTheme.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(filed.count)").font(MiraTheme.Fonts.serif(24)).foregroundStyle(MiraTheme.ink)
                    Text("filed").font(MiraTheme.Fonts.inter(9.5)).foregroundStyle(MiraTheme.sub)
                }
            }
            .frame(width: 56, height: 56).padding(.vertical, 6)
            if filed.isEmpty {
                Text("Nothing filed yet today.").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 20, alignment: .top), count: columns), spacing: 0) {
            ForEach(Array(filed.prefix(8).enumerated()), id: \.offset) { _, f in
                HStack(alignment: .top, spacing: 10) {
                    LineIcon(.check, size: 11).foregroundStyle(MiraTheme.faint).padding(.top, 3)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(f.text).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(1)
                        Text(f.filedTo).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint).lineLimit(1)
                    }
                }
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            }
            }
        }
    }
}

/// What Mira did on her own this week: what changed, why, and a "Take back" on each.
/// Shows nothing until she has done something.
struct InboxMiraDidCard: View {
    @Environment(MiraSession.self) private var session
    @State private var showAll = false
    var body: some View {
        let _ = session.revision
        let did = session.queries.miraDid()
        if !did.isEmpty {
            Card {
                HStack(alignment: .firstTextBaseline) {
                    Text("Mira did").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                    Spacer()
                    Text("this week").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                }
                ForEach(showAll ? did : Array(did.prefix(5))) { a in
                    HStack(alignment: .top, spacing: 10) {
                        Orb(size: 10, breathes: false).padding(.top, 5)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(a.what).font(MiraTheme.Fonts.serif(15)).foregroundStyle(MiraTheme.ink).lineLimit(2)
                            Text(a.why).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(2)
                        }
                        Spacer(minLength: 8)
                        Button("Take back") { session.perform { $0.takeBack(a) } }
                            .font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                            .buttonStyle(.plain)
                            .accessibilityLabel("Take back: \(a.what)")
                    }
                    .padding(.vertical, 7)
                    .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
                }
                if did.count > 5 {
                    Button(showAll ? "Show fewer" : "Show all \(did.count)") { withAnimation(MiraTheme.Motion.ease) { showAll.toggle() } }
                        .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
            }
        }
    }
}

/// Older lines still waiting, with how long, "File these", and notes kept under Inbox.
struct UnsortedCard: View {
    let entries: [Entry]
    @Environment(MiraSession.self) private var session
    var body: some View {
        let notes = session.queries.notes().filter { $0.topic == "Inbox" }
        Card {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Unsorted").font(MiraTheme.Fonts.serifItalic(22)).foregroundStyle(MiraTheme.ink)
                if !entries.isEmpty { Text("\(entries.count) older").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint) }
            }
            if entries.isEmpty && notes.isEmpty {
                Text("Nothing older is waiting.").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
            }
            ForEach(entries) { e in
                HStack {
                    Text(e.title).font(e.title.hasSuffix("?") ? MiraTheme.Fonts.hand(19) : MiraTheme.Fonts.serif(15))
                        .foregroundStyle(e.title.hasSuffix("?") ? Color.miraNavy : MiraTheme.ink).lineLimit(1)
                    Spacer()
                    Text("\(LocalDay(e.createdAt).days(until: session.today)) days").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                }
                .padding(.vertical, 3)
            }
            if !entries.isEmpty {
                Button("File these") { session.perform { $0.fileAll(entries) } }
                    .font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                    .padding(.horizontal, 11).frame(height: 26).background(MiraTheme.chip, in: Capsule()).buttonStyle(PressScale())
            }
            ForEach(notes) { n in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) { LineIcon(.book, size: 11); Text("UNSORTED NOTE").font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1.2) }
                        .foregroundStyle(MiraTheme.faint)
                    ForEach(Array(n.body.split(separator: "\n").enumerated()), id: \.offset) { _, l in
                        Text(String(l)).font(MiraTheme.Fonts.hand(18)).foregroundStyle(Color.miraNavy)
                    }
                }
                .padding(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 12))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 12))
                .overlay(alignment: .leading) { Rectangle().fill(MiraTheme.margin.opacity(0.6)).frame(width: 1).padding(.leading, 10) }
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(MiraTheme.line))
            }
        }
    }
}

/// A line erased from its page whose thing is still open: did the erasing mean the thing too?
struct ErasedCard: View {
    let line: CaptureLine
    let entry: Entry
    @Environment(MiraSession.self) private var session

    var body: some View {
        let word = entry.kind.label.lowercased()
        Card {
            Text("ERASED FROM YOUR PAGE").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.4).foregroundStyle(MiraTheme.faint)
            Text(line.text.isEmpty ? entry.title : line.text).font(MiraTheme.Fonts.hand(20)).foregroundStyle(MiraTheme.faint).strikethrough(color: MiraTheme.faint)
            Text("You rubbed this out, but its \(word) “\(entry.title)” is still here.")
                .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
            HStack(spacing: 8) {
                Button("Delete the \(word) too") { session.perform { $0.resolveErased(line, keep: false) } }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                Button("Keep the \(word)") { session.perform { $0.resolveErased(line, keep: true) } }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
            }
        }
    }
}
