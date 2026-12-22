import Foundation
import Testing

/// The design-system guard (Dec 21): screens use MiraDesign's pieces, not new one-off copies.
/// It reads MiraFeatures' sources and counts four patterns per file. Today's copies are listed in
/// `DesignGuardAllowlist.txt` with a count each; a file with more than its count fails. To shrink
/// the list after moving a screen onto a shared piece, lower or delete its line (the test prints
/// where an allowance is larger than needed). Audit: Design/process/design-system-audit.md.
@Suite("Design guard")
struct DesignGuardTests {
    enum Pattern: String, CaseIterable {
        /// `.frame(width: 120)` or `.frame(height: 4)` with a literal number: use a MiraTheme metric.
        case frame
        /// A hand-built tab or segment: selection drawn as `x == y ? ink : sub`. Use `MiraSegment`
        /// or `SectionTabs`.
        case tabs
        /// A toast of its own (a `…Toast`/`…Banner` view or a second `ToastCenter`). Use
        /// `session.show` / `toastHost`.
        case toast
        /// `HStack { Text … Spacer() / Text … }`: a title with trailing words. Use `CardHeader`,
        /// `PageHeader` or `FoldSection`.
        case header
    }

    static let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    static let features = here.deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/MiraFeatures")

    static let frame = try! NSRegularExpression(pattern: #"\.frame\([^)]*?(?<![A-Za-z])(width|height):\s*\d"#)
    static let tabs = try! NSRegularExpression(
        pattern: #"\.foregroundStyle\(\s*[\w.]+\s*==\s*[\w.]+\s*\?\s*MiraTheme\.ink\s*:\s*MiraTheme\.(sub|faint)\s*\)"#)
    static let toast = try! NSRegularExpression(pattern: #"struct\s+\w*(Toast|Snackbar|Banner)\w*\s*:\s*View|ToastCenter\("#)

    /// How often each pattern shows in one file's text.
    static func counts(in text: String) -> [Pattern: Int] {
        let lines = text.components(separatedBy: "\n")
        var out: [Pattern: Int] = [:]
        func n(_ r: NSRegularExpression, _ l: String) -> Int { r.numberOfMatches(in: l, range: NSRange(l.startIndex..., in: l)) }
        func starts(_ l: String, _ word: String) -> Bool { l.drop { $0 == " " || $0 == "\t" }.hasPrefix(word) }
        for (i, l) in lines.enumerated() {
            out[.frame, default: 0] += n(frame, l)
            out[.tabs, default: 0] += n(tabs, l)
            out[.toast, default: 0] += n(toast, l)
            // A header: an HStack whose next six lines hold a Spacer followed at once by a Text.
            if starts(l, "HStack"), i + 2 < lines.count {
                for j in (i + 1)..<min(i + 7, lines.count - 1) where starts(lines[j], "Spacer(") && starts(lines[j + 1], "Text(") {
                    out[.header, default: 0] += 1
                    break
                }
            }
        }
        return out
    }

    static func allowlist() throws -> [String: Int] {
        let text = try String(contentsOf: here.appendingPathComponent("DesignGuardAllowlist.txt"), encoding: .utf8)
        var out: [String: Int] = [:]
        for line in text.components(separatedBy: "\n") where !line.hasPrefix("#") && !line.isEmpty {
            let parts = line.components(separatedBy: "\t")
            guard parts.count == 3, let n = Int(parts[2]) else { continue }
            out["\(parts[0])\t\(parts[1])"] = n
        }
        return out
    }

    @Test("No new one-off frames, tab rows, toasts or headers in MiraFeatures")
    func noNewOneOffs() throws {
        let allowed = try Self.allowlist()
        let files = FileManager.default.enumerator(at: Self.features, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(!files.isEmpty, "MiraFeatures sources not found at \(Self.features.path)")
        var spare: [String] = []
        for url in files {
            let rel = String(url.path.dropFirst(Self.features.path.count + 1))
            let found = Self.counts(in: try String(contentsOf: url, encoding: .utf8))
            for p in Pattern.allCases {
                let have = found[p] ?? 0, may = allowed["\(p.rawValue)\t\(rel)"] ?? 0
                #expect(have <= may, "\(rel): \(have) \(p.rawValue) one-offs, allowed \(may). Use the MiraDesign piece (see DesignGuardTests.Pattern).")
                if have < may { spare.append("\(p.rawValue)\t\(rel)\t\(have)") }
            }
        }
        if !spare.isEmpty { print("Design guard: these allowlist lines can shrink to:\n" + spare.sorted().joined(separator: "\n")) }
    }

    @Test("The guard catches each pattern")
    func catchesEachPattern() {
        let sample = """
        Rectangle().frame(width: 12, height: 4)
        Text(x).foregroundStyle(tab == t ? MiraTheme.ink : MiraTheme.sub)
        struct SavedBanner: View {}
        HStack {
            Text("Title")
            Spacer()
            Text("3")
        }
        Rectangle().frame(width: MiraTheme.Metrics.controlHeight)
        """
        let c = Self.counts(in: sample)
        #expect(c[.frame] == 1)
        #expect(c[.tabs] == 1)
        #expect(c[.toast] == 1)
        #expect(c[.header] == 1)
    }
}
