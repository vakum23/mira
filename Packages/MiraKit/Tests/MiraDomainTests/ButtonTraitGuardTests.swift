import Foundation
import Testing

/// Build 14, 5.91: project, area, habit and search cards said "button" to VoiceOver and Voice
/// Control but did nothing when pressed that way. `.accessibilityElement(children: .ignore)` on a
/// Button (or a tap gesture standing in for one) drops the press, and `.isButton` only names it.
/// Every element that claims the button trait after replacing its own accessibility, or that opens
/// by a tap gesture, must declare `.accessibilityAction` beside the trait.
struct ButtonTraitGuardTests {
    static var sources: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
    }

    @Test func noButtonTraitWithoutAPress() throws {
        let files = FileManager.default.enumerator(at: Self.sources, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        var bad: [String] = []
        for f in files {
            let lines = try String(contentsOf: f, encoding: .utf8).components(separatedBy: "\n")
            for (i, line) in lines.enumerated() where line.contains(".isButton") {
                let before = lines[max(0, i - 8)..<i].joined(separator: "\n")
                let replaced = before.contains("accessibilityElement(children: .ignore)")
                    || before.contains(".accessibilityElement()")
                    || before.contains(".onTapGesture")
                guard replaced else { continue }
                let after = lines[i..<min(lines.count, i + 8)].joined(separator: "\n")
                if !after.contains(".accessibilityAction") {
                    bad.append("\(f.lastPathComponent):\(i + 1)")
                }
            }
        }
        #expect(bad.isEmpty, "A button trait with no accessibilityAction: \(bad)")
    }

    /// The places 5.91 named open by an accessibility press.
    @Test func theNamedCardsHaveAPress() throws {
        for (path, min) in [("MiraFeatures/Vision/ProjectRows.swift", 2), ("MiraFeatures/Vision/VisionView.swift", 1),
                            ("MiraFeatures/Vision/HabitsAndAnytime.swift", 2), ("MiraFeatures/Search/SearchView.swift", 2)] {
            let text = try String(contentsOf: Self.sources.appendingPathComponent(path), encoding: .utf8)
            #expect(text.components(separatedBy: ".accessibilityAction").count - 1 >= min, "\(path)")
        }
    }
}
