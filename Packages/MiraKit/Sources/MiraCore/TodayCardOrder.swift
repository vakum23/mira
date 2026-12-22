import Foundation

/// The cards on Today she can put in her own order (build 12). The header, the schedule, and the
/// start or close out card with Mira's noticed line stay where they are (that card comes and goes
/// with the time of day); each layout shows the cards it has in a column in this order. Kept on
/// this device only (UserDefaults), as a short string.
public enum TodayCard: String, CaseIterable, Sendable {
    /// Plan my day and today's tasks.
    case tasks
    case habits
    case trackers
    /// From your page.
    case fromPage

    /// The card's name, for its Move up / Move down toast and VoiceOver.
    public var name: String {
        switch self {
        case .tasks: "Today"
        case .habits: "Habits"
        case .trackers: "Trackers"
        case .fromPage: "From your page"
        }
    }
}

public struct TodayCardOrder: Equatable, Sendable {
    /// Every card, in her order.
    public private(set) var cards: [TodayCard]

    /// Today's order as it always was.
    public static let standard = TodayCardOrder(cards: TodayCard.allCases)

    private init(cards: [TodayCard]) { self.cards = cards }

    /// Reads a saved order. Names it doesn't know are left out, and a card it doesn't name
    /// goes where it stands in the usual order, so an older or empty string still reads.
    public init(_ stored: String) {
        var seen: [TodayCard] = []
        for part in stored.split(separator: ",") {
            if let c = TodayCard(rawValue: String(part)), !seen.contains(c) { seen.append(c) }
        }
        for c in TodayCard.allCases where !seen.contains(c) {
            // Just after the card it follows in the usual order, else first.
            let all = TodayCard.allCases
            let before = all[..<all.firstIndex(of: c)!].reversed().first { seen.contains($0) }
            let at = before.flatMap { seen.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
            seen.insert(c, at: at)
        }
        cards = seen
    }

    /// What to save: empty while it's the usual order.
    public var stored: String { self == .standard ? "" : cards.map(\.rawValue).joined(separator: ",") }

    /// The cards of one column (those a layout shows together), in her order.
    public func arrange(_ column: [TodayCard]) -> [TodayCard] {
        cards.filter(column.contains)
    }

    /// Moves `card` one place up (-1) or down (+1) among the cards of `column`, or nil when it's
    /// already first or last there. The cards of other columns keep their places.
    public func moving(_ card: TodayCard, by step: Int, in column: [TodayCard]) -> TodayCardOrder? {
        let shown = arrange(column)
        guard let i = shown.firstIndex(of: card), step != 0 else { return nil }
        let j = i + step
        guard shown.indices.contains(j) else { return nil }
        return swapped(card, shown[j])
    }

    /// Puts `card` just before `target` (dragged onto it), or nil when nothing would change.
    public func moving(_ card: TodayCard, before target: TodayCard) -> TodayCardOrder? {
        guard card != target else { return nil }
        var next = cards.filter { $0 != card }
        next.insert(card, at: next.firstIndex(of: target)!)
        return next == cards ? nil : TodayCardOrder(cards: next)
    }

    private func swapped(_ a: TodayCard, _ b: TodayCard) -> TodayCardOrder {
        var next = cards
        let i = next.firstIndex(of: a)!, j = next.firstIndex(of: b)!
        next.swapAt(i, j)
        return TodayCardOrder(cards: next)
    }
}
