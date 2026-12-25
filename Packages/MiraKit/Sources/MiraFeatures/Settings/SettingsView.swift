import SwiftUI
import UniformTypeIdentifiers
import MiraCore
import MiraModel
import MiraDomain
import MiraServices
import MiraDesign
#if DEBUG
import MiraPreviewData
#endif

/// Settings (prototype `/settings`): your account at the top, then groups of rows, each with an
/// icon and a line saying how it is set now. On a wide screen the chosen page sits beside the
/// list; on a narrow one it opens over it with a back link and "Next".
public struct SettingsView: View {
    /// Room beside the cards inside a scroll view, for their shadows.
    static let shadowRoom: CGFloat = 12
    @Environment(MiraSession.self) private var session
    @Environment(\.miraLayout) private var miraLayout
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(Connections.self) private var connections: Connections?
    @State private var width: CGFloat = 1000

    enum SettingsPage: String, CaseIterable, Identifiable {
        // Build 13: "Time zone & travel" folded into Planner (3.4); Trash has its own row (3.2).
        case account, themes, ai, privacy, planner, notebook, notifications, connections, data, trash
        var id: String { rawValue }
        var title: String {
            switch self {
            case .account: return "Account"
            case .themes: return "Themes"
            case .ai: return "AI"
            case .privacy: return "AI privacy"
            case .planner: return "Planner"
            case .notebook: return "Notebook"
            case .notifications: return "Notifications"
            case .connections: return "Connections"
            case .data: return "Data"
            case .trash: return "Trash"
            }
        }
        var blurb: String {
            switch self {
            case .account: return "Who you are signed in as, and your name."
            case .themes: return "Paper, ink and accent, light and dark."
            case .ai: return "Where Mira thinks, and how much she speaks up."
            case .privacy: return "What Mira may read when you ask her something."
            case .planner: return "When your day starts and ends, when your week begins, and your time zone."
            case .notebook: return "Paper, pages and Mira's pencil marks."
            case .notifications: return "When Mira may nudge you, and how often."
            case .connections: return "Calendars, Health and book covers."
            case .data: return "Import, export and starting over."
            case .trash: return "What you deleted, until you empty it. Restore brings a thing back."
            }
        }
        var icon: MiraIcon {
            switch self {
            case .account: return .person
            case .themes: return .themes
            case .ai: return .spark
            case .privacy: return .lock
            case .planner: return .calendar
            case .notebook: return .notebook
            case .notifications: return .bell
            case .connections: return .link
            case .data: return .data
            case .trash: return .trash
            }
        }
        static let groups: [[SettingsPage]] = [[.themes, .ai, .privacy], [.planner, .notebook, .notifications], [.connections], [.data, .trash]]
        var next: SettingsPage {
            let all = SettingsPage.allCases
            return all[(all.firstIndex(of: self)! + 1) % all.count]
        }
    }

    public init() {}

    private var page: SettingsPage? { SettingsPage(rawValue: pageRaw) }
    private var pageRaw: String {
        get { session.settingsPage }
        nonmutating set { withAnimation(MiraTheme.Motion.ease) { session.settingsPage = newValue } }
    }

    public var body: some View {
        let wide = width >= 900
        Group {
            if wide {
                // The cards' side room is inside each scroll view, so their shadows aren't cut off
                // in a straight line at both sides (5.98).
                HStack(alignment: .top, spacing: 4) {
                    ScrollView { list(selected: page ?? .account).padding(.vertical, 20).padding(.horizontal, Self.shadowRoom) }
                        .frame(width: 300 + 2 * Self.shadowRoom)
                    ScrollView {
                        detail(page ?? .account, back: false)
                            .frame(maxWidth: 760, alignment: .leading)
                            .padding(.vertical, 20).padding(.bottom, 60)
                            .padding(.horizontal, Self.shadowRoom)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 28 - Self.shadowRoom)
            } else {
                ScrollView {
                    Group {
                        if let page { detail(page, back: true) } else {
                            VStack(alignment: .leading, spacing: 14) {
                                Text("Settings").font(MiraTheme.Fonts.serifItalic(34)).foregroundStyle(MiraTheme.ink)
                                list(selected: nil)
                            }
                        }
                    }
                    // iPad portrait: the cards run to the page's edge, not a phone's width (UX review P22).
                    .frame(maxWidth: 860, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .miraPagePadding(miraLayout, top: 20, bottom: 80)
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(MiraTheme.paper)
        .sensoryFeedback(.selection, trigger: pageRaw)
        .task {
            // Debug launch flag, for screenshots: -MiraSettings themes
            if let p = UserDefaults.standard.string(forKey: "MiraSettings") { pageRaw = p }
        }
    }

    private func list(selected: SettingsPage?) -> some View {
        let p = session.preferences
        return VStack(spacing: 12) {
            Button { pageRaw = SettingsPage.account.rawValue } label: {
                HStack(spacing: 12) {
                    Monogram(name: p.name ?? "", size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.name ?? "You").font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                        HStack(spacing: 5) {
                            Circle().fill(p.appleUserID == nil ? MiraTheme.faint : MiraTheme.Settings.synced).frame(width: 6, height: 6)
                            Text(p.appleUserID == nil ? "Not signed in" : "Signed in with Apple")
                        }
                        .font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub)
                    }
                    Spacer()
                    LineIcon(.chevR, size: 13).foregroundStyle(MiraTheme.faint)
                }
                .padding(14)
                .background(selected == .account ? MiraTheme.chip : MiraTheme.card, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(selected == .account ? MiraTheme.line : .clear))
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScale())
            .accessibilityLabel("Account")
            ForEach(Array(SettingsPage.groups.enumerated()), id: \.offset) { _, group in
                VStack(spacing: 0) {
                    ForEach(group) { sec in
                        Button { pageRaw = sec.rawValue } label: {
                            HStack(spacing: 12) {
                                LineIcon(sec.icon, size: 15).foregroundStyle(MiraTheme.ink)
                                    .frame(width: 30, height: 30).background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 9))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(sec.title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                                    Text(summary(sec)).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.sub).lineLimit(2)
                                }
                                Spacer(minLength: 6)
                                LineIcon(.chevR, size: 12).foregroundStyle(MiraTheme.faint)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 10)
                            .background(selected == sec ? MiraTheme.chip : .clear, in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(sec.title)
                    }
                }
                .padding(4)
                .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 18))
            }
            // Which build this is, so a check on the iPad can be matched to what was installed.
            Text(Self.buildLine).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 4)
                .textSelection(.enabled)
        }
    }

    /// The Trash row's line: "Empty", "1 thing", "12 things".
    static func trashSummary(_ n: Int) -> String {
        n == 0 ? "Empty" : n == 1 ? "1 thing" : "\(n) things"
    }

    static var buildLine: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Version \(version) · build \(build)"
    }

    @ViewBuilder
    private func detail(_ page: SettingsPage, back: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if back {
                BackLink("Settings") { pageRaw = "" }
                    .keyboardShortcut(.cancelAction)
                .preference(key: HasOwnBackLink.self, value: true)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(page.title).font(MiraTheme.Fonts.serifItalic(back ? 34 : 30)).foregroundStyle(MiraTheme.ink)
                Text(page.blurb).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.sub)
            }
            switch page {
            case .account: AccountSettings()
            case .themes: ThemeSettings()
            case .ai: AskSettings()
            case .privacy: PrivacySettings()
            case .planner: RitualSettings()
            case .notebook: NotebookSettings()
            case .notifications: NudgeSettingsPage()
            case .connections: ConnectionSettings()
            case .data: DataSettings()
            case .trash: TrashSettings()
            }
            // The last page has no "Next" (it wrapped round to Account).
            if back, page != SettingsPage.allCases.last {
                Button { pageRaw = page.next.rawValue } label: {
                    HStack(spacing: 10) {
                        Text("NEXT").font(MiraTheme.Fonts.inter(10).weight(.semibold)).tracking(1.3).foregroundStyle(MiraTheme.faint)
                        Text(page.next.title).font(MiraTheme.Fonts.serifItalic(18)).foregroundStyle(MiraTheme.ink)
                        Spacer()
                        LineIcon(.chevR, size: 14).foregroundStyle(MiraTheme.sub)
                    }
                    .padding(16)
                    .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(PressScale())
            }
        }
        .id(page)
        .transition(.opacity)
    }

    private func summary(_ sec: SettingsPage) -> String {
        // Read again when a page changes nudges or a connection, so the list beside it agrees.
        let _ = connections?.revision
        let p = session.preferences
        let nudges = NudgePreferences.effective(connections?.nudges?.settings ?? NudgePreferences.load(), session.preferences)
        switch sec {
        case .account: return p.appleUserID == nil ? "Your name" : "Your name and sign in"
        case .themes:
            return "\(MiraPalette.theme(p.lightTheme ?? "studio")?.name ?? "Studio") and \(MiraPalette.theme(p.darkTheme ?? "ink")?.name ?? "Ink")"
        case .ai:
            let ownKey = p.claudeKeyOn && connections?.claude.hasKey == true
            return "\(ownKey ? "Your own key" : "On device") · \(p.proactivityLevel.word)"
        case .privacy:
            let reads = ["tasks"] + (p.askReadsNotes ? ["notes"] : []) + (p.askReadsPeople ? ["people"] : [])
            return "Ask reads " + ListFormatter.localizedString(byJoining: reads)
        case .planner:
            return "Awake \(Labels.time(minute: p.awake.start)) to \(Labels.time(minute: p.awake.end)) · week starts \(p.weekStart.fullName)"
        case .notebook:
            return "\(p.paper.word) paper" + (Device.isPad ? " · \(p.handedness == .right ? "right" : "left") hand" : "")
        case .notifications:
            return "Quiet \(Labels.time(minute: nudges.quietStart))–\(Labels.time(minute: nudges.quietEnd)) · at most \(nudges.dailyMaximum) a day"
        case .connections:
            // As the prototype: "N calendars · Health on/off", counted by a query (designer 7, UI 6).
            guard let connections else { return "Calendars off · covers from Open Library" }
            var cals = "Calendars off"
            if connections.calendar.hasAccess {
                let n = session.queries.shownCalendarCount(among: connections.calendar.calendars().map(\.id))
                cals = n == 0 ? "No calendars shown" : n == 1 ? "1 calendar" : "\(n) calendars"
            }
            guard connections.health.isAvailable else { return cals }
            return cals + (connections.healthConnected && connections.healthReading ? " · Health on" : " · Health off")
        case .data:
            return session.queries.hasNebulaImport() ? "Nebula imported · export and import" : "Export and import"
        case .trash:
            // Counted by a query each time (CLAUDE.md: no cached counts).
            return Self.trashSummary(session.queries.trashRowCount())
        }
    }
}

