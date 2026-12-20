import SwiftUI
#if canImport(UIKit)
import UIKit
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

}

/// Which kind of device the app is running on, for the shells that differ by device.
enum Device {
    @MainActor static var isPad: Bool {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .pad
        #else
        false
        #endif
    }

    static var isMac: Bool {
        #if os(macOS)
        true
        #else
        false
        #endif
    }
}

/// The app's frame, drawn from the prototype's shells (`js/shell.js`, `css/shell.css`).
///
/// iPad: the monogram, a Notebook | Mira switch in the middle and the tools on the right. It opens
/// to the notebook page. Mira's pages use a rail of serif words in landscape and the word bar in
/// portrait. iPhone: the monogram, a Planner | Mira switch on Today, the tools pill with +, and the
/// word bar along the bottom. Mac: a title bar with the wordmark, the places, Ask or search, Inbox,
/// Add and the monogram. Inbox, Search and Settings show a back link to where you were.
public struct RootView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var place: Place
    @State private var previous: Place = .today
    @State private var innerBack = false
    /// The Mira page to go back to from the notebook.
    @State private var lastMira: Place = .today
    @State private var onboarding = false
    @State private var adding = false
    @State private var linkCapture: AddAnythingSheet.CaptureMode?
    @State private var storeProblemSeen = false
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
                    VStack(spacing: 0) {
                        MacTitleBar(place: place, inboxCount: inboxCount, name: session.preferences.name,
                                    go: go, add: { adding = true })
                        content
                    }
                } else if Device.isPad {
                    padShell(landscape: landscape && sizeClass != .compact)
                } else {
                    phoneShell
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
        .overlay(alignment: .bottomLeading) {
            // Audit, Dec 18: writing on the sample day vanished when Mira closed, unannounced.
            if session.onSampleDay {
                Text("Sample day · not saved")
                    .font(MiraTheme.Fonts.inter(11.5).weight(.semibold))
                    .foregroundStyle(MiraTheme.accentInk)
                    .padding(.horizontal, 10).frame(height: 24)
                    .background(MiraTheme.accentSoft, in: Capsule())
                    .padding(.leading, 14).padding(.bottom, 96)
                    .allowsHitTesting(false)
                    .accessibilityIdentifier("Sample day badge")
            }
        }
        .sheet(isPresented: $adding) { AddAnythingSheet() }
        .sheet(isPresented: Binding(get: { showsStoreProblem }, set: { if !$0 { storeProblemSeen = true } })) {
            if let p = session.storeProblem { StoreProblemSheet(problem: p) }
        }
        .onAppear { onboarding = !session.preferences.finishedOnboarding }
        .onChange(of: session.preferences.finishedOnboarding) { _, done in onboarding = !done }
        #if os(iOS)
        .fullScreenCover(isPresented: $onboarding) { OnboardingView { onboarding = false } }
        #else
        .sheet(isPresented: $onboarding) { OnboardingView { onboarding = false } }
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
        #if !os(macOS)
        .background {
            // Keyboard: ⌘K search, ⌘0 the notebook, ⌘1 to ⌘5 the places. On the Mac these live in the Go menu.
            Group {
                Button("") { go(.search) }.keyboardShortcut("k", modifiers: .command)
                Button("") { go(.notebook) }.keyboardShortcut("0", modifiers: .command)
                Button("") { adding = true }.keyboardShortcut("n", modifiers: .command)
                ForEach(Array(Place.bar.enumerated()), id: \.offset) { i, p in
                    Button("") { go(p) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                }
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
        #endif
    }

    // MARK: Shells

    @ViewBuilder
    private func padShell(landscape: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                MonogramButton(name: session.preferences.name, size: 34, isOn: place == .settings) { go(.settings) }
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
                    if !landscape && !keyboardUp { WordBar(selection: placeBinding, size: 20, centred: true) }
                }
            }
        }
    }

    private var phoneShell: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                MonogramButton(name: session.preferences.name, size: 32, isOn: place == .settings) { go(.settings) }
                Spacer(minLength: 0)
                ToolsPill(place: place, inboxCount: inboxCount, size: 32, go: go, add: { adding = true })
            }
            .overlay {
                if place == .today || place == .notebook {
                    MiraSegment([.init(true, "Planner", icon: .pencil), .init(false, "Mira", orb: true)],
                                selection: Binding(get: { place == .notebook },
                                                   set: { $0 ? go(.notebook) : go(.today) }),
                                small: true)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            content
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !keyboardUp { WordBar(selection: placeBinding, size: 17, centred: false) }
                }
        }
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
        guard p != place else { return }
        if !Place.tools.contains(place) && place != .notebook { previous = place }
        withAnimation(MiraTheme.Motion.spring) { place = p }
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
            if Place.tools.contains(place) && !innerBack {
                // "‹ Today": where you came from (`U.pageHead`).
                Button { go(previous) } label: {
                    HStack(spacing: 3) {
                        LineIcon(.chevL, size: 15)
                        Text(previous.word).font(MiraTheme.Fonts.inter(14).weight(.medium))
                    }
                    .foregroundStyle(MiraTheme.accentInk)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape, modifiers: [])
                .padding(.horizontal, Device.isMac ? 36 : 20)
                .padding(.top, 8)
                .accessibilityLabel("Back to \(previous.word)")
            }
            screen.frame(maxWidth: .infinity, maxHeight: .infinity)
                .onPreferenceChange(HasOwnBackLink.self) { innerBack = $0 }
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
        .background(.white.opacity(0.82), in: Capsule())
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.06)))
        .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.35), radius: 8, y: 6)
    }

    private func tool(_ p: Place, icon: MiraIcon, label: String) -> some View {
        Button { go(p) } label: {
            LineIcon(icon, size: 17)
                .foregroundStyle(MiraTheme.ink)
                .frame(width: size, height: size)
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

    var body: some View {
        HStack(spacing: centred ? 56 : 0) {
            ForEach(Place.bar) { p in
                let on = selection == p || (p == .today && selection == .notebook && !Device.isPad)
                Button { selection = p } label: {
                    HStack(spacing: 6) {
                        if p == .ask { Orb(size: 14) }
                        Text(p.word)
                            .font(MiraTheme.Fonts.wordBar(size).weight(on ? .semibold : .regular))
                            .foregroundStyle(on ? MiraTheme.ink : MiraTheme.sub)
                            .padding(.horizontal, 3)
                            .highlighter(on, opacity: 0.6)
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .padding(.vertical, 4)
                    .frame(maxWidth: centred ? nil : .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(p == .ask ? "Ask Mira" : p.word)
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.horizontal, centred ? 0 : 14)
        .padding(.top, centred ? 12 : 10)
        .padding(.bottom, centred ? 8 : 4)
        .frame(maxWidth: .infinity)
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
                ForEach([Place.notebook] + Place.bar) { p in
                    let on = place == p
                    Button { go(p) } label: {
                        HStack(spacing: 6) {
                            if p == .ask { Orb(size: 12) }
                            Text(p.word)
                                .font(Font.custom("Inter", size: 14, relativeTo: .body).weight(on ? .semibold : .medium))
                        }
                        .foregroundStyle(on ? MiraTheme.ink : MiraTheme.sub)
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
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(p == .ask ? "Ask Mira" : p.word)
                    .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Button { go(.search) } label: {
                    HStack(spacing: 8) {
                        OrbDot(size: 14)
                        Text("Ask or search").frame(maxWidth: .infinity, alignment: .leading)
                        Text("⌘K").font(Font.custom("Inter", size: 11, relativeTo: .caption).weight(.medium))
                    }
                    .font(Font.custom("Inter", size: 13, relativeTo: .callout))
                    .foregroundStyle(place == .search ? MiraTheme.ink : MiraTheme.faint)
                    .padding(.leading, 12)
                    .padding(.trailing, 10)
                    .frame(width: 200, height: 34)
                    .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(place == .search ? MiraTheme.ink : MiraTheme.line, lineWidth: place == .search ? 1.5 : 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ask or search")
                Button { go(.inbox) } label: {
                    HStack(spacing: 7) {
                        Text("Inbox")
                        if inboxCount > 0 { CountBadge(count: inboxCount) }
                    }
                    .font(Font.custom("Inter", size: 13, relativeTo: .callout).weight(.medium))
                    .foregroundStyle(MiraTheme.ink)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(place == .inbox ? MiraTheme.ink : MiraTheme.line, lineWidth: place == .inbox ? 1.5 : 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(inboxCount > 0 ? "\(inboxCount) waiting" : "Empty")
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
                .keyboardShortcut("n", modifiers: .command)
                MonogramButton(name: name, size: 30, isOn: place == .settings) { go(.settings) }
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
