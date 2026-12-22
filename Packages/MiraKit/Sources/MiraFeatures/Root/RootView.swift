import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if os(macOS)
import AppKit
#endif
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// Mira's places. The bar holds the first five; Inbox, Search and Settings sit apart.
public enum Place: String, CaseIterable, Identifiable, Sendable {
    case notebook, today, calendar, ask, vision, library, inbox, search, settings
    public var id: String { rawValue }

    public var word: String {
        switch self {
        case .notebook: return "Notebook"
        case .today: return "Today"
        case .calendar: return "Calendar"
        case .ask: return "Mira"
        case .vision: return "Vision"
        case .library: return "Library"
        case .inbox: return "Inbox"
        case .search: return "Search"
        case .settings: return "Settings"
        }
    }

    public static let bar: [Place] = [.today, .calendar, .ask, .vision, .library]

    /// Posted with a place's raw value to open it, from menus and intents.
    public static let openNotification = Notification.Name("mira.openPlace")

    /// Opens a place from outside the view tree, such as the Mac's Go menu.
    @MainActor public static func open(_ place: Place) {
        NotificationCenter.default.post(name: openNotification, object: place.rawValue)
    }

    public var menuTitle: String { self == .ask ? "Ask Mira" : word }
    static let tools: [Place] = [.search, .inbox, .settings]

    /// A place's keyboard shortcut. The one table the Mac's Go menu, the iPad's key commands and
    /// the Mac title bar all read (Mac review 24): ⌘0 the notebook, ⌘1 to ⌘4 Today,
    /// Calendar, Vision and Library as in the prototype (Q31), ⌘5 Ask Mira, ⌘K Search, ⇧⌘I Inbox, ⌘, Settings.
    public struct Shortcut: Sendable {
        public let key: KeyEquivalent
        public let modifiers: EventModifiers
        /// As a menu prints it, for hints such as the title bar's "⌘K".
        public var label: String {
            var s = ""
            if modifiers.contains(.shift) { s += "⇧" }
            if modifiers.contains(.command) { s += "⌘" }
            return s + String(key.character).uppercased()
        }
    }

    public var shortcut: Shortcut {
        switch self {
        case .notebook: return Shortcut(key: "0", modifiers: .command)
        case .search: return Shortcut(key: "k", modifiers: .command)
        case .inbox: return Shortcut(key: "i", modifiers: [.command, .shift])
        case .settings: return Shortcut(key: ",", modifiers: .command)
        default:
            let i = (Place.numbered.firstIndex(of: self) ?? 0) + 1
            return Shortcut(key: KeyEquivalent(Character("\(i)")), modifiers: .command)
        }
    }

    /// The places ⌘1 to ⌘5 open, in order.
    static let numbered: [Place] = [.today, .calendar, .vision, .library, .ask]

    /// The Go menu's order: the notebook, the numbered places, then Search, Inbox and Settings.
    public static let menu: [Place] = [.notebook] + numbered + [.search, .inbox, .settings]

    /// "Add anything": ⌘N, on File › New item… on the Mac and as a key command on iPad.
    public static let addShortcut = Shortcut(key: "n", modifiers: .command)
}

/// Which kind of device the app is running on (now in MiraDesign, so sheets and pickers can ask too).
typealias Device = MiraDevice

extension View {
    /// Gives a button a place's shortcut from the one table.
    func shortcut(_ s: Place.Shortcut) -> some View { keyboardShortcut(s.key, modifiers: s.modifiers) }
}