extension Preferences.Proactivity {
    var word: String {
        switch self {
        case .quiet: return "Quiet"
        // Hidden since build 13 (3.3): it reads as Helpful.
        case .gentle, .chatty: return "Helpful"
        }
    }
}

extension Preferences.Paper {
    var word: String {
        switch self {
        case .dot: return "Dotted"
        case .lined: return "Lined"
        case .plain: return "Plain"
        case .grid: return "Grid"
        }
    }
}

/// A settings card: an italic title with a quiet note at the right, then its rows.
struct SettingsCard<Content: View>: View {
    let title: String
    var meta: String = ""
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !title.isEmpty {
                TitleRow {
                    Text(title).font(MiraTheme.Fonts.serifItalic(20)).foregroundStyle(MiraTheme.ink)
                } trailing: {
                    if !meta.isEmpty { Text(meta).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint) }
                }
            }
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.cardRadius))
        .miraCardShadow()
    }
}

/// What Mira calls you: saved as you type, so greetings and the monogram follow at once.
struct NameField: View {
    @Environment(MiraSession.self) private var session
    @State private var text = ""
    @FocusState private var focused: Bool
    var body: some View {
        HStack(spacing: 12) {
            TextField("What should Mira call you?", text: $text)
                // Plain: the card draws the box; a Mac drew its own box inside it (5.98).
                .textFieldStyle(.plain)
                .font(MiraTheme.Fonts.serifItalic(19))
                .foregroundStyle(MiraTheme.ink)
                .focused($focused)
                .submitLabel(.return)
                .onSubmit(save)
                .accessibilityLabel("Your name")
            if focused { Button("Done") { save(); focused = false }.buttonStyle(MiraButtonStyle(kind: .soft, small: true)) }
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(focused ? MiraTheme.accent : MiraTheme.line))
        .onAppear { text = session.preferences.name ?? "" }
        .onChange(of: text) { save() }
        // Changed elsewhere (sign in, Delete everything): the field shows it.
        .onChange(of: session.preferences.name) { _, new in
            if (new ?? "") != text.trimmingCharacters(in: .whitespaces) { text = new ?? "" }
        }
    }
    private func save() {
        let t = text.trimmingCharacters(in: .whitespaces)
        session.preferences.name = t.isEmpty ? nil : t
    }
}

/// Account: who is signed in, your name, the welcome again, and signing out.
struct AccountSettings: View {
    @Environment(MiraSession.self) private var session
    var body: some View {
        let p = session.preferences
        SettingsCard(title: "") {
            HStack(spacing: 16) {
                Monogram(name: p.name ?? "", size: 64)
                VStack(alignment: .leading, spacing: 3) {
                    Text(p.name ?? "You").font(MiraTheme.Fonts.serifItalic(26)).foregroundStyle(MiraTheme.ink)
                    if p.appleUserID != nil {
                        Text("Signed in with Apple · email hidden").settingsHelp()
                    } else {
                        Text("Sign in with Apple to fill in your name.").settingsHelp()
                    }
                    // Sync depends on iCloud and on the data opening with it, not on signing in.
                    let sync = SyncState.now(session.storeProblem)
                    HStack(spacing: 5) {
                        Circle().fill(sync.isOn ? MiraTheme.Settings.synced : MiraTheme.faint).frame(width: 6, height: 6)
                        Text(sync.words)
                    }
                    .font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub)
                    .accessibilityIdentifier("Sync state")
                }
            }
            if p.appleUserID == nil { AppleSignInButton(width: 260) }
        }
        SettingsCard(title: "Your name", meta: "in greetings and the monogram") {
            NameField()
        }
        SettingsCard(title: "") {
            settingRow("Replay the welcome") {
                Button("Replay") { session.preferences.finishedOnboarding = false }
                    .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            }
            if p.appleUserID != nil {
                settingRow("Sign out") {
                    Button("Sign out") {
                        session.preferences.appleUserID = nil
                        session.toasts.show(message: "Signed out")
                    }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            }
        }
    }
}

/// The back link on Settings and in the welcome (the prototype's `.sy-back`: accent, 600 13).
struct BackLink: View {
    let label: String
    let action: () -> Void
    init(_ label: String, action: @escaping () -> Void) { self.label = label; self.action = action }
    var body: some View { MiraBackLink(label, action: action) }
}

/// The one style for a card's explanation line (the prototype's `.sy-help`: 12.5 sub), and a
/// quieter one for the small print under a control (designer 9).
extension Text {
    func settingsHelp(quiet: Bool = false) -> some View {
        self.font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(quiet ? MiraTheme.faint : MiraTheme.sub)
            .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
    }
}

/// One settings line: a title (and a quiet line under it) with its control at the right.
@MainActor func settingRow<C: View>(_ title: String, _ sub: String = "", @ViewBuilder control: () -> C) -> some View {
    // The title and its control share a line while both fit whole, else the control goes under
    // the title; the quiet line runs the whole width under them.
    VStack(alignment: .leading, spacing: 1) {
        TitleRow(spacing: 12) {
            Text(title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
        } trailing: {
            control()
        }
        if !sub.isEmpty { Text(sub).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true) }
    }
    .frame(minHeight: 44)
}

