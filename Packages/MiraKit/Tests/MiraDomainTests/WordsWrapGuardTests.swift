import Foundation
import Testing

/// Build 14, 5.99: words someone wrote are never cut to one line where they could wrap. A title,
/// a line or a name wraps up to three lines, the quiet line under it up to two. One line with "…"
/// stays only in a fixed slot on a time grid (a Day or Week block, a Month or Year cell, the
/// all-day strip, Today's hour schedule), where pressing it shows the whole thing, and on a
/// drawn cover. A new `.lineLimit(1)` on someone's words fails here.
@Suite("Words wrap (5.99)")
struct WordsWrapGuardTests {
    static let sources = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Sources")

    /// Someone's words on a line: a title, a captured line's text, a creator, a result's quiet line.
    static let words = try! NSRegularExpression(pattern: #"EmojiTitle\(|\.title\b|\b[a-z]\.text\)|creator|doc\.sub|filedTo|\bwhy\)"#)

    /// The fixed slots, each by what it is. Nowhere else.
    static let allowed: [String: (Int, String)] = [
        "MiraFeatures/Calendar/CalendarPages.swift": (7, "the all-day strip and its chips, Week grid blocks and bars, Month cells and bars"),
        "MiraFeatures/Today/StationerySchedule.swift": (1, "a block on Today's hour schedule"),
        "MiraFeatures/Library/Covers.swift": (2, "words drawn on a cover"),
    ]

    /// Lines in one file that cut someone's words to one line. A modifier on a line of its own
    /// is read with the line above it.
    static func cuts(in text: String) -> [Int] {
        let lines = text.components(separatedBy: "\n")
        var found: [Int] = []
        for (i, l) in lines.enumerated() where l.contains(".lineLimit(1)") {
            let ctx = l.trimmingCharacters(in: .whitespaces).hasPrefix(".") && i > 0 ? lines[i - 1] + l : l
            if words.firstMatch(in: ctx, range: NSRange(ctx.startIndex..., in: ctx)) != nil { found.append(i + 1) }
        }
        return found
    }

    @Test func noOneLineCutOnSomeonesWords() throws {
        for folder in ["MiraFeatures", "MiraDesign"] {
            let root = Self.sources.appendingPathComponent(folder)
            let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)!
                .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
            #expect(!files.isEmpty)
            for url in files {
                let rel = folder + "/" + url.path.dropFirst(root.path.count + 1)
                let n = Self.cuts(in: try String(contentsOf: url, encoding: .utf8))
                let may = Self.allowed[rel]?.0 ?? 0
                #expect(n.count <= may, "\(rel) cuts someone's words to one line at \(n); let it wrap (3 lines, 2 for the quiet line)")
            }
        }
    }

    @Test func theGuardCatchesACut() {
        #expect(Self.cuts(in: "EmojiTitle(t.title).font(x).lineLimit(1)") == [1])
        #expect(Self.cuts(in: "Text(item.title)\n    .lineLimit(1)") == [2])
        #expect(Self.cuts(in: "Text(\"Schedule\").lineLimit(1)").isEmpty)
        #expect(Self.cuts(in: "EmojiTitle(t.title).ownWords()").isEmpty)
    }

    /// The rows named in the spec wrap.
    @Test func theNamedRowsWrap() throws {
        func src(_ p: String) throws -> String { try String(contentsOf: Self.sources.appendingPathComponent(p), encoding: .utf8) }
        #expect(try src("MiraFeatures/Inbox/InboxView.swift").contains("EmojiTitle(f.text).font(MiraTheme.Fonts.serif(15)).foregroundStyle(f.inTrash ? MiraTheme.sub : MiraTheme.ink).ownWords()"))
        #expect(try src("MiraFeatures/Inbox/InboxView.swift").contains("Text(Self.under(f)).font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint).quietWords()"))
        #expect(try src("MiraDesign/MoveToSheet.swift").contains(".ownWords()"))
        #expect(try src("MiraFeatures/Search/SearchView.swift").contains("EmojiTitle(e.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink).ownWords()"))
        #expect(try src("MiraFeatures/Today/TodayCards.swift").contains("EmojiTitle(t.title).font(MiraTheme.Fonts.serif(15.5)).foregroundStyle(MiraTheme.ink).ownWords()"))
    }
}
