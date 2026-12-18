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

    /// The rail's words. The Mac puts Notebook first; the iPad reaches it from the switch at the top.
    @MainActor static var railWords: [Place] { Device.isMac ? [.notebook] + bar : bar }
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

/// The app's frame.
///
/// iPad: a Notebook | Mira switch at the top, opening to the notebook page, where you write with
/// Pencil. Mira's pages use a rail in landscape and the word bar in portrait.
/// iPhone: a bar of words along the bottom with the orb in the middle, and Search, Inbox and
/// Settings at the top right. Mac: a rail of words down the left, Notebook first, with the tools
/// at its foot. Inbox, Search and Settings show a back link to where you were.
public struct RootView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var place: Place
    @State private var previous: Place = .today
    /// The Mira page to go back to from the notebook.
    @State private var lastMira: Place = .today
    @State private var onboarding = false
    /// The bottom bar steps aside while the keyboard is up, so it never rides above it.
    @State private var keyboardUp = false

    public init() {
        _place = State(initialValue: Device.isPad ? .notebook : .today)
    }

    public var body: some View {
        GeometryReader { geo in
            let rail = sizeClass != .compact && geo.size.width > geo.size.height && geo.size.width >= 1000
            Group {
                if Device.isPad {
                    VStack(spacing: 0) {
                        PadHeader(place: place, inboxCount: inboxCount, showTools: place == .notebook || !rail,
                                  switchTo: switchHalf, go: go)
                        if place == .notebook {
                            NotebookView()
                        } else if rail {
                            HStack(spacing: 0) {
                                WordRail(selection: placeBinding, inboxCount: inboxCount)
                                Divider().overlay(MiraTheme.line)
                                content(showTools: Place.tools.contains(place), toolButtons: false)
                            }
                        } else {
                            content(showTools: Place.tools.contains(place), toolButtons: false)
                            if !keyboardUp {
                                WordBar(selection: placeBinding)
                            }
                        }
                    }
                } else if rail {
                    HStack(spacing: 0) {
                        WordRail(selection: placeBinding, inboxCount: inboxCount)
                        Divider().overlay(MiraTheme.line)
                        content(showTools: false)
                    }
                } else {
                    VStack(spacing: 0) {
                        content(showTools: true)
                        if !keyboardUp {
                            WordBar(selection: placeBinding)
                        }
                    }
                }
            }
        }
        .background(MiraTheme.paper.ignoresSafeArea())
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardUp = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardUp = false }
        #endif
        .environment(\.openPlace) { go($0) }
        .preferredColorScheme(session.preferences.colorScheme)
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
        #if !os(macOS)
        .background {
            // Keyboard: ⌘K search, ⌘1 to ⌘5 the places. On the Mac these live in the Go menu.
            Group {
                Button("") { go(.search) }.keyboardShortcut("k", modifiers: .command)
                ForEach(Array(Place.bar.enumerated()), id: \.offset) { i, p in
                    Button("") { go(p) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                }
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
        #endif
    }

    private var placeBinding: Binding<Place> {
        Binding(get: { place }, set: { go($0) })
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
        return session.queries.inbox().count
    }

    @ViewBuilder
    private func content(showTools: Bool, toolButtons: Bool = true) -> some View {
        VStack(spacing: 0) {
            if showTools {
                HStack(spacing: 14) {
                    if Place.tools.contains(place) {
                        Button { go(previous) } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold))
                                Text(previous.word).font(MiraTheme.Fonts.callout)
                            }
                            .foregroundStyle(MiraTheme.sub)
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.escape, modifiers: [])
                    }
                    Spacer()
                    if toolButtons {
                        ToolButtons(place: place, inboxCount: inboxCount, go: go)
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: 40)
            }
            screen.frame(maxWidth: .infinity, maxHeight: .infinity)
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
}