/// A label and its time on one line (5.54). The label wraps beside the time rather than the
/// time dropping under it: the measured one-line-or-two row (TitleRow) put Apple's time button
/// on its own line on every iPhone and iPad, leaving a gap.
@MainActor func settingTimeRow<C: View>(_ title: String, @ViewBuilder control: () -> C) -> some View {
    HStack(alignment: .center, spacing: 12) {
        Text(title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        control().fixedSize()
    }
    .frame(minHeight: 44)
}

/// Themes: light or dark, four papers for each, and an accent of your own.
struct ThemeSettings: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var pickingAccent = false
    @State private var confirmReset = false
    var body: some View {
        let p = session.preferences
        SettingsCard(title: "Appearance") {
            MiraSegment([.init(Preferences.Appearance.light, "Light", icon: .sun), .init(.dark, "Dark", icon: .moon), .init(.auto, "Match your device")],
                        selection: session.pref(\.appearance))
        }
        SettingsCard(title: "Light") {
            swatches(dark: false, chosen: p.lightTheme ?? "studio")
        }
        SettingsCard(title: "Dark") {
            swatches(dark: true, chosen: p.darkTheme ?? "ink")
        }
        SettingsCard(title: "Make it yours") {
            let custom = p.accentHex.map { h in !MiraPalette.accents.contains { $0.hex == h } } ?? false
            custRow("Accent") {
                accentDot(nil, label: "Theme accent", on: p.accentHex == nil)
                ForEach(MiraPalette.accents, id: \.hex) { a in accentDot(a.hex, label: a.name, on: p.accentHex == a.hex) }
                Button { pickingAccent = true } label: {
                    ZStack {
                        Circle().fill(custom ? AnyShapeStyle(MiraPalette.color(p.accentHex ?? 0)) : AnyShapeStyle(Self.rainbow))
                        if custom { Circle().strokeBorder(MiraTheme.card, lineWidth: 2.5).padding(2) }
                        else { LineIcon(.plus, size: 10).foregroundStyle(.white) }
                    }
                    .frame(width: 28, height: 28)
                    .overlay(Circle().strokeBorder(custom ? MiraTheme.ink : .clear, lineWidth: 1.5))
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                }
                .buttonStyle(PressScale())
                .accessibilityLabel("Custom colour")
                .popover(isPresented: $pickingAccent) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your accent").font(MiraTheme.Fonts.serifItalic(20)).foregroundStyle(MiraTheme.ink)
                        ColorWheelPicker(hex: Binding(get: { session.preferences.accentHex ?? 0xD18A26 },
                                                      set: { session.preferences.accentHex = $0 }))
                    }
                    .padding(20)
                    .frame(maxWidth: 400)
                    .background(MiraTheme.card)
                    .presentationCompactAdaptation(.sheet)
                }
            }
            custRow("Paper") {
                ForEach(Array(MiraPalette.paperTones.enumerated()), id: \.offset) { i, t in
                    let on = (p.paperTone ?? 0) == i
                    Button { session.preferences.paperTone = i == 0 ? nil : i } label: {
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(t.light.isEmpty ? MiraTheme.paper : MiraPalette.color(t.light[0]))
                                .frame(width: 44, height: 30)
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(MiraTheme.line))
                                .padding(2)
                                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(on ? MiraTheme.ink : .clear, lineWidth: 1.5))
                            Text(t.name).font(MiraTheme.Fonts.serifItalic(13.5)).foregroundStyle(on ? MiraTheme.ink : MiraTheme.sub)
                        }
                    }
                    .buttonStyle(PressScale())
                    .accessibilityLabel("\(t.name) paper")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            // A live preview of where the accent shows (`.sy-cust-pv`).
            HStack(spacing: 12) {
                Chip("today", kind: .due)
                Button("Start") {}.buttonStyle(MiraButtonStyle(kind: .accent, small: true)).allowsHitTesting(false)
                    .accessibilityHidden(true)
                Text("→ the hardware store is on your walk").font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.accentInk)
                Spacer()
                if p.accentHex != nil || p.paperTone != nil {
                    Button("Reset") { confirmReset = true }
                        .font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.accentInk).buttonStyle(.plain)
                }
            }
            .padding(.top, 12)
            .overlay(alignment: .top) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
        }
        .sheet(isPresented: $confirmReset) {
            ConfirmSheet(title: "Back to the theme’s colours?", message: "Your accent and paper go back to the theme’s own.",
                         confirmLabel: "Reset") {
                let was = (session.preferences.accentHex, session.preferences.paperTone)
                session.preferences.accentHex = nil
                session.preferences.paperTone = nil
                session.show(Undo("Back to the theme’s colours") { [session] in
                    session.preferences.accentHex = was.0
                    session.preferences.paperTone = was.1
                })
            }
        }
    }

    static let rainbow = AngularGradient(colors: ([0xD18A26, 0xBE5F76, 0x7D63B0, 0x3C7891, 0x5F8A55, 0xD18A26] as [UInt32]).map { MiraPalette.color($0) }, center: .center)

    /// A label and its swatches, which wrap onto a new row when they run out of room.
    ///
    /// Not ViewThatFits with a scroll view: on an iPad Air that pair was laid out on SwiftUI's
    /// render thread while an animation ran, which ran these main-actor rows off the main
    /// thread and crashed after a few accent changes (Dec 18).
    private func custRow<C: View>(_ label: String, @ViewBuilder _ content: () -> C) -> some View {
        let side = sizeClass != .compact
        return Group {
            if side {
                HStack(alignment: .top, spacing: 14) {
                    Text(label).font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                        .frame(width: 60, alignment: .leading).padding(.top, 6)
                    FlowLayout(spacing: 10, rowSpacing: 10) { content() }
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text(label).font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                    FlowLayout(spacing: 10, rowSpacing: 10) { content() }
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func swatches(dark: Bool, chosen: String) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: sizeClass == .compact ? 2 : 4), spacing: 12) {
            ForEach(MiraPalette.themes.filter { $0.dark == dark }) { t in
                Button {
                    let was = dark ? session.preferences.darkTheme : session.preferences.lightTheme
                    guard t.id != (was ?? (dark ? "ink" : "studio")) else { return }
                    withAnimation(MiraTheme.Motion.pop) {
                        if dark { session.preferences.darkTheme = t.id } else { session.preferences.lightTheme = t.id }
                    }
                    // Says when it will show if the other look is on now.
                    let showing = session.preferences.appearance
                    let later = (dark && showing == .light) || (!dark && showing == .dark)
                    session.show(Undo("\(t.name) theme\(later ? (dark ? " · shows in dark" : " · shows in light") : "")") { [session] in
                        if dark { session.preferences.darkTheme = was } else { session.preferences.lightTheme = was }
                    })
                } label: {
                    VStack(spacing: 6) {
                        ZStack(alignment: .bottomTrailing) {
                            RoundedRectangle(cornerRadius: 12).fill(MiraPalette.color(t.swatch[0]))
                            RoundedRectangle(cornerRadius: 8).fill(MiraPalette.color(t.swatch[1]))
                                .overlay(alignment: .topLeading) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Circle().fill(MiraPalette.color(t.swatch[2])).frame(width: 9, height: 9)
                                        Capsule().fill(MiraPalette.color(dark ? 0xEDE6DC : 0x2A2420).opacity(0.5)).frame(width: 30, height: 3)
                                        Capsule().fill(MiraPalette.color(dark ? 0xEDE6DC : 0x2A2420).opacity(0.25)).frame(width: 20, height: 3)
                                    }
                                    .padding(8)
                                }
                                .padding(.leading, 14).padding(.top, 14)
                        }
                        .frame(height: 74)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(chosen == t.id ? MiraTheme.accent : MiraTheme.line, lineWidth: chosen == t.id ? 2.5 : 1))
                        .overlay(alignment: .topTrailing) {
                            if chosen == t.id {
                                LineIcon(.check, size: 11, weight: 2.2).foregroundStyle(Color.white)
                                    .frame(width: 22, height: 22).background(MiraTheme.accent, in: Circle())
                                    .padding(6)
                                    .transition(.scale.combined(with: .opacity))
                            }
                        }
                        .animation(MiraTheme.Motion.spring, value: chosen)
                        Text(t.name).font(MiraTheme.Fonts.inter(12.5).weight(chosen == t.id ? .semibold : .regular)).foregroundStyle(MiraTheme.ink)
                    }
                }
                .buttonStyle(PressScale())
                .accessibilityLabel("\(t.name) theme")
                .accessibilityAddTraits(chosen == t.id ? .isSelected : [])
            }
        }
    }

    private func accentDot(_ hex: UInt32?, label: String, on: Bool) -> some View {
        Button { session.preferences.accentHex = hex } label: {
            ZStack {
                if let hex { Circle().fill(MiraPalette.color(hex)) } else {
                    Circle().fill(AngularGradient(colors: MiraPalette.themes.map { MiraPalette.color($0.swatch[2]) } + [MiraPalette.color(MiraPalette.themes[0].swatch[2])], center: .center))
                }
                if on { Circle().strokeBorder(MiraTheme.card, lineWidth: 2.5).padding(2) }
            }
            .frame(width: 28, height: 28)
            .overlay(Circle().strokeBorder(on ? MiraTheme.ink : .clear, lineWidth: 1.5))
            .frame(width: 44, height: 44)
            .contentShape(Circle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// AI privacy: what Ask may read, and what always holds.
struct PrivacySettings: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @Environment(\.openPlace) private var openPlace
    private var keyOn: Bool { session.preferences.claudeKeyOn && connections?.claude.hasKey == true }
    var body: some View {
        let p = session.preferences
        SettingsCard(title: "What Ask may read", meta: "\(1 + (p.askReadsNotes ? 1 : 0) + (p.askReadsPeople ? 1 : 0)) of 3") {
            settingRow("Tasks and events", "Titles, times and projects") { Text("always").font(MiraTheme.Fonts.hand(17)).wholeLetters().foregroundStyle(MiraTheme.pencil) }
            SwitchRow(title: "Notes", detail: "Typed and parsed notes", isOn: session.pref(\.askReadsNotes))
            SwitchRow(title: "People", detail: "Names, birthdays and what mentions them", isOn: session.pref(\.askReadsPeople))
        }
        SettingsCard(title: "Always") {
            ForEach([keyOn
                     ? "Your Claude key is on: the text for Ask, unclear lines and Plan my day goes to Anthropic. What's switched off above never does."
                     : "Answers are worked out on this device. Nothing goes to a server.",
                     "Nothing is used to train models.",
                     "Your data lives on your devices and in your iCloud.",
                     "Every change Mira makes is listed, with Undo."], id: \.self) { t in
                HStack(alignment: .top, spacing: 8) {
                    LineIcon(.check, size: 13).foregroundStyle(MiraTheme.accentInk).padding(.top, 2)
                    Text(t).font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.ink)
                }
            }
            // Opens the list of what Mira did, not the Ask tab (build 13, 3.5).
            Button("What Mira did") { session.pendingAskLog = true; openPlace(.ask) }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
        }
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
    var dot: Color? = nil
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
            // Always side by side: the words wrap beside the switch, which keeps its own width, so
            // it never runs past the edge. Choosing by the words' one-line width put the switch
            // under any row with a long line, as Sample day (build 14 review).
            HStack(alignment: .center, spacing: 10) {
                words.frame(maxWidth: .infinity, alignment: .leading)
                knob.fixedSize()
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }

    private var words: some View {
        HStack(spacing: 10) {
            if let dot { Circle().fill(dot).frame(width: 10, height: 10) }
            // One row style for all of Settings (designer 1): serif 16 title, 12 pt line.
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail { Text(detail).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true) }
            }
        }
    }

    /// The shared switch's drawing (MiraDesign), the one the notebook's More uses too.
    private var knob: some View { MiraSwitchKnob(isOn: isOn) }
}

