import Foundation
import Testing

/// Build 14, 5.82: on a Mac a scroll view is an AppKit view and takes clicks ahead of SwiftUI
/// drawn over it, so a button bar laid over a scroll view with `.safeAreaInset(edge: .bottom)`
/// can't be clicked. Bars go through the shared `.formButtonBar`, which puts them below the
/// scroll view on a Mac. The few insets left over are named here with why they're safe.
struct FormButtonBarGuardTests {
    /// File → why its bottom inset can't sit over a scroll view on a Mac.
    static let allowed: [String: String] = [
        "MiraDesign/FormButtonBar.swift": "the shared modifier itself: iPhone and iPad only",
        "MiraFeatures/Ask/AskView.swift": "the docked composer shows only on iPhone (`phone && tab == .ask`)",
        "MiraFeatures/Root/RootView.swift": "the iPhone and iPad tab bars; a Mac has its title bar instead",
    ]

    static var sources: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources")
    }

    @Test func noBottomInsetBarOutsideTheSharedModifier() throws {
        let files = FileManager.default.enumerator(at: Self.sources, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        var found: [String] = []
        for f in files {
            let text = try String(contentsOf: f, encoding: .utf8)
            guard text.contains(".safeAreaInset(edge: .bottom") else { continue }
            let rel = f.path.replacingOccurrences(of: Self.sources.path + "/", with: "")
            if Self.allowed[rel] == nil { found.append(rel) }
        }
        #expect(found.isEmpty, "Use .formButtonBar for a bar under a scroll view, not .safeAreaInset(edge: .bottom): \(found)")
    }

    @Test func theFormsUseTheSharedBar() throws {
        for path in ["MiraFeatures/Calendar/EventForm.swift", "MiraDesign/ItemEditor.swift", "MiraDesign/MoveToSheet.swift"] {
            let text = try String(contentsOf: Self.sources.appendingPathComponent(path), encoding: .utf8)
            #expect(text.contains(".formButtonBar"), "\(path)")
        }
    }

    @Test func theSharedBarSitsBelowOnAMac() throws {
        let text = try String(contentsOf: Self.sources.appendingPathComponent("MiraDesign/FormButtonBar.swift"), encoding: .utf8)
        let mac = try #require(text.range(of: "#if os(macOS)"))
        let other = try #require(text.range(of: "#else", range: mac.upperBound..<text.endIndex))
        let macBranch = text[mac.upperBound..<other.lowerBound]
        #expect(macBranch.contains("VStack") && !macBranch.contains("safeAreaInset"))
    }
}