/// The app's frame, drawn from the prototype's shells (`js/shell.js`, `css/shell.css`).
///
/// iPad: the monogram, a Notebook | Mira switch in the middle and the tools on the right. It opens
/// to the notebook page. Mira's pages use a rail of serif words in landscape and the word bar in
/// portrait. iPhone: the monogram, a Planner | Mira switch on Today, the tools pill with +, and the
/// word bar along the bottom. Mac: a title bar with the wordmark, the places, Ask or search, Inbox,
/// Add and the monogram. Inbox, Search and Settings show a back link to where you were on
/// iPhone and iPad; the Mac's title bar already shows where you are, and Esc is Go › Back.
public struct RootView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.undoManager) private var undoManager
    /// The one layout every place reads (Mac review 22), from the page's size and the device.
    @State private var layout: MiraLayout = .initial
    /// Sheets open over the Mac window, so the menus stand down while one is up (Mac review 19).
    @State private var sheetsUp = 0
    @State private var place: Place
    /// Where the back link goes, and whether she came here from a search result (F10).
    @State private var backs = BackTrail()
    private var previous: Place { backs.previous }
    private var fromSearch: Bool { backs.fromSearch }
    @State private var innerBack = false
    /// The page's own back link is showing "‹ Search", so the app's own isn't added.
    @State private var innerSearchLink = false
    /// The Mira page to go back to from the notebook.
    @State private var lastMira: Place = .today
    @State private var onboarding = false
    @State private var adding = false
    /// The Mac's quick search, over the page she's on (Q30).
    @State private var quickSearch = false
    @State private var linkCapture: AddAnythingSheet.CaptureMode?
    @State private var storeProblemSeen = false
    /// A task or event opened from anywhere, such as Quick Add's toast.
    @State private var openedEntry: EditorTarget?
    private var showsStoreProblem: Bool {
        guard !storeProblemSeen, let p = session.storeProblem else { return false }
        return p != .syncOff
    }
    /// The bottom bar steps aside while the keyboard is up, so it never rides above it.
    @State private var keyboardUp = false

    public init() {
        // -MiraOpen <place> opens on one place, for screenshots and UI tests.
        let opened = UserDefaults.standard.string(forKey: "MiraOpen").flatMap(Place.init(rawValue:))
        _place = State(initialValue: opened ?? (Device.isPad ? .notebook : .today))
    }

    public var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height && geo.size.width >= 900
            Group {
                if Device.isMac {
                    if onboarding {
                        // The welcome fills the Mac window in place of the shell, as in the prototype.
                        OnboardingView(nameOnly: asksNameOnly) { onboarding = false }
                    } else {
                        VStack(spacing: 0) {
                            MacTitleBar(place: place, inboxCount: inboxCount, name: session.preferences.name,
                                        go: goFromMac, add: { adding = true })
                            content
                        }
                    }
                } else if Device.isPad && sizeClass != .compact {
                    padShell(landscape: landscape, corner: geo.containerCornerInsets.topLeading.width)
                } else {
                    // A narrow iPad window (Slide Over, Split View, a resized window) is laid out
                    // as the iPhone, words, switch and all (final recheck F1).
                    phoneShell(corner: geo.containerCornerInsets.topLeading.width)
                }
            }
            // A new theme or accent redraws everything in its colours; the place you are on stays.
            .id(session.preferences.themeKey)
        }
        .background(MiraTheme.paper.ignoresSafeArea().id(session.preferences.themeKey))
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardUp = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardUp = false }
        #endif
        .environment(\.openPlace) { go($0) }
        .environment(\.miraLayout, layout)
        // Films filed into Shows before filing went by the real type move to Films.
        .task { if session.commands.refileFilms() > 0 { session.changed() } }
        .modifier(TurnForTests())
        #if canImport(PencilKit) && os(iOS)
        // Lines erased before Mira marked erasing stop showing on Today and in search.
        .task {
            if session.commands.markErasedOnAllPages(strokes: { NotebookView.strokeBounds($0) }) > 0 { session.changed() }
        }
        #endif
        .environment(\.openAdd) { adding = true }
        .sensoryFeedback(.selection, trigger: place)
        .preferredColorScheme(session.preferences.colorScheme)
        // Audit, Dec 18: writing on the sample day vanished when Mira closed, unannounced. A slim
        // strip above everything, which moves the page down instead of sitting on it (QA Q12:
        // over the bar it hid Search in the iPad's landscape sidebar).
        .safeAreaInset(edge: .top, spacing: 0) {
            if session.onSampleDay {
                Text("Sample day · not saved")
                    .font(MiraTheme.Fonts.inter(11.5).weight(.semibold))
                    .foregroundStyle(MiraTheme.accentInk)
                    .lineLimit(1)
                    .padding(.horizontal, 10).frame(height: 22)
                    .background(MiraTheme.accentSoft, in: Capsule())
                    .padding(.vertical, 3)
                    .frame(maxWidth: .infinity)
                    .allowsHitTesting(false)
                    .accessibilityIdentifier("Sample day badge")
            }
        }
        .sheet(isPresented: $adding) { AddAnythingSheet() }
        .sheet(item: $openedEntry) { EditorSheet(target: $0) }
        .onChange(of: session.opening) {
            guard case .entry(let id)? = session.opening else { return }
            session.opening = nil
            if let e = session.queries.entry(id: id.uuidString), e.deletedAt == nil {
                openedEntry = EditorTarget(mode: .edit(e, day: e.day))
            }
        }
        .sheet(isPresented: Binding(get: { showsStoreProblem }, set: { if !$0 { storeProblemSeen = true } })) {
            if let p = session.storeProblem { StoreProblemSheet(problem: p) }
        }
        .sheet(isPresented: $quickSearch) {
            QuickSearchSheet { p in
                quickSearch = false
                go(p)
            }
        }
        .onAppear { onboarding = !session.preferences.finishedOnboarding || asksNameOnly }
        // After Delete everything, once its sheet has closed.
        .task(id: asksNameOnly) {
            guard asksNameOnly, !onboarding else { return }
            try? await Task.sleep(for: .milliseconds(900))
            if !Task.isCancelled, asksNameOnly { onboarding = true }
        }
        .onChange(of: session.preferences.finishedOnboarding) { _, done in onboarding = !done }
        #if os(iOS)
        .fullScreenCover(isPresented: $onboarding) { OnboardingView(nameOnly: asksNameOnly) { onboarding = false } }
        #endif
        .onReceive(NotificationCenter.default.publisher(for: Place.openNotification)) { note in
            if let raw = note.object as? String, let p = Place(rawValue: raw) { go(p) }
        }
        // Widgets open Mira with mira:// links (see `MiraLink`).
        .onOpenURL { url in openLink(url) }
        .sheet(item: $linkCapture) { mode in
            switch mode {
            case .voice: VoiceCaptureSheet()
            case .photo: PhotoCaptureSheet()
            }
        }
        #if os(macOS)
        // The window's minimum fits the title bar and the Mac layout (Mac review 11).
        .frame(minWidth: MacWindow.minWidth, minHeight: MacWindow.minHeight)
        // The Go and File menus act on this window, and stand down under a sheet or the welcome.
        .focusedSceneValue(\.miraWindow, menusLive ? MiraWindowActions(
            place: place, go: goFromMac, add: { adding = true },
            back: Place.tools.contains(place) ? { goBack() } : nil) : nil)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willBeginSheetNotification)) { _ in sheetsUp += 1 }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didEndSheetNotification)) { _ in sheetsUp = max(0, sheetsUp - 1) }
        // ⌘Z and Edit › Undo reach Mira's own Undo (Mac review 10).
        .onAppear { session.undoManager = undoManager }
        .onChange(of: undoManager) { _, u in session.undoManager = u }
        #else
        .background {
            // Keyboard: the places' shortcuts from the one table, and ⌘N. On the Mac these live in the menus.
            Group {
                ForEach(Place.menu) { p in
                    Button("") { go(p) }.shortcut(p.shortcut)
                }
                Button("") { adding = true }.shortcut(Place.addShortcut)
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
        #endif
    }

    // MARK: Shells

    @ViewBuilder
    private func padShell(landscape: Bool, corner: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                MonogramButton(name: session.preferences.name, size: 34, isOn: place == .settings) { go(.settings) }
                    // A window's own controls sit in its top corner; the monogram steps past them.
                    .padding(.leading, max(0, corner - 12))
                Spacer()
                if landscape && place != .notebook {
                    PlusButton(size: 40, solo: true) { adding = true }
                } else {
                    ToolsPill(place: place, inboxCount: inboxCount, size: 36, go: go, add: { adding = true })
                }
            }
            .overlay {
                MiraSegment([.init(true, "Notebook", icon: .pencil), .init(false, "Mira", orb: true)],
                            selection: Binding(get: { place == .notebook }, set: { switchHalf(toNotebook: $0) }))
            }
            .padding(.horizontal, 20)
            .frame(height: 58)
            // One row of fixed height, as on the iPhone: its words stop growing where they'd collide.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            if place == .notebook {
                NotebookView()
                    .toastHost(session.toasts)
            } else {
                // One structure in both orientations, so the page (and any sheet or half-typed
                // line on it) keeps its identity when the iPad turns (review part 1, UI 1).
                HStack(alignment: .top, spacing: 0) {
                    if landscape { WordRail(selection: placeBinding, inboxCount: inboxCount) }
                    content
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !landscape && !keyboardUp { WordBar(selection: placeBinding, size: 20, centred: true, within: previous) }
                }
            }
        }
    }

    /// The iPhone's frame, and a narrow iPad window's. `corner` is the room a window's own
    /// controls take in its top-leading corner (none on an iPhone).
    private func phoneShell(corner: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                MonogramButton(name: session.preferences.name, size: 32, isOn: place == .settings) { go(.settings) }
                    .padding(.leading, max(0, corner - 6))
                Spacer(minLength: 0)
                if place == .today || place == .notebook {
                    let pad = Device.isPad
                    let half = Binding(get: { place == .notebook },
                                       set: { n in pad ? switchHalf(toNotebook: n) : (n ? go(.notebook) : go(.today)) })
                    let options: [MiraSegment<Bool>.Option] = [.init(true, pad ? "Notebook" : "Planner", icon: .pencil),
                                                               .init(false, "Mira", orb: true)]
                    // Where the words don't fit beside the tools, the switch shows its icons only,
                    // so it never sits on Search and Inbox (final recheck F1).
                    ViewThatFits(in: .horizontal) {
                        MiraSegment(options, selection: half, small: true)
                        MiraSegment(options, selection: half, small: true, iconsOnly: true)
                    }
                    Spacer(minLength: 0)
                }
                ToolsPill(place: place, inboxCount: inboxCount, size: 32, go: go, add: { adding = true })
                    .layoutPriority(1)
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            // One row of fixed height: its words stop growing where they would run together.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            // Above the page, so the pill's shadow falls on it instead of stopping in a hard line.
            .zIndex(1)
            content
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !keyboardUp { WordBar(selection: placeBinding, size: 18.5, centred: false, within: previous) }
                }
        }
    }

    /// The Mac's menus act only with the shell on screen and nothing over it.
    private var menusLive: Bool { !onboarding && sheetsUp == 0 }

    /// Everything was deleted, so only the name is asked again (Q20).
    private var asksNameOnly: Bool { session.preferences.finishedOnboarding && session.preferences.askName == true }

    /// The Mac's title bar and Go menu: Search opens over the page, everything else is a place.
    private func goFromMac(_ p: Place) {
        if p == .search && place != .search { quickSearch = true } else { go(p) }
    }

    private var placeBinding: Binding<Place> {
        Binding(get: { place }, set: { go($0) })
    }

    /// A widget's link: a place, or a way to jot something down that lands in the Inbox.
    private func openLink(_ url: URL) {
        guard let link = MiraLink(url) else { return }
        switch link {
        case .place(let p): go(p)
        case .open(let p, let opening):
            // The place reads `session.opening` when it shows (or at once, if it's showing).
            session.opening = opening
            go(p)
        case .write: adding = true
        case .speak: linkCapture = .voice
        case .photo: linkCapture = .photo
        }
    }

    private func go(_ p: Place) {
        // Leaving Search for a result keeps a way back to it; any other move lets that go.
        let forResult = SearchView.leavingForResult
        SearchView.leavingForResult = false
        guard p != place else { return }
        backs.go(from: place, to: p, forResult: forResult)
        withAnimation(MiraTheme.Motion.spring) { place = p }
    }

    /// The back link on Search, Inbox and Settings: the place she came from, notebook included.
    private func goBack() {
        SearchView.leavingForResult = false
        let to = backs.back()
        withAnimation(MiraTheme.Motion.spring) { place = to }
    }

    /// "‹ Search" on a result: Search again, its own back link as it was.
    private func backToSearch() {
        SearchView.leavingForResult = false
        let to = backs.backToSearch()
        withAnimation(MiraTheme.Motion.spring) { place = to }
    }

    /// The iPad's switch: Notebook keeps your place in Mira; Mira goes back to it.
    private func switchHalf(toNotebook: Bool) {
        if toNotebook {
            guard place != .notebook else { return }
            lastMira = place
            withAnimation(MiraTheme.Motion.spring) { place = .notebook }
        } else {
            guard place == .notebook else { return }
            withAnimation(MiraTheme.Motion.spring) { place = lastMira }
        }
    }

    private var inboxCount: Int {
        let _ = session.revision
        return session.queries.waitingCount(today: session.today)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            if Place.tools.contains(place) && !innerBack && !Device.isMac {
                // "‹ Today": where you came from (`U.pageHead`).
                MiraBackLink(previous.word, spoken: "Back to \(previous.word)", trim: 10) { goBack() }
                    .keyboardShortcut(.escape, modifiers: [])
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
            }
            if fromSearch && place != .search && !innerSearchLink {
                Button { backToSearch() } label: {
                    HStack(spacing: 3) {
                        LineIcon(.chevL, size: 15)
                        Text("Search").font(MiraTheme.Fonts.inter(14).weight(.medium))
                    }
                    .foregroundStyle(MiraTheme.accentInk)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .accessibilityLabel("Back to Search")
                .accessibilityIdentifier("back.search")
            }
            screen.frame(maxWidth: .infinity, maxHeight: .infinity)
                .environment(\.backOverride, fromSearch && place != .search
                             ? BackOverride("Search") { backToSearch() } : nil)
                .onPreferenceChange(HasOwnBackLink.self) { innerBack = $0 }
                .onPreferenceChange(InnerBackLinkShown.self) { innerSearchLink = $0 }
        }
        // The page's own size, so the iPad's rail and bars are left out of the rule.
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            let next = MiraLayout.resolve(width: size.width, height: size.height, compact: sizeClass == .compact)
            if next != layout { layout = next }
        }
        // The toast sits over the page, above the bar, so it never covers the places.
        .toastHost(session.toasts)
    }

    @ViewBuilder
    private var screen: some View {
        switch place {
        case .notebook: NotebookView()
        case .today: TodayView()
        case .calendar: CalendarView()
        case .ask: AskView()
        case .vision: VisionView()
        case .library: LibraryView()
        case .inbox: InboxView()
        case .search: SearchView()
        case .settings: SettingsView()
        }
    }
}