extension MiraSession {
    /// A binding into the preferences, for settings rows.
    func pref<T>(_ key: WritableKeyPath<Preferences, T>) -> Binding<T> {
        Binding(get: { self.preferences[keyPath: key] }, set: { self.preferences[keyPath: key] = $0 })
    }
}

// MARK: - Pages


struct RitualSettings: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    /// Saves awake hours. Nudge quiet hours follow them at plan time (quiet is when you're
    /// asleep) unless she set her own, so nothing is copied here.
    private func setAwake(start: Int? = nil, end: Int? = nil) {
        let now = session.preferences.awake
        let next = AwakeHours(start: start ?? now.start, end: end ?? now.end)
        session.preferences.awakeStart = next.start
        session.preferences.awakeEnd = next.end
        Task { await connections?.nudges?.replan() }
        connections?.refresh()
    }

    var body: some View {
        let p = session.preferences
        SettingsCard(title: "Your day") {
            SwitchRow(title: "Start the day", detail: "A morning card to set an intention", isOn: session.pref(\.startRitual))
            if p.startRitual {
                settingTimeRow("Start at") { MiraTimePicker(minute: Binding(get: { session.preferences.startAt }, set: { session.preferences.startMinute = $0 }), noneLabel: nil, style: .compact) }
            }
            SwitchRow(title: "Close out", detail: "Open tasks move to tomorrow", isOn: session.pref(\.closeRitual))
            if p.closeRitual {
                settingTimeRow("Close out at") { MiraTimePicker(minute: Binding(get: { session.preferences.closeAt }, set: { session.preferences.closeMinute = $0 }), noneLabel: nil, style: .compact) }
            }
            PencilNote(p.closeRitual ? "your evening: close out \(Labels.time(minute: p.closeAt))" : "no close-out card", size: 18)
        }
        // The notifications use these too, so they're planned again.
        .onChange(of: [p.startRitual ? p.startAt : -1, p.closeRitual ? p.closeAt : -1]) {
            Task { await connections?.nudges?.replan() }
            connections?.refresh()
        }
        SettingsCard(title: "When are you usually awake?", meta: "\(Labels.time(minute: p.awake.start)) to \(Labels.time(minute: p.awake.end))") {
            Text("Mira plans free time and nudges inside these hours and keeps the rest quiet. Late nights are fine: 10 PM to 4 AM works too.")
                .settingsHelp()
            settingTimeRow("Up from") { MiraTimePicker(minute: Binding(get: { session.preferences.awake.start }, set: { setAwake(start: $0 ?? 7 * 60) }), noneLabel: nil, style: .compact) }
            settingTimeRow("Winding down at") { MiraTimePicker(minute: Binding(get: { session.preferences.awake.end }, set: { setAwake(end: $0 ?? 23 * 60) }), noneLabel: nil, style: .compact) }
            PencilNote(p.awake.overnight ? "a night owl: your day runs past midnight" : "awake \(p.awake.length / 60) hours", size: 18)
        }
        SettingsCard(title: "Your week") {
            settingRow("Week starts on") {
                MiraSegment([.init(Weekday.monday, "Mon"), .init(.sunday, "Sun"), .init(.saturday, "Sat")],
                            selection: session.pref(\.weekStart), small: true)
            }
            SwitchRow(title: "Weekly reset", detail: "Look back, move what's open, plan the next week",
                      isOn: Binding(get: { session.preferences.resetOn != false }, set: { session.preferences.resetOn = $0 }))
            if session.preferences.resetOn != false {
                // Its own line under the label: seven days don't fit beside it on an iPhone.
                VStack(alignment: .leading, spacing: 8) {
                    Text("Reset on").font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                    ResetDayPicker()
                }
                .padding(.vertical, 4)
            }
        }
        // Build 13, 3.4: the old "Time zone & travel" page had no controls; its one line lives here.
        let tz = TimeZone.current
        SettingsCard(title: "Time zone", meta: tz.abbreviation() ?? "") {
            Text(Self.timeZoneLine(tz.localizedName(for: .generic, locale: .current) ?? tz.identifier)).settingsHelp()
        }
    }

    /// "Pacific Time, set by your device. Times stay as you wrote them, wherever you are."
    static func timeZoneLine(_ zone: String) -> String {
        "\(zone), set by your device. Times stay as you wrote them, wherever you are."
    }
}