/// Search, Inbox with its count, and the monogram that opens Settings.
struct ToolButtons: View {
    let place: Place
    let inboxCount: Int
    let go: (Place) -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button { go(.search) } label: {
                Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .medium)).foregroundStyle(MiraTheme.ink)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Search")
            Button { go(.inbox) } label: {
                HStack(spacing: 4) {
                    Image(systemName: "tray").font(.system(size: 16, weight: .medium)).foregroundStyle(MiraTheme.ink)
                    if inboxCount > 0 { CountBadge(count: inboxCount) }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Inbox")
            .accessibilityValue(inboxCount > 0 ? "\(inboxCount) waiting" : "Empty")
            Button { go(.settings) } label: {
                Text("M")
                    .font(MiraTheme.Fonts.calloutStrong)
                    .foregroundStyle(MiraTheme.onDark)
                    .frame(width: 28, height: 28)
                    .background(MiraTheme.dark, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }
    }
}

struct CountBadge: View {
    let count: Int
    var body: some View {
        Text("\(count)")
            .font(MiraTheme.Fonts.label)
            .foregroundStyle(MiraTheme.accentInk)
            .padding(.horizontal, 6)
            .frame(height: 16)
            .background(MiraTheme.accentSoft, in: Capsule())
    }
}

/// The bottom bar: four words and the orb in the middle.
struct WordBar: View {
    @Binding var selection: Place

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Place.bar) { p in
                Button {
                    selection = p
                } label: {
                    Group {
                        if p == .ask {
                            Orb(size: selection == .ask ? 38 : 32)
                        } else {
                            Text(p.word)
                                .font(selection == p ? MiraTheme.Fonts.bodyStrong : MiraTheme.Fonts.body)
                                .foregroundStyle(selection == p ? MiraTheme.ink : MiraTheme.sub)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(p.word)
                .accessibilityAddTraits(selection == p ? .isSelected : [])
            }
        }
        .padding(.horizontal, 6)
        .background(MiraTheme.paper.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Divider().overlay(MiraTheme.line) }
    }
}

/// The left rail: the orb, the places, then Search, Inbox and Settings at the foot.
struct WordRail: View {
    @Binding var selection: Place
    let inboxCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Place.railWords) { word($0) }
            Spacer()
            ForEach(Place.tools) { word($0) }
        }
        .padding(.vertical, 24)
        .padding(.horizontal, 18)
        .frame(width: 150, alignment: .leading)
        .background(MiraTheme.paper2.ignoresSafeArea())
    }

    private func word(_ p: Place) -> some View {
        Button {
            selection = p
        } label: {
            HStack(spacing: 6) {
                if p == .ask { Orb(size: 18) }
                if p == .notebook { Image(systemName: "pencil.tip").font(.system(size: 13, weight: .medium)) }
                Text(p.word)
                    .font(selection == p ? MiraTheme.Fonts.bodyStrong : MiraTheme.Fonts.body)
                    .foregroundStyle(selection == p ? MiraTheme.ink : MiraTheme.sub)
                if p == .inbox, inboxCount > 0 { CountBadge(count: inboxCount) }
            }
            .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selection == p ? .isSelected : [])
    }
}

/// The iPad's top bar: the Notebook | Mira switch in the middle, Search, Inbox and Settings on the right.
struct PadHeader: View {
    let place: Place
    let inboxCount: Int
    let showTools: Bool
    let switchTo: (_ toNotebook: Bool) -> Void
    let go: (Place) -> Void

    var body: some View {
        ZStack {
            HStack {
                Spacer()
                if showTools { ToolButtons(place: place, inboxCount: inboxCount, go: go) }
            }
            NotebookMiraSwitch(onNotebook: place == .notebook, switchTo: switchTo)
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(MiraTheme.paper)
        .overlay(alignment: .bottom) { Divider().overlay(MiraTheme.line) }
    }
}

/// Notebook | Mira: the two halves of the iPad app.
struct NotebookMiraSwitch: View {
    let onNotebook: Bool
    let switchTo: (_ toNotebook: Bool) -> Void

    var body: some View {
        HStack(spacing: 2) {
            half(isOn: onNotebook, label: "Notebook") {
                Image(systemName: "pencil.tip").font(.system(size: 13, weight: .medium))
            } action: { switchTo(true) }
            half(isOn: !onNotebook, label: "Mira") {
                Orb(size: 14)
            } action: { switchTo(false) }
        }
        .padding(3)
        .background(MiraTheme.paper2, in: Capsule())
    }

    private func half<Icon: View>(isOn: Bool, label: String, @ViewBuilder icon: () -> Icon,
                                  action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                icon()
                Text(label).font(isOn ? MiraTheme.Fonts.bodyStrong : MiraTheme.Fonts.body)
            }
            .foregroundStyle(isOn ? MiraTheme.ink : MiraTheme.sub)
            .padding(.horizontal, 16)
            .frame(height: 34)
            .background(isOn ? MiraTheme.paper : .clear, in: Capsule())
            .shadow(color: MiraTheme.ink.opacity(isOn ? 0.08 : 0), radius: 2, y: 1)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