extension EnvironmentValues {
    /// Opens another place, for links such as "Sort the Inbox".
    @Entry var openPlace: (Place) -> Void = { _ in }
    /// Opens "Add anything", for the + links on cards.
    @Entry var openAdd: () -> Void = {}
}

// MARK: - Pieces

/// The golden monogram that opens Settings.
struct MonogramButton: View {
    let name: String?
    let size: CGFloat
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) { Monogram(name: name, size: size, isOn: isOn) }
            .buttonStyle(PressScale())
            .accessibilityLabel("Settings")
    }
}

/// The dark + that opens "Add anything".
struct PlusButton: View {
    let size: CGFloat
    var solo = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            LineIcon(.plus, size: 17)
                .foregroundStyle(MiraTheme.paper)
                .frame(width: size, height: size)
                .background(MiraTheme.dark, in: Circle())
                .shadow(color: Color(red: 40 / 255, green: 25 / 255, blue: 10 / 255).opacity(solo ? 0.5 : 0), radius: 8, y: 6)
        }
        .buttonStyle(PressScale())
        .accessibilityLabel("Add")
    }
}

/// The white tools pill: Search, Inbox with its count, and the dark +.
struct ToolsPill: View {
    /// Search and Inbox: each a full 44-point circle with a 20-point glyph.
    static let tap: CGFloat = HitSize.full
    static let glyph: CGFloat = 20
    let place: Place
    let inboxCount: Int
    let size: CGFloat
    let go: (Place) -> Void
    let add: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            tool(.search, icon: .search, label: "Search")
            tool(.inbox, icon: .inbox, label: "Inbox")
                .overlay(alignment: .topTrailing) {
                    if inboxCount > 0 { CountBadge(count: inboxCount).offset(x: -2, y: 3).allowsHitTesting(false) }
                }
                .accessibilityValue(inboxCount > 0 ? "\(inboxCount) waiting" : "Empty")
            PlusButton(size: size, action: add)
        }
        .padding(4)
        .background(MiraTheme.card.opacity(0.82), in: Capsule())
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.06)))
        .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.35), radius: 8, y: 6)
    }

    private func tool(_ p: Place, icon: MiraIcon, label: String) -> some View {
        Button { go(p) } label: {
            // Build 10 (astrid: "their icons are a bit too small"): a 44-point circle, a larger glyph.
            LineIcon(icon, size: ToolsPill.glyph)
                .foregroundStyle(MiraTheme.ink)
                .frame(width: max(size, ToolsPill.tap), height: max(size, ToolsPill.tap))
                .background {
                    if place == p {
                        Circle().fill(MiraTheme.paper2).overlay(Circle().strokeBorder(MiraTheme.ink, lineWidth: 1.5))
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(label)
    }
}

/// The amber count on the Inbox icon.
struct CountBadge: View {
    let count: Int
    var body: some View {
        Text("\(count)")
            .font(Font.custom("Inter", size: 9.5, relativeTo: .caption2).weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 4)
            .frame(minWidth: 15, minHeight: 15)
            .background(MiraTheme.accent, in: Capsule())
    }
}

/// The word bar: Today · Calendar · Mira · Vision · Library in italic serif, the current
/// one under the highlighter.
struct WordBar: View {
    @Binding var selection: Place
    let size: CGFloat
    let centred: Bool
    /// In Search, Inbox or Settings: the place she came from, which "‹ back" returns to, stays
    /// marked, so the bar never shows nothing selected (UX review).
    var within: Place? = nil

    /// Dynamic Type, as the headline style grows; the bar then takes as much of it as fits (UI 46).
    @ScaledMetric(relativeTo: .headline) private var scale: CGFloat = 1
    @State private var room: CGFloat = 0

    /// The size that fits: Dynamic Type's, unless five words and their gaps would no longer fit.
    private var fitted: CGFloat {
        WordBarFit.size(words: Place.bar.filter { !WordBarFit.orbOnly(place: $0 == .ask, centred: centred) }.map(\.word),
                        width: room - (centred ? 0 : 8), wanted: size * scale,
                        extra: centred ? 6 : 6 + 8, fixed: centred ? 20 : WordBarFit.orb + 16,
                        gap: centred ? 56 : WordBarFit.minimumGap)
    }

    var body: some View {
        HStack(spacing: centred ? 56 : 0) {
            ForEach(Array(Place.bar.enumerated()), id: \.element) { i, p in
                let on = selection == p || (p == .today && selection == .notebook && !Device.isPad)
                    || (Place.tools.contains(selection) && within == p)
                // On iPhone Mira's place is its glowing orb alone (astrid, Dec 21); iPad keeps the word.
                let orbOnly = WordBarFit.orbOnly(place: p == .ask, centred: centred)
                Button { selection = p } label: {
                    HStack(spacing: 6) {
                        if p == .ask {
                            Orb(size: orbOnly ? WordBarFit.orb : 14)
                                .padding(orbOnly ? 4 : 0)
                                .highlighter(orbOnly && on, opacity: 0.6)
                        }
                        if !orbOnly {
                            Text(p.word)
                                .font(MiraTheme.Fonts.wordBar(fixed: fitted).weight(on ? .semibold : .regular))
                                .foregroundStyle(on ? MiraTheme.ink : MiraTheme.sub)
                                .padding(.horizontal, 3)
                                .highlighter(on, opacity: 0.6)
                                // Each word keeps its width ("Calendar" was cut to "Calen…", UI recheck
                                // R4); the size above makes five of them fit the bar (QA Q1).
                                .lineLimit(1).fixedSize()
                        }
                    }
                    .padding(4)
                    // Build 10 (astrid: "the nav tab is too small"): every place fills its share of
                    // the bar, edge to edge and the bar's full height, so no tap lands between two.
                    .frame(maxWidth: centred ? nil : .infinity, minHeight: WordBarFit.tapHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(p == .ask ? "Ask Mira" : p.word)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                // At the largest sizes the words stop growing; a long press shows them big.
                .accessibilityShowsLargeContentViewer()
            }
        }
        .padding(.horizontal, centred ? 0 : 4)
        .padding(.top, centred ? 8 : 2)
        .padding(.bottom, centred ? 4 : 0)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { room = $0 }
        .background {
            LinearGradient(stops: [.init(color: MiraTheme.paper.opacity(0.7), location: 0),
                                   .init(color: MiraTheme.paper.opacity(0.96), location: 0.4)],
                           startPoint: .top, endPoint: .bottom)
                .background(.ultraThinMaterial)
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            Rectangle().fill(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.06)).frame(height: 1)
        }
    }
}

/// The iPad's left rail in landscape: serif words with the highlighter, then Search, Inbox and
/// Settings at the foot.
struct WordRail: View {
    @Binding var selection: Place
    let inboxCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Place.bar) { word($0, size: 17) }
            Spacer(minLength: 12)
            ForEach(Place.tools) { word($0, size: 15) }
        }
        .padding(EdgeInsets(top: 14, leading: 18, bottom: 22, trailing: 0))
        .frame(width: 112, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func word(_ p: Place, size: CGFloat) -> some View {
        let on = selection == p
        return Button { selection = p } label: {
            HStack(spacing: p == .ask ? 7 : 6) {
                if p == .ask { Orb(size: 15) }
                Text(p.word)
                    .font(MiraTheme.Fonts.serifItalic(size).weight(on ? .semibold : .regular))
                    .foregroundStyle(on ? MiraTheme.ink : MiraTheme.sub)
                    .highlighter(on, opacity: 0.6)
                if p == .inbox, inboxCount > 0 {
                    Text("\(inboxCount)")
                        .font(Font.custom("Inter", size: 10, relativeTo: .caption2).weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .frame(height: 16)
                        .background(MiraTheme.accent, in: Capsule())
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, Place.tools.contains(p) ? 4 : 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(p == .ask ? "Ask Mira" : p.word)
        .accessibilityValue(p == .inbox && inboxCount > 0 ? "\(inboxCount) waiting" : "")
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
    }
}

/// The Mac's title bar: the wordmark, the places, Ask or search, Inbox, Add and the monogram.
/// The window's minimum width fits it; below the prototype's width the search field folds to
/// its icon, as the iPad's tools pill does.
struct MacTitleBar: View {
    let place: Place
    let inboxCount: Int
    let name: String?
    let go: (Place) -> Void
    let add: () -> Void

    var body: some View {
        HStack(spacing: 18) {
            Text("mira")
                .font(Font.custom("Fraunces", size: 22, relativeTo: .title2).italic().weight(.medium))
                .foregroundStyle(MiraTheme.ink)
                .padding(.leading, 4)
            HStack(spacing: 2) {
                ForEach([Place.notebook] + Place.bar) { word($0) }
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                ViewThatFits(in: .horizontal) {
                    searchField
                    searchIcon
                }
                Button { go(.inbox) } label: {
                    HStack(spacing: 7) {
                        Text("Inbox")
                        if inboxCount > 0 { CountBadge(count: inboxCount) }
                    }
                    .font(Font.custom("Inter", size: 13, relativeTo: .callout).weight(.medium))
                    .foregroundStyle(MiraTheme.ink)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .miraHover(.wash, radius: 11)
                    .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(place == .inbox ? MiraTheme.ink : MiraTheme.line, lineWidth: place == .inbox ? 1.5 : 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue([place == .inbox ? "Current" : nil, inboxCount > 0 ? "\(inboxCount) waiting" : "Empty"]
                    .compactMap { $0 }.joined(separator: ", "))
                .accessibilityIdentifier("mac.inbox")
                // ⌘N lives in File › New item…, so it works whatever is on screen.
                Button(action: add) {
                    HStack(spacing: 6) {
                        LineIcon(.plus, size: 14)
                        Text("Add")
                    }
                    .font(Font.custom("Inter", size: 13, relativeTo: .callout).weight(.semibold))
                    .foregroundStyle(MiraTheme.paper)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(MiraTheme.dark, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                .buttonStyle(PressScale())
                .accessibilityIdentifier("mac.add")
                MonogramButton(name: name, size: 30, isOn: place == .settings) { go(.settings) }
                    .accessibilityValue(place == .settings ? "Current" : "")
                    .accessibilityIdentifier("mac.settings")
            }
        }
        // Room for the window's own traffic lights.
        .padding(.leading, 84)
        .padding(.trailing, 16)
        .frame(height: 56)
        .background(MiraTheme.paper)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.06)).frame(height: 1)
        }
        #if os(macOS)
        .gesture(WindowDragGesture())
        #endif
    }

    private func word(_ p: Place) -> some View {
        let on = place == p
        return Button { go(p) } label: {
            HStack(spacing: 6) {
                if p == .ask { Orb(size: 12) }
                Text(p.word)
                    .font(Font.custom("Inter", size: 14, relativeTo: .body).weight(on ? .semibold : .medium))
            }
            .padding(.horizontal, 11)
            .frame(height: 32)
            .background {
                if on {
                    RoundedRectangle(cornerRadius: 9, style: .continuous).fill(MiraTheme.card)
                        .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.12), radius: 1.5, y: 1)
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.05)))
                }
            }
            // `.mw:hover`: ink text on a soft wash.
            .modifier(WordHover(on: on))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(p == .ask ? "Ask Mira" : p.word)
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
        .accessibilityValue(on ? "Current" : "")
        .accessibilityIdentifier("mac.place.\(p.rawValue)")
    }

    private var searchOn: Bool { place == .search }

    private var searchField: some View {
        Button { go(.search) } label: {
            HStack(spacing: 8) {
                OrbDot(size: 14)
                Text("Ask or search").frame(maxWidth: .infinity, alignment: .leading)
                Text(Place.search.shortcut.label).font(Font.custom("Inter", size: 11, relativeTo: .caption).weight(.medium))
            }
            .font(Font.custom("Inter", size: 13, relativeTo: .callout))
            .foregroundStyle(searchOn ? MiraTheme.ink : MiraTheme.faint)
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .frame(width: 200, height: 34)
            .miraHover(.wash, radius: 11)
            .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(searchOn ? MiraTheme.ink : MiraTheme.line, lineWidth: searchOn ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ask or search")
        .accessibilityValue(searchOn ? "Current" : "")
        .accessibilityIdentifier("mac.search")
    }

    private var searchIcon: some View {
        Button { go(.search) } label: {
            LineIcon(.search, size: 16)
                .foregroundStyle(MiraTheme.ink)
                .frame(width: 34, height: 34)
                .miraHover(.wash, radius: 11)
                .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(searchOn ? MiraTheme.ink : MiraTheme.line, lineWidth: searchOn ? 1.5 : 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ask or search")
        .accessibilityValue(searchOn ? "Current" : "")
        .accessibilityIdentifier("mac.search")
    }
}

/// A title-bar word under the pointer: ink text on a paper wash (prototype shell.css:75).
private struct WordHover: ViewModifier {
    let on: Bool
    @State private var over = false

    func body(content: Content) -> some View {
        content
            .foregroundStyle(on || over ? MiraTheme.ink : MiraTheme.sub)
            .background {
                if over && !on { RoundedRectangle(cornerRadius: 9, style: .continuous).fill(MiraTheme.paper2) }
            }
            #if os(macOS)
            .onHover { over = $0 }
            #endif
    }
}

/// Set by a screen that shows its own back link (a Settings page's "‹ Settings"), so the
/// app's "‹ Today" doesn't stack above it.
struct HasOwnBackLink: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Test builds only: changes the space Mira lays out in, the way turning the iPad does, for
/// rotation checks on a simulator that won't turn (XCUIDevice and requestGeometryUpdate both
/// do nothing on this iPadOS simulator). -MiraTurn N swaps between the full width and 72% of
/// it N times, -MiraTurnSeconds S apart (default 3), across the 900-point switch the
/// notebook's freeze lived on.
struct TurnForTests: ViewModifier {
    @State private var narrow = false
    private static let turns = UserDefaults.standard.integer(forKey: "MiraTurn")

    func body(content: Content) -> some View {
        #if DEBUG
        if Self.turns > 0 {
            GeometryReader { g in
                let w = narrow ? (g.size.width * 0.72).rounded() : g.size.width
                content
                    .frame(width: w, height: g.size.height)
                    // Tells the test which width Mira has now, whatever the bar looks like.
                    .overlay(alignment: .bottomLeading) {
                        Color.clear.frame(width: w, height: 1)
                            .accessibilityElement()
                            .accessibilityIdentifier("Mira turn")
                            .accessibilityLabel(narrow ? "narrow" : "wide")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .task {
                let d = UserDefaults.standard.double(forKey: "MiraTurnSeconds")
                for _ in 0..<Self.turns {
                    try? await Task.sleep(for: .seconds(d > 0 ? d : 3))
                    narrow.toggle()
                }
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}