struct NotebookSettings: View {
    @Environment(MiraSession.self) private var session
    /// Finger writing on the iPad page: this device only (build 14, 5.68).
    @AppStorage(FingerWriting.key) private var fingerWriting = false
    var body: some View {
        let p = session.preferences
        SettingsCard(title: "Paper") {
            HStack(spacing: 12) {
                ForEach(Preferences.Paper.allCases, id: \.self) { paper in
                    Button { session.preferences.paper = paper } label: {
                        VStack(spacing: 6) {
                            ZStack(alignment: .topLeading) {
                                RoundedRectangle(cornerRadius: 10).fill(MiraTheme.cardWarm)
                                PaperSwatchPattern(paper: paper).clipShape(RoundedRectangle(cornerRadius: 10))
                                Text("wfh, yoga").font(MiraTheme.Fonts.hand(15)).wholeLetters().foregroundStyle(MiraTheme.Settings.handInk).padding(.leading, 12).padding(.top, 13)
                            }
                            .frame(height: 78)
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(p.paper == paper ? MiraTheme.accent : MiraTheme.line, lineWidth: p.paper == paper ? 2.5 : 1))
                            Text(paper.word).font(MiraTheme.Fonts.inter(12.5).weight(p.paper == paper ? .semibold : .regular)).foregroundStyle(MiraTheme.ink)
                        }
                    }
                    .buttonStyle(PressScale())
                    .accessibilityLabel("\(paper.word) paper")
                }
            }
        }
        SettingsCard(title: "Pages") {
            settingRow("Scroll or flip", "Flip turns pages from the corner") {
                MiraSegment([.init("scroll", "Scroll"), .init("flip", "Flip")],
                            selection: Binding(get: { p.pageFlow ?? "flip" }, set: { session.preferences.pageFlow = $0 }), small: true)
            }
            // Only the iPad's notebook bar changes sides (Q32).
            if Device.isPad {
                settingRow("Handedness", "Tools sit on the other side") {
                    MiraSegment([.init(Preferences.Handedness.left, "Left"), .init(.right, "Right")], selection: session.pref(\.handedness), small: true)
                }
                SwitchRow(title: FingerWriting.switchLabel, detail: "Off: only Apple Pencil writes, so a resting hand doesn’t. On this iPad only",
                          isOn: $fingerWriting)
            }
        }
        SettingsCard(title: "Mira’s marks", meta: p.showMarks ? "shown" : "hidden") {
            SwitchRow(title: "Show pencil marks", detail: "Notes in the margin after Parse", isOn: session.pref(\.showMarks))
            HStack(spacing: 14) {
                Text("water the plants!!").font(MiraTheme.Fonts.hand(20)).wholeLetters().foregroundStyle(MiraTheme.Settings.handInk)
                if p.showMarks { PencilNote("← the garden shop is on your walk", size: 17).transition(.opacity) }
            }
            .animation(MiraTheme.Motion.ease, value: p.showMarks)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.cardWarm, in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

/// The paper's rules or dots, for the paper choice.
struct PaperSwatchPattern: View {
    let paper: Preferences.Paper
    var body: some View {
        Canvas { ctx, size in
            switch paper {
            case .lined:
                var y: CGFloat = 26
                while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.8)), with: .color(MiraTheme.rule)); y += 14 }
                ctx.fill(Path(CGRect(x: 8, y: 0, width: 0.8, height: size.height)), with: .color(MiraTheme.margin.opacity(0.5)))
            case .dot:
                var y: CGFloat = 8
                while y < size.height {
                    var x: CGFloat = 8
                    while x < size.width { ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.6, height: 1.6)), with: .color(MiraTheme.ruleDot)); x += 10 }
                    y += 10
                }
            case .grid:
                var y: CGFloat = 12
                while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.6)), with: .color(MiraTheme.rule)); y += 12 }
                var x: CGFloat = 12
                while x < size.width { ctx.fill(Path(CGRect(x: x, y: 0, width: 0.6, height: size.height)), with: .color(MiraTheme.rule)); x += 12 }
            case .plain: break
            }
        }
    }
}

