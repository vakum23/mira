import Foundation

/// What a card shows first when a day holds more than fits, with the rest one tap away.
public enum FullDay {
    /// Which rows stay in sight: the open ones first, in their own order, up to `limit`. A list
    /// only a little longer than that shows whole.
    ///
    /// `holding` is what was in sight before. Those rows stay put when they're ticked, so the next
    /// tap never lands on a row that just moved up; once they're all done, the next open ones come.
    public static func inSight<ID: Hashable>(_ all: [ID], done: Set<ID>, holding: [ID] = [], limit: Int = 6) -> [ID] {
        guard all.count > limit + 2 else { return all }
        let open = all.filter { !done.contains($0) }
        let known = Set(all)
        var picked = holding.filter(known.contains)
        if !open.isEmpty, picked.allSatisfy(done.contains) { picked = [] }
        for id in open + all.filter(done.contains) where picked.count < limit && !picked.contains(id) { picked.append(id) }
        let chosen = Set(picked)
        return all.filter(chosen.contains)
    }

    /// The first rows of a long list and the rest; one or two over the limit isn't worth a fold.
    public static func split<T>(_ all: [T], limit: Int) -> (first: [T], rest: [T]) {
        all.count > limit + 2 ? (Array(all.prefix(limit)), Array(all.dropFirst(limit))) : (all, [])
    }

    /// "call mom, stretch, buy a lamp and 31 more".
    public static func names(_ all: [String], limit: Int = 3) -> String {
        guard all.count > limit + 1 else { return all.joined(separator: ", ") }
        return all.prefix(limit).joined(separator: ", ") + " and \(all.count - limit) more"
    }
}

/// How tracker tiles share a card's width.
public enum TileGrid {
    public static let gap = 12.0
    /// Under this a tile puts its words below its picture instead of beside it.
    public static let narrow = 190.0

    /// As many columns as asked for, while each tile keeps room for its words.
    public static func columns(width: Double, most: Int, largeText: Bool = false) -> Int {
        guard width > 0 else { return max(1, most) }
        let least = largeText ? 240.0 : 145
        return min(max(1, most), max(1, Int((width + gap) / (least + gap))))
    }

    public static func width(span: Int, columns: Int, of width: Double) -> Double {
        let cell = max(0, (width - Double(columns - 1) * gap) / Double(columns))
        return cell * Double(span) + Double(span - 1) * gap
    }

    /// Packs tiles into rows, each going up into the first row with room, so a wide tile never
    /// leaves a hole. Gives back the tiles' places in each row.
    public static func rows(spans: [Int], columns: Int) -> [[Int]] {
        var rows: [(used: Int, tiles: [Int])] = []
        for (i, raw) in spans.enumerated() {
            let span = min(max(1, raw), columns)
            if let r = rows.firstIndex(where: { $0.used + span <= columns }) {
                rows[r].used += span
                rows[r].tiles.append(i)
            } else {
                rows.append((span, [i]))
            }
        }
        return rows.map(\.tiles)
    }
}

/// Tasks that begin with the same three words ("Check in with …") gather under that phrase in a
/// long list, so twenty of them read as one line (UX review P2).
public enum SimilarTasks {
    /// The phrase three or more titles share, and which of them share it; in first-seen order.
    public static func groups<ID: Hashable>(_ titled: [(id: ID, title: String)], least: Int = 3) -> [(name: String, ids: [ID])] {
        var order: [String] = []
        var byKey: [String: (name: String, ids: [ID])] = [:]
        for t in titled {
            let words = t.title.split(whereSeparator: \.isWhitespace)
            guard words.count > 3 else { continue }
            let name = words.prefix(3).joined(separator: " ")
            let key = name.lowercased()
            if byKey[key] == nil { order.append(key); byKey[key] = (name, []) }
            byKey[key]?.ids.append(t.id)
        }
        return order.compactMap { byKey[$0] }.filter { $0.ids.count >= least }
    }
}
