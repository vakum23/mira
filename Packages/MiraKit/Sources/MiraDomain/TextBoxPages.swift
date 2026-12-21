import Foundation
import SwiftData
import MiraCore
import MiraModel

// Typed lines as boxes on the page. The words stay in `typedText`, one per line. When a line was
// typed further down than the lines before it would put it (after handwriting, or where she
// tapped), the line above it in `typedText` says how far: that many figure spaces. Everything
// that reads typed text already skips lines that are only spaces, so nothing else sees it, older
// versions of Mira included.

extension Page {
    /// A figure space (U+2007): nobody types one, so blank lines that are already in a page's
    /// words (from an import, say) are never taken for a place.
    static let placeMark: Character = "\u{2007}"

    static func placeLine(_ row: Int) -> String { String(repeating: placeMark, count: max(1, row)) }

    static func placeRow(_ raw: some StringProtocol) -> Int? {
        !raw.isEmpty && raw.allSatisfy { $0 == placeMark } ? raw.count : nil
    }

    private var allRaw: [String] {
        (typedText ?? "").split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    /// Whether a raw line is one of `textLines`.
    private static func isWords(_ raw: String) -> Bool {
        !raw.trimmingCharacters(in: .whitespaces).isEmpty && !raw.hasPrefix("# ")
    }

    /// The first ruled line each of `textLines` may sit on; 0 when it just follows the one before.
    public var textLineRows: [Int] {
        var out: [Int] = []
        var row = 0
        for raw in allRaw {
            if let r = Self.placeRow(raw) { row = r } else if Self.isWords(raw) { out.append(row); row = 0 }
        }
        return out
    }

    /// The next line typed becomes the heading: nothing is on the page yet.
    public var isUntouched: Bool {
        heading == nil && textLines.isEmpty && (drawing ?? Data()).isEmpty && (lines ?? []).isEmpty
    }

    /// Puts a line into the page's words, before text line `index`, with its place when it has one.
    func insertRaw(_ stored: String, before index: Int, row: Int?) {
        var raw = (typedText ?? "").isEmpty ? [] : allRaw
        let words = raw.indices.filter { Self.isWords(raw[$0]) }
        var at = words.indices.contains(index) ? words[index] : raw.count
        // Above the next line's own place, so that stays with it.
        if at < raw.count, at > 0, Self.placeRow(raw[at - 1]) != nil { at -= 1 }
        raw.insert(contentsOf: (row.map { [Self.placeLine($0)] } ?? []) + [stored], at: at)
        typedText = raw.joined(separator: "\n")
    }

    /// Takes one line back out, with its place. Of two with the same words, the one with this
    /// place, then the last.
    func removeRaw(_ stored: String, row: Int?) {
        var raw = allRaw
        func place(_ i: Int) -> Int? { i > 0 ? Self.placeRow(raw[i - 1]) : nil }
        let same = raw.indices.filter { raw[$0] == stored }
        guard let i = same.last(where: { place($0) == row }) ?? same.last else { return }
        let hasPlace = place(i) != nil
        raw.remove(at: i)
        if hasPlace { raw.remove(at: i - 1) }
        typedText = raw.joined(separator: "\n")
    }
}

extension Commands {
    /// Adds a typed line where the page showed it would land: before text line `index` (nil: after
    /// them all), no higher than ruled line `row` (nil: right after the line before it). Undo takes
    /// away this line only, whatever was added after it.
    ///
    /// With `headingIfFirst`, the first line typed on an empty page becomes its heading.
    public func typeLine(_ text: String, on page: Page, before index: Int? = nil, row: Int? = nil,
                         headingIfFirst: Bool = false) -> Undo {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return Undo("Nothing added") {} }
        let heading = headingIfFirst && page.isUntouched
        let stored = heading ? "# " + t : t
        let place = heading ? nil : row.flatMap { $0 > 0 ? $0 : nil }
        let before = page.typedText
        let updated = page.updatedAt
        page.insertRaw(stored, before: index ?? .max, row: place)
        page.updatedAt = Date()
        try? context.save()
        return Undo(heading ? "Heading added" : "Line added") { [self] in
            page.removeRaw(stored, row: place)
            if (page.typedText ?? "").isEmpty { page.typedText = before == nil ? nil : "" }
            if page.typedText == before { page.updatedAt = updated }
            try? self.context.save()
        }
    }
}