struct NudgeSettingsPage: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?

    /// Quiet hours of her own: from now on they no longer follow the awake hours.
    private func setQuiet(start: Int, end: Int) {
        settings.quietStart = start
        settings.quietEnd = end
        settings.ownQuietHours = true
    }

    /// The prototype's outlined serif − and + (`.sy-ink-b`), with a 44 pt hit area.
    private func stepButton(_ sign: String, label: String, disabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(sign).font(MiraTheme.Fonts.serif(20)).foregroundStyle(MiraTheme.sub)
                .frame(width: 24, height: 24)
                .overlay(Circle().stroke(MiraTheme.line, lineWidth: 1))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScale()).accessibilityLabel(label).disabled(disabled)
    }
    @State private var settings = NudgePreferences.load()
    @State private var access: NudgeAccess?

    /// iOS's own question, from the top line's "Turn on" while Mira hasn't asked yet.
    private func askForNudges() {
        Task {
            _ = await connections?.nudges?.scheduler.requestAccess()
            access = await connections?.nudges?.scheduler.access()
        }
    }
    private var nudgesAllowed: Bool { if case .on = access { true } else { access == nil } }

    var body: some View {
        let quiet = NudgePreferences.effective(settings, session.preferences)
        // Off in iOS: said first, with the way to turn it on, not at the bottom behind the tab bar (5.53).
        // Not asked yet reads the same, and its "Turn on" asks iOS (build 14 review, 5.53).
        switch access {
        case .off: NotificationsOffCard()
        case .notAsked: NotificationsOffCard(ask: askForNudges)
        default: EmptyView()
        }
        SettingsCard(title: "Quiet hours", meta: "\(Labels.time(minute: quiet.quietStart))–\(Labels.time(minute: quiet.quietEnd))") {
            Text("Set from when you're usually awake (Settings › Planner). Change them here if you'd like them different.")
                .settingsHelp()
            settingTimeRow("Quiet from") { MiraTimePicker(minute: Binding(get: { quiet.quietStart }, set: { setQuiet(start: $0 ?? 22 * 60, end: quiet.quietEnd) }), noneLabel: nil, style: .compact) }
            settingTimeRow("Quiet until") { MiraTimePicker(minute: Binding(get: { quiet.quietEnd }, set: { setQuiet(start: quiet.quietStart, end: $0 ?? 7 * 60) }), noneLabel: nil, style: .compact) }
        }
        SettingsCard(title: "Daily maximum") {
            HStack(spacing: 6) {
                Text("Up to").font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                stepButton("−", label: "Fewer", disabled: settings.dailyMaximum <= 1) { settings.dailyMaximum = max(1, settings.dailyMaximum - 1) }
                Text("\(settings.dailyMaximum)").font(MiraTheme.Fonts.serif(26)).foregroundStyle(MiraTheme.ink).contentTransition(.numericText())
                    .frame(minWidth: 28)
                stepButton("+", label: "More", disabled: settings.dailyMaximum >= 12) { settings.dailyMaximum = min(12, settings.dailyMaximum + 1) }
                Text(settings.dailyMaximum == 1 ? "nudge a day" : "nudges a day").font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
            }
            .animation(MiraTheme.Motion.pop, value: settings.dailyMaximum)
            .sensoryFeedback(.selection, trigger: settings.dailyMaximum)
        }
        SettingsCard(title: "Nudges") {
            // The switches wait, dimmed, until nudges are allowed; the ask is the page's top line.
            Group {
                SwitchRow(title: "Reminders", detail: "Before timed tasks and events", isOn: kind(.reminder))
                SwitchRow(title: "Pacing", detail: "When a project with a deadline falls behind", isOn: kind(.pacing))
                SwitchRow(title: "Resurfacing", detail: "Old things in Anytime", isOn: kind(.resurfacing))
            }
            .opacity(nudgesAllowed ? 1 : 0.45)
            // Greyed means off: they can't be switched until nudges are allowed (5.53).
            .disabled(!nudgesAllowed)
            // The real answer, read from iOS each time the page shows or Mira comes back.
            switch access {
            case .on:
                OffInSettings(text: "Nudges are on. To turn them off, use Settings › Mira › Notifications.",
                              mac: "Nudges are on. To turn them off, use System Settings › Notifications › Mira.",
                              macURL: OffInSettings.notificationsPage)
            case .off, .notAsked, nil:
                EmptyView()
            }
            HStack(alignment: .top, spacing: 10) {
                Orb(size: 22, breathes: false)
                VStack(alignment: .leading, spacing: 2) {
                    Text("MIRA · NOW").font(MiraTheme.Fonts.inter(9.5).weight(.semibold)).tracking(1.2).foregroundStyle(MiraTheme.faint)
                    Text("Walk at 5:30 closes your steps. The garden shop is on the way.").font(MiraTheme.Fonts.inter(13)).foregroundStyle(MiraTheme.ink)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 14))
            .accessibilityLabel("A nudge looks like this")
        }
        SettingsCard(title: "Start the day and Close out") {
            let p = session.preferences
            let now = settings.notifiedRituals(p)
            if p.startRitual || p.closeRitual {
                SwitchRow(title: "Also notify me", detail: settings.ritualNotifyLine(p),
                          isOn: Binding(get: { now.start || now.close }, set: { settings.setNotifiesRituals($0) }))
                Text("Their times are in Settings › Planner.").settingsHelp()
            } else {
                Text("Start the day and Close out are off in Settings › Planner.").settingsHelp()
            }
            Text("Never in quiet hours, and not counted in the daily maximum.")
                .settingsHelp()
        }
        SettingsCard(title: "Mira noticed") {
            Text("One line on Today, on days something stands out. Every number in it comes from what you logged.")
                .settingsHelp()
            ForEach(Noticing.Kind.allCases, id: \.self) { k in
                SwitchRow(title: k.label, detail: nil, isOn: Binding(
                    get: { !settings.noticedOffKinds.contains(k) },
                    set: { on in if on { settings.noticedOffKinds.remove(k) } else { settings.noticedOffKinds.insert(k) } }))
            }
            SwitchRow(title: "Also as a notification", detail: "At 12:30, never in quiet hours", isOn: kind(.noticed))
        }
        .onChange(of: settings) { _, new in
            if let nudges = connections?.nudges { nudges.settings = new } else { NudgePreferences.save(new) }
            connections?.refresh()
        }
        .task(id: connections?.revision) { access = await connections?.nudges?.scheduler.access() ?? .notAsked }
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
        let shownCount = connections.map { c in
            c.calendar.hasAccess ? session.queries.shownCalendarCount(among: c.calendar.calendars().map(\.id)) : 0
        } ?? 0
        SettingsCard(title: "Calendars", meta: connections?.calendar.hasAccess == true ? "\(shownCount) shown" : "") {
            if let connections, connections.calendar.hasAccess {
                let _ = hidden
                CalendarSwitchList()
            } else {
                Text("Show your calendar events beside your plans. Mira never copies them.")
                    .settingsHelp()
                ConnectCalendarButton()
            }
        }
        let asked = connections?.healthConnected == true
        // Connected only once Health has given a value: it never says if she declined (architect 9).
        let health = asked && connections?.healthReading == true
        if connections?.health.isAvailable == false {
            // The Mac has no Health: no button that does nothing (architect 4).
            SettingsCard(title: "Apple Health", meta: "on iPhone") {
                Text("Health comes from your iPhone. Trackers that use it fill in there.")
                    .settingsHelp()
            }
        } else {
        SettingsCard(title: "Apple Health", meta: health ? "connected" : asked ? "asked" : "off") {
            Text("Steps, sleep and mindful minutes for your trackers. Read only, never stored.")
                .settingsHelp()
            if asked && !health {
                Text("Mira reads what Health shares. Nothing has come through yet; check the Health app › Sharing › Apps › Mira.")
                    .settingsHelp(quiet: true)
                    .fixedSize(horizontal: false, vertical: true)
            } else if health {
                // The prototype's `.sy-health`: what Mira reads, ticked.
                HStack(spacing: 6) {
                    ForEach(Array(["steps", "sleep", "mindful"].enumerated()), id: \.element) { i, word in
                        Chip(word, kind: .due, icon: .check).miraEntrance(delay: Double(i) * 0.08)
                    }
                }
                Text("To change what Mira can read, open the Health app › Sharing › Apps › Mira.")
                    .settingsHelp(quiet: true)
                if connections?.healthHasMore == true {
                    // Mira learned to read more (exercise, water, heart rate…) after she connected.
                    Button("Allow exercise, water and more") { Task { await connections?.connectHealth() } }
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                }
            } else {
                Button("Allow Health") { Task { await connections?.connectHealth() } }
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            }
        }
        .task { await connections?.refreshHealth() }
        }
        if let sky = connections?.sky {
            SettingsCard(title: "Weather", meta: sky.canRead ? "on" : "off") {
                Text("The weather and sunset on Today, from your rough location. Your location stays on this device.")
                    .settingsHelp()
                if sky.canRead {
                    Text("To turn it off, open Settings › Privacy › Location Services › Mira.")
                        .settingsHelp(quiet: true)
                } else if sky.wasRefused {
                    OffInSettings(text: "Location is off for Mira. Turn it on in Settings › Mira › Location.",
                                  mac: "Location is off for Mira. Turn it on in System Settings › Privacy & Security › Location Services.",
                                  pane: "Privacy_LocationServices")
                } else {
                    Button("Show the weather") { Task { await connections?.connectSky() } }
                        .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                }
            }
        }
        SettingsCard(title: "Cover sources") {
            Text("Covers and search come from Open Library for books, TMDB for films and shows, and others for games, anime and music. Only your search words are sent.")
                .settingsHelp()
        }
    }
}

struct AskSettings: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    private var keyOn: Bool {
        let _ = connections?.claude.revision
        return session.preferences.claudeKeyOn && connections?.claude.hasKey == true
    }
    var body: some View {
        let p = session.preferences
        // One way, so a sentence, not a lone radio button with nothing to choose (5.55).
        SettingsCard(title: "Where Mira thinks") {
            Text(Self.whereWords(keyOn: keyOn))
                .font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        SettingsCard(title: "Proactivity") {
            // Two choices: "Hands-on" did what Helpful does, so it is hidden (build 13, 3.3).
            MiraSegment(Preferences.proactivityChoices.map { MiraSegment<Preferences.Proactivity>.Option($0, $0.word) },
                        selection: Binding(get: { session.preferences.proactivityLevel }, set: { level in
                            session.preferences.proactivity = level
                            // Quiet really is reminders only: the nudge planner reads it.
                            if let coordinator = connections?.nudges {
                                var s = coordinator.settings
                                s.remindersOnly = level == .quiet
                                coordinator.settings = s
                            } else {
                                var s = NudgePreferences.load()
                                s.remindersOnly = level == .quiet
                                NudgePreferences.save(s)
                            }
                        }))
            VStack(alignment: .leading, spacing: 4) {
                Text(example.0).font(MiraTheme.Fonts.inter(12.5).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                // Marked as an example, and about nothing she never wrote (5.55).
                Text("For example").font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                PencilNote(example.1, size: 18)
            }
            .id(p.proactivityLevel)
            .transition(.opacity)
        }
        if let claude = connections?.claude { ClaudeKeyCard(account: claude) }
    }

    private var example: (String, String) {
        switch session.preferences.proactivityLevel {
        case .quiet: return ("Reminders only", "Yoga at 6:15.")
        case .gentle, .chatty: return ("Reminders, pacing, and Plan my day when today's too full", "Walk at 5:30 closes your steps.")
        }
    }

    static func whereWords(keyOn: Bool) -> String {
        keyOn
            ? "Mira thinks with your Claude key for Ask, unclear lines and Plan my day. She still answers from your own data, every number is hers, and anything that goes wrong falls back to this device."
            : "Mira thinks on this device: private and offline. She answers from your own data, and Apple Intelligence only rewords answers where this device has it."
    }
}

/// Trash: what was deleted, each with Restore, and Empty trash. Under it, tasks let go before
/// build 13 ("Let go" hid a task without deleting it), each with Put back; Empty trash never takes
/// those (build 13, 1.5).
struct TrashSettings: View {
    @Environment(MiraSession.self) private var session
    @State private var confirmEmpty = false
    @State private var showAllTrash = false
    @State private var showAllLetGo = false

    var body: some View {
        let _ = session.revision
        let trash = session.queries.trashAll()
        let letGo = session.queries.letGoEarlier()
        // The page is already titled Trash: the card needs no second one (5.56).
        SettingsCard(title: "") {
            if trash.isEmpty {
                Text("Trash is empty.").settingsHelp()
            }
            ForEach(showAllTrash ? trash : Array(trash.prefix(5))) { thing in
                TitleRow(spacing: 8) {
                    Text(thing.title).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink).lineLimit(2)
                } meta: {
                    if let what = thing.what {
                        Text(what).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                    }
                } trailing: {
                    Button("Restore") { session.perform { $0.restore(thing) } }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                }
            }
            if trash.count > 5 && !showAllTrash {
                Button("+\(trash.count - 5) more") { withAnimation(MiraTheme.Motion.ease) { showAllTrash = true } }
                    .buttonStyle(MiraButtonStyle(kind: .link, small: true))
            }
            if !trash.isEmpty {
                Button("Empty trash") { confirmEmpty = true }.buttonStyle(MiraButtonStyle(kind: .danger, small: true))
                    .sheet(isPresented: $confirmEmpty) {
                        ConfirmSheet(title: "Empty the trash?",
                                     message: "\(trash.count) \(trash.count == 1 ? "item" : "items") will be gone for good.",
                                     confirmLabel: "Empty trash") { session.emptyTrash() }
                    }
            }
        }
        if !letGo.isEmpty {
            SettingsCard(title: "Let go earlier", meta: "\(letGo.count)") {
                Text("Tasks you let go before Mira had Delete. They stay here until you put them back.").settingsHelp()
                ForEach(showAllLetGo ? letGo : Array(letGo.prefix(5))) { e in
                    TitleRow(spacing: 8) {
                        Text(e.title).font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink).lineLimit(2)
                    } meta: {
                        if let p = e.project {
                            Text(p.title).font(MiraTheme.Fonts.inter(11.5)).foregroundStyle(MiraTheme.faint)
                        }
                    } trailing: {
                        Button("Put back") { session.perform { $0.bringBack(e) } }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                    }
                }
                if letGo.count > 5 && !showAllLetGo {
                    Button("+\(letGo.count - 5) more") { withAnimation(MiraTheme.Motion.ease) { showAllLetGo = true } }
                        .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
            }
        }
    }
}

