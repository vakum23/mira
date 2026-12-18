import SwiftUI
import MiraCore
import MiraModel
import MiraDomain
import MiraDesign

/// The places in Mira's bar. Phase 4 adds Mira (the orb) and Library, which holds the notebook.
public enum Place: String, CaseIterable, Identifiable, Sendable {
    case today, calendar, vision, notebook, inbox
    public var id: String { rawValue }

    var word: String {
        switch self {
        case .today: return "Today"
        case .calendar: return "Calendar"
        case .vision: return "Vision"
        case .notebook: return "Notebook"
        case .inbox: return "Inbox"
        }
    }

    /// Places in the word bar. Inbox sits apart, with its count.
    static let bar: [Place] = [.today, .calendar, .vision, .notebook]
}

/// The app's frame.
///
/// iPhone and iPad portrait: a bar of words along the bottom, with Inbox and its count.
/// iPad landscape: a rail of words down the left, Inbox at the foot of the rail.
public struct RootView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var place: Place = .today

    public init() {}

    public var body: some View {
        GeometryReader { geo in
            let rail = sizeClass != .compact && geo.size.width > geo.size.height && geo.size.width >= 1000
            Group {
                if rail {
                    HStack(spacing: 0) {
                        WordRail(selection: $place, inboxCount: inboxCount)
                        Divider().overlay(MiraTheme.line)
                        screen.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    VStack(spacing: 0) {
                        screen.frame(maxWidth: .infinity, maxHeight: .infinity)
                        WordBar(selection: $place, inboxCount: inboxCount)
                    }
                }
            }
        }
        .background(MiraTheme.paper.ignoresSafeArea())
        .toastHost(session.toasts)
        .environment(\.openPlace) { place = $0 }
    }

    private var inboxCount: Int {
        let _ = session.revision
        return session.queries.inbox().count
    }

    @ViewBuilder
    private var screen: some View {
        switch place {
        case .today: TodayView()
        case .calendar: CalendarView()
        case .vision: VisionView()
        case .notebook: NotebookView()
        case .inbox: InboxView()
        }
    }
}

extension EnvironmentValues {
    /// Opens another place, for links such as "Sort the Inbox" or "Plan tomorrow".
    @Entry var openPlace: (Place) -> Void = { _ in }
}

/// A word in the bar or rail. The current place is ink, the rest are grey.
struct PlaceWord: View {
    let place: Place
    let isOn: Bool
    let count: Int

    var body: some View {
        HStack(spacing: 4) {
            Text(place.word)
                .font(isOn ? MiraTheme.Fonts.bodyStrong : MiraTheme.Fonts.body)
                .foregroundStyle(isOn ? MiraTheme.ink : MiraTheme.sub)
                .lineLimit(1)
            if count > 0 {
                Text("\(count)")
                    .font(MiraTheme.Fonts.label)
                    .foregroundStyle(MiraTheme.accentInk)
                    .padding(.horizontal, 6)
                    .frame(height: 16)
                    .background(MiraTheme.accentSoft, in: Capsule())
                    .accessibilityLabel("\(count) waiting")
            }
        }
    }
}

/// The bottom bar of plain words.
struct WordBar: View {
    @Binding var selection: Place
    let inboxCount: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Place.bar + [.inbox]) { p in
                Button {
                    withAnimation(MiraTheme.Motion.spring) { selection = p }
                } label: {
                    PlaceWord(place: p, isOn: selection == p, count: p == .inbox ? inboxCount : 0)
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

/// The left rail on iPad landscape: the places, then Inbox at the foot.
struct WordRail: View {
    @Binding var selection: Place
    let inboxCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Orb(size: 30)
                .padding(.bottom, 18)
            ForEach(Place.bar) { word($0) }
            Spacer()
            word(.inbox)
        }
        .padding(.vertical, 24)
        .padding(.horizontal, 18)
        .frame(width: 148, alignment: .leading)
        .background(MiraTheme.paper2.ignoresSafeArea())
    }

    private func word(_ p: Place) -> some View {
        Button {
            withAnimation(MiraTheme.Motion.spring) { selection = p }
        } label: {
            PlaceWord(place: p, isOn: selection == p, count: p == .inbox ? inboxCount : 0)
                .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selection == p ? .isSelected : [])
    }
}
