import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// The places in Mira's bar. Later phases add Calendar, Mira (the orb), Vision and Library.
public enum Place: String, CaseIterable, Identifiable, Sendable {
    case today, notebook, inbox
    public var id: String { rawValue }

    var word: String {
        switch self {
        case .today: return "Today"
        case .notebook: return "Notebook"
        case .inbox: return "Inbox"
        }
    }
}

/// The app's frame.
///
/// iPhone: a word bar along the bottom. iPad: a Notebook | Mira switch at the top, where
/// Mira is Today and Inbox; in a wide window the notebook and Mira sit side by side.
public struct RootView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var place: Place = .today
    @State private var side: Side = .mira

    enum Side: Hashable { case notebook, mira }

    public init() {}

    public var body: some View {
        Group {
            if sizeClass == .compact {
                phone
            } else {
                pad
            }
        }
        .background(MiraTheme.paper.ignoresSafeArea())
        .toastHost(session.toasts)
    }

    // MARK: iPhone

    private var phone: some View {
        VStack(spacing: 0) {
            screen(place)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            WordBar(places: Place.allCases, selection: $place, inboxCount: inboxCount)
        }
    }

    // MARK: iPad

    private var pad: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 1180
            VStack(spacing: 0) {
                HStack {
                    if !wide {
                        SectionTabs(selection: $side, tabs: [(.notebook, "Notebook"), (.mira, "Mira")])
                            .frame(maxWidth: 260)
                    }
                    Spacer()
                    if wide || side == .mira {
                        SectionTabs(selection: miraPlace, tabs: [(.today, "Today"), (.inbox, inboxLabel)])
                            .frame(maxWidth: 220)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 12)

                if wide {
                    HStack(spacing: 0) {
                        NotebookView()
                            .frame(width: geo.size.width * 0.5)
                        Divider().overlay(MiraTheme.line)
                        screen(miraPlace.wrappedValue)
                    }
                } else if side == .notebook {
                    NotebookView()
                } else {
                    screen(miraPlace.wrappedValue)
                }
            }
        }
    }

    /// On iPad the Mira side shows Today or Inbox; the notebook has its own side.
    private var miraPlace: Binding<Place> {
        Binding(get: { place == .notebook ? .today : place }, set: { place = $0 })
    }

    private var inboxCount: Int {
        let _ = session.revision
        return session.queries.inbox().count
    }

    private var inboxLabel: String { inboxCount > 0 ? "Inbox \(inboxCount)" : "Inbox" }

    @ViewBuilder
    private func screen(_ place: Place) -> some View {
        switch place {
        case .today: TodayView()
        case .notebook: NotebookView()
        case .inbox: InboxView()
        }
    }
}

/// iPhone's bar of plain words. The current place is ink, the rest are grey.
struct WordBar: View {
    let places: [Place]
    @Binding var selection: Place
    let inboxCount: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(places) { p in
                Button {
                    withAnimation(MiraTheme.Motion.spring) { selection = p }
                } label: {
                    HStack(spacing: 4) {
                        Text(p.word)
                            .font(selection == p ? MiraTheme.Fonts.bodyStrong : MiraTheme.Fonts.body)
                            .foregroundStyle(selection == p ? MiraTheme.ink : MiraTheme.sub)
                        if p == .inbox, inboxCount > 0 {
                            Text("\(inboxCount)")
                                .font(MiraTheme.Fonts.label)
                                .foregroundStyle(MiraTheme.accentInk)
                                .padding(.horizontal, 6)
                                .frame(height: 16)
                                .background(MiraTheme.accentSoft, in: Capsule())
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == p ? .isSelected : [])
            }
        }
        .padding(.horizontal, 8)
        .background(MiraTheme.paper.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Divider().overlay(MiraTheme.line) }
    }
}