/// Notifications › off in iOS, or not asked yet: one line and its "Turn on" at the top of the
/// page (5.53). Not asked, "Turn on" asks iOS; off, it opens Mira's page in Settings.
struct NotificationsOffCard: View {
    static let words = "Notifications are off for Mira"
    var ask: (() -> Void)? = nil
    @Environment(\.openURL) private var openURL
    var body: some View {
        SettingsCard(title: "") {
            TitleRow(spacing: 12) {
                Text(Self.words).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            } trailing: {
                Button("Turn on") {
                    if let ask { ask(); return }
                    #if os(iOS)
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    #elseif os(macOS)
                    if let url = URL(string: OffInSettings.notificationsPage) { openURL(url) }
                    #endif
                }
                .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
            }
        }
    }
}

struct DataSettings: View {
    @Environment(MiraSession.self) private var session
    @Environment(Connections.self) private var connections: Connections?
    @State private var importing = false
    @State private var exportURL: URL?
    @State private var exporting = false
    @State private var confirmText = ""
    @State private var showDelete = false
    @State private var choosingNebula = false
    @State private var nebulaFile: NebulaFile?
    @State private var choosingMira = false
    @State private var miraFile: NebulaFile?
    @State private var confirmNebula = false

    struct NebulaFile: Identifiable { let url: URL; var id: URL { url } }

    /// Import from Nebula's line once a backup is in: where the routines repair is (5.13).
    static let nebulaAgainWords = "Choose the same backup again to bring in what’s new and fix routines and task order from an earlier import."
    static let removeNebulaTitle = "Remove Nebula’s things"

    var body: some View {
        let _ = session.revision
        // Three cards, in the order she'd want them (build 14, 5.14): back up, bring things in,
        // and Remove at the bottom, never between two imports.
        SettingsCard(title: "Back up") {
            dataRow("Back up Mira", detail: "Everything in Mira as one file, except Trash and settings. Import a Mira file brings it back.") {
                backupButton
            }
        }
        SettingsCard(title: "Bring things in") {
            dataRow("Import a Mira file", detail: "A backup, or a file you wrote by hand or with Claude. You see it all before anything changes.") {
                Button("Choose a file") { choosingMira = true }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            }
            // The repair is found here, in words, not only on the review's button (5.13).
            dataRow("Import from Nebula", detail: session.queries.hasNebulaImport() ? Self.nebulaAgainWords : "Your Nebula backup, filed into its places. Nothing changes until you tap Import.") {
                Button("Choose a file") { choosingNebula = true }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            }
            dataRow("Import a list", detail: "A text or CSV file, one thing per line. Lines wait in Inbox for you to sort.") {
                Button("Choose a file") { importing = true }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            }
        }
        .fileImporter(isPresented: $choosingMira, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): miraFile = NebulaFile(url: url)
            case .failure: session.toasts.show(message: "Mira couldn't open that file. Try choosing it again.")
            }
        }
        .sheet(item: $miraFile) { file in
            ImportSheet(kind: .mira, url: file.url, chooseAgain: {
                Task { try? await Task.sleep(for: .milliseconds(450)); choosingMira = true }
            })
        }
        // A backup made before a change would leave the change out.
        .onChange(of: session.revision) { exportURL = nil }
        .fileImporter(isPresented: $choosingNebula, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): nebulaFile = NebulaFile(url: url)
            case .failure: session.toasts.show(message: "Mira couldn't open that file. Try choosing it again.")
            }
        }
        .sheet(item: $nebulaFile) { file in
            ImportSheet(kind: .nebula, url: file.url, chooseAgain: {
                Task { try? await Task.sleep(for: .milliseconds(450)); choosingNebula = true }
            })
        }
        #if DEBUG
        // UI tests: -MiraNebulaFile <path> opens the import on that file (no Files picker).
        .task {
            if let path = UserDefaults.standard.string(forKey: "MiraNebulaFile"), nebulaFile == nil {
                nebulaFile = NebulaFile(url: URL(fileURLWithPath: path))
            }
            // -MiraFile <path> opens the Mira file's review the same way.
            if let path = UserDefaults.standard.string(forKey: "MiraFile"), miraFile == nil, nebulaFile == nil {
                miraFile = NebulaFile(url: URL(fileURLWithPath: path))
            }
        }
        #endif
        if session.queries.sampleLeft(session.preferences.sampleIDs) > 0 {
            // The same action, words and count as Today's sample card: it clears at once, with Undo.
            let n = session.queries.sampleThingsLeft(session.preferences.sampleIDs)
            SettingsCard(title: "Sample") {
                Text("\(n == 1 ? "1 sample thing" : "\(n) sample things") from the welcome. Clearing takes away only those, and Undo brings them back.")
                    .settingsHelp()
                Button("Clear the sample") { SampleCard.clear(session) }
                    .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
            }
        }
        #if DEBUG
        SampleDayCard()
        #endif
        SettingsCard(title: "Remove") {
            if session.queries.hasNebulaImport() {
                let going = session.queries.nebulaRemoval(made: session.preferences.nebulaMade)
                if !going.isEmpty {
                    // A short title, so the button stays beside it (5.15).
                    dataRow(Self.removeNebulaTitle, detail: "Things you added yourself stay.") {
                        Button("Remove") { confirmNebula = true }.buttonStyle(MiraButtonStyle(kind: .danger, small: true))
                    }
                    .sheet(isPresented: $confirmNebula) {
                        ConfirmSheet(title: "Remove Nebula’s things?", message: going.words, confirmLabel: "Remove") {
                            session.perform { $0.removeNebulaImport(made: session.preferences.nebulaMade) }
                        }
                    }
                }
            }
            dataRow("Delete everything", detail: "Removes all your data from this device and iCloud, with your name, settings and Claude key. This can't be undone.") {
                Button("Delete…") { showDelete = true }.buttonStyle(MiraButtonStyle(kind: .danger, small: true))
                    .accessibilityLabel("Delete everything…")
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .commaSeparatedText, .text]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard let text = (try? String(contentsOf: url, encoding: .utf8)) ?? (try? String(contentsOf: url, encoding: .isoLatin1)),
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                session.toasts.show(message: "Mira couldn't read that file. Export it as text or CSV and try again.")
                return
            }
            let (_, undo) = session.commands.importLines(text, csv: url.pathExtension.lowercased() == "csv")
            session.show(undo)
        }
        .sheet(isPresented: $showDelete, onDismiss: { confirmText = "" }) {
            // Scrolls and sizes to its content, so it fits at every text size (UI expert 8).
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Delete everything?").font(MiraTheme.Fonts.title).foregroundStyle(MiraTheme.ink)
                    let n = session.queries.everythingCount()
                    Text(Self.deleteWords(things: n.things, pages: n.pages))
                        .settingsHelp()
                        .fixedSize(horizontal: false, vertical: true)
                    dataRow("Back up first", detail: "Everything as one file. Import a Mira file brings it back later.") {
                        backupButton
                    }
                    Text("Type delete to confirm.").font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.sub)
                    PlainField(placeholder: "delete", text: $confirmText)
                    ViewThatFits(in: .horizontal) {
                        HStack { keepButton; Spacer(); deleteButton }
                        VStack(alignment: .leading, spacing: 10) { keepButton; deleteButton }
                    }
                }
                .padding(24)
            }
            .background(MiraTheme.paper)
            .presentationDetents([.medium, .large])
        }
    }

    static func deleteWords(things: Int, pages: Int) -> String {
        var parts: [String] = []
        if things > 0 { parts.append(things == 1 ? "1 thing" : "\(things) things") }
        if pages > 0 { parts.append(pages == 1 ? "1 notebook page" : "\(pages) notebook pages") }
        let what = parts.isEmpty ? "" : "This removes \(parts.joined(separator: " and ")), "
        return what.isEmpty
            ? "This removes your name, settings and Claude key from this device and iCloud. It can't be undone."
            : what + "with your name, settings and Claude key, from this device and iCloud. It can't be undone."
    }

    private var keepButton: some View {
        Button("Keep my data") { showDelete = false }
            .buttonStyle(MiraButtonStyle(kind: .dark)).keyboardShortcut(.cancelAction)
    }

    private var deleteButton: some View {
        Button("Delete everything") {
            session.deleteEverything()
            connections?.claude.remove()
            // Nudges back to how they start, planned again; calendars read again (all off now).
            connections?.nudges?.settings = NudgeSettings()
            connections?.refresh()
            showDelete = false
            session.toasts.show(message: "Everything deleted")
        }
        .buttonStyle(MiraButtonStyle(kind: .danger))
        .disabled(confirmText.lowercased() != "delete")
    }

    /// One row of the Export and import card: a serif title, a small line, its action.
    private func dataRow<A: View>(_ title: String, detail: String, @ViewBuilder action: () -> A) -> some View {
        // As settingRow: the action beside the title while both fit whole, the line under them.
        VStack(alignment: .leading, spacing: 2) {
            TitleRow(spacing: 12) {
                Text(title).font(MiraTheme.Fonts.serif(16)).foregroundStyle(MiraTheme.ink)
            } trailing: {
                action()
            }
            Text(detail).font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.sub).fixedSize(horizontal: false, vertical: true)
        }
        .frame(minHeight: 44)
    }

    /// Makes the backup, then offers it to share or save. A new change makes it stale, so it's made again.
    @ViewBuilder
    private var backupButton: some View {
        if let exportURL {
            ShareLink(item: exportURL) { Text("Share the file") }.buttonStyle(MiraButtonStyle(kind: .soft, small: true))
        } else {
            Button(exporting ? "Making it…" : "Make the file", action: makeBackup)
                .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                .disabled(exporting)
        }
    }

    private func makeBackup() {
        guard !exporting else { return }
        exporting = true
        // Everything she has changed is in the store first, then a context of its own reads it
        // off the main thread: a planner full of handwriting is many MB.
        try? session.commands.context.save()
        let container = session.commands.context.container, day = session.today, revision = session.revision
        Task {
            defer { exporting = false }
            do {
                let url = try await MiraBackup.write(from: container, day: day)
                guard session.revision == revision else { return }
                exportURL = url
                session.toasts.show(message: "Backed up · \(url.lastPathComponent)")
            } catch {
                session.toasts.show(message: "Couldn’t make the file. Try again.")
            }
        }
    }
}

