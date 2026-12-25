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
        "MiraFeatures/Calendar/CalendarPages.swift": (5, "the all-day strip and its chips, Week grid blocks and bars, Month bars"),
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

    // MARK: Fields (build 14 review, J): her words wrap while she types them too.

    /// One-line fields that may stay one line, each by what it holds: never a line or a title of hers.
    static let oneLineFields: [String: (Int, String)] = [
        "MiraFeatures/Settings/SettingsView.swift": (1, "her name"),
        "MiraFeatures/Calendar/EventForm.swift": (1, "a place"),
        "MiraFeatures/Inbox/InboxView.swift": (2, "what a scribble says, a new collection's name"),
        "MiraFeatures/Ask/AskView.swift": (1, "a question to Mira"),
        "MiraFeatures/Vision/ArchivedFold.swift": (1, "an emoji"),
        "MiraFeatures/Library/CollectionSheets.swift": (2, "a tag, a search"),
        "MiraFeatures/Vision/VisionView.swift": (1, "a search"),
        "MiraFeatures/Search/SearchView.swift": (1, "a search"),
        "MiraFeatures/Root/PlainField.swift": (1, "the one-line form of a field that wraps elsewhere"),
        "MiraDesign/Dropdown.swift": (2, "a search, a new name"),
        "MiraFeatures/Onboarding/OnboardingView.swift": (1, "her name"),
        "MiraDesign/PageHeader.swift": (1, "a search"),
        "MiraDesign/DayTotalSheet.swift": (1, "a number"),
        "MiraDesign/Marks.swift": (1, "a search"),
        "MiraDesign/Pickers.swift": (1, "a date typed in"),
        "MiraDesign/ColorWheel.swift": (1, "a colour code"),
    ]

    /// TextFields in a file that don't grow to more lines.
    static func oneLine(in text: String) -> [Int] {
        let lines = text.components(separatedBy: "\n")
        var found: [Int] = []
        for (i, l) in lines.enumerated() where l.contains("TextField(") && !l.contains("struct ") {
            // The call may run onto the next lines; its axis is in it.
            let call = lines[i..<min(lines.count, i + 12)].joined(separator: " ")
            if !call.contains("axis:") { found.append(i + 1) }
        }
        return found
    }

    @Test func herWordsWrapInTheirFields() throws {
        for folder in ["MiraFeatures", "MiraDesign"] {
            let root = Self.sources.appendingPathComponent(folder)
            let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)!
                .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
            for url in files {
                let rel = folder + "/" + url.path.dropFirst(root.path.count + 1)
                let n = Self.oneLine(in: try String(contentsOf: url, encoding: .utf8))
                let may = Self.oneLineFields[rel]?.0 ?? 0
                #expect(n.count <= may, "\(rel) has a one-line field at \(n); her words wrap: axis: .vertical, with ReturnKey for Return")
            }
        }
    }

    @Test func theFieldGuardCatchesAOneLineField() {
        #expect(Self.oneLine(in: "TextField(\"Step\", text: $s)") == [1])
        #expect(Self.oneLine(in: "TextField(\"Step\", text: ReturnKey.binding($s, onReturn: go),\n    axis: .vertical)").isEmpty)
    }

    /// The fields the review named wrap, and Return still does what it did.
    @Test func theNamedFieldsWrapAndKeepReturn() throws {
        func src(_ p: String) throws -> String { try String(contentsOf: Self.sources.appendingPathComponent(p), encoding: .utf8) }
        let lists = try src("MiraFeatures/Library/ListsInCollections.swift")
        #expect(lists.contains("onReturn: addLine), axis: .vertical)"))
        #expect(lists.contains("onReturn: { returnInLine(index) }), axis: .vertical)"))
        #expect(lists.contains("onReturn: returnInOpened), axis: .vertical)"))
        #expect(try src("MiraDesign/LiveTyping.swift").contains("}), onReturn: submit), axis: .vertical)"))
        #expect(try src("MiraDesign/ItemEditor.swift").contains("ReturnKey.binding($newSubtask, onReturn: addStep), axis: .vertical)"))
        #expect(try src("MiraFeatures/Calendar/EventForm.swift").contains("ReturnKey.binding($draft.title"))
    }
}
