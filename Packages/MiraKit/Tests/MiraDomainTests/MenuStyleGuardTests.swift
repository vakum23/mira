import Foundation
import Testing

/// Build 14, 5.93: a `Menu` with no style is an empty grey box on a Mac. Every menu is a
/// `MiraMenu`; a bare `Menu` is allowed only as a submenu inside another menu.
struct MenuStyleGuardTests {
    /// File → why its bare `Menu` is fine.
    static let allowed: [String: String] = [
        "MiraDesign/MiraMenu.swift": "the shared menu itself",
        "MiraDesign/Reorderable.swift": "a submenu inside a context menu",
    ]

    static var sources: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
    }

    @Test func everyMenuIsAMiraMenu() throws {
        let bare = try NSRegularExpression(pattern: #"(?<![A-Za-z])Menu\s*(\{|\()"#)
        let files = FileManager.default.enumerator(at: Self.sources, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        var found: [String] = []
        for f in files {
            let rel = f.path.replacingOccurrences(of: Self.sources.path + "/", with: "")
            guard Self.allowed[rel] == nil else { continue }
            let lines = try String(contentsOf: f, encoding: .utf8).components(separatedBy: "\n")
            for (i, line) in lines.enumerated() where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                if bare.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil { found.append("\(rel):\(i + 1)") }
            }
        }
        #expect(found.isEmpty, "Use MiraMenu, not a bare Menu: \(found)")
    }
}