#if DEBUG
/// Test builds only (never in a release build): open on the prototype's sample day, or see the
/// welcome again.
struct SampleDayCard: View {
    @Environment(MiraSession.self) private var session
    @State private var on = UserDefaults.standard.bool(forKey: "MiraPreviewWorld")
    @State private var changed = false

    var body: some View {
        SettingsCard(title: "Testing") {
            // The sample world's own day (a backup run opens on today), not a fixed date (W22).
            let day = PreviewWorld.today
            SwitchRow(title: "Sample day", detail: "Open on \(day.weekday.fullName), \(Labels.monthDay(day)) with sample tasks, projects and habits. Your own planner is kept as it is.",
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

/// Settings › AI › Your own Claude key (Design/feedback/smarter-mira.md). Off by default. The
/// key is pasted into a secure field and kept only in this device's Keychain: never synced,
/// never in her data, never shown again except its last four characters.
struct ClaudeKeyCard: View {
    let account: ClaudeAccount
    @Environment(MiraSession.self) private var session
    @State private var draft = ""
    @State private var failed = false
    @State private var testing = false
    @State private var result: String?

    var body: some View {
        let _ = account.revision
        let on = session.preferences.claudeKeyOn
        SettingsCard(title: "Your own Claude key", meta: on && account.hasKey ? "on" : "off") {
            Text("Optional. When this is on, the text Mira works with for Ask, reading unclear lines and Plan my day is sent to Anthropic using your key, and Anthropic bills your account. When it's off, or anything goes wrong, Mira answers on this device.")
                .font(MiraTheme.Fonts.callout).foregroundStyle(MiraTheme.sub)
                .fixedSize(horizontal: false, vertical: true)
            if account.hasKey {
                HStack(spacing: 8) {
                    Text("Key ending \(account.keyEnding ?? "")").font(MiraTheme.Fonts.inter(13).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                    if account.rejected {
                        Text("Anthropic turned this key down").font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.danger)
                    } else if let result {
                        Text(result).font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.sub)
                    }
                }
                MiraSegment([.init(false, "Off"), .init(true, "On")],
                            selection: Binding(get: { session.preferences.claudeKeyOn }, set: { session.preferences.claudeKeyOn = $0 }),
                            small: true)
                    .fixedSize()
                FlowLayout(spacing: 10) {
                    Button(testing ? "Testing…" : "Test key") { Task { await test() } }
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                        .disabled(testing)
                    Button("Remove key") {
                        account.remove()
                        session.preferences.claudeKeyOn = false
                        result = nil
                        session.toasts.show(message: "Key removed from this device")
                    }
                    .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                }
            } else {
                SecureField("Paste a key that starts with sk-ant-", text: $draft)
                    .font(MiraTheme.Fonts.body).foregroundStyle(MiraTheme.ink)
                    .textFieldStyle(.plain)
                    .autocorrectionDisabled()
                    .keyField()
                    .padding(.horizontal, 12).frame(height: 36)
                    .background(MiraTheme.paper2, in: RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius))
                    .overlay(RoundedRectangle(cornerRadius: MiraTheme.Metrics.smallRadius).stroke(failed ? MiraTheme.danger : MiraTheme.line))
                    .onSubmit(save)
                if failed {
                    Text("That doesn't look like a Claude key. Copy it again from console.anthropic.com.")
                        .font(MiraTheme.Fonts.inter(12.5)).foregroundStyle(MiraTheme.danger)
                }
                Button("Save key", action: save)
                    .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func save() {
        guard account.save(draft) else { failed = true; return }
        draft = ""
        failed = false
        session.toasts.show(message: "Key saved on this device. Turn it on when you're ready.")
    }

    private func test() async {
        testing = true
        defer { testing = false }
        switch await account.test() {
        case .answer: result = "Works"
        case .onDevice(let why):
            switch why {
            case .badKey: result = nil
            case .offline: result = "No connection right now"
            default: result = "Anthropic didn't answer; try again later"
            }
        }
    }
}

private extension View {
    /// No capitals for a pasted key on iPhone and iPad.
    @ViewBuilder func keyField() -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(.never)
        #else
        self
        #endif
    }
}
