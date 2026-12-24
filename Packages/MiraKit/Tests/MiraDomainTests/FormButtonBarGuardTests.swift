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
        "MiraDesign/KeyboardBar.swift": "the keyboard's Done bar, iOS only (`#if os(iOS)`)",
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

    static func swiftFiles() -> [(String, String)] {
        let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        return files.compactMap { f in
            (try? String(contentsOf: f, encoding: .utf8)).map { (f.path.replacingOccurrences(of: sources.path + "/", with: ""), $0) }
        }
    }

    /// Build 14, 5.10 final: a form's buttons are in the shared footer, never a bar at the top.
    @Test func noFormKeepsItsButtonsAtTheTop() {
        let found = Self.swiftFiles().filter { $0.1.contains("FormSheetBar") }.map(\.0)
        #expect(found.isEmpty, "FormSheetBar is gone; use FormSheetTitle and FormFooter in .formButtonBar: \(found)")
    }

    /// The one exception, astrid's accepted Question 3: making and editing a tracker keep Cancel
    /// and Save at the top. Nowhere else.
    static let topBarAllowed: [String: String] = [
        "MiraDesign/ProtoKit.swift": "where TrackerTopBar is defined",
        "MiraFeatures/Today/TrackerBuilder.swift": "Question 3: editing a tracker keeps its buttons at the top",
        "MiraFeatures/Today/TrackerFlow.swift": "Question 3: the tracker steps keep their buttons at the top",
    ]

    @Test func onlyTheTrackerStepsKeepTheirButtonsAtTheTop() throws {
        let found = Self.swiftFiles().filter { $0.1.contains("TrackerTopBar") && Self.topBarAllowed[$0.0] == nil }.map(\.0)
        #expect(found.isEmpty, "Only the tracker steps keep Save at the top (Question 3): \(found)")
        let builder = try String(contentsOf: Self.sources.appendingPathComponent("MiraFeatures/Today/TrackerBuilder.swift"), encoding: .utf8)
        #expect(builder.contains("TrackerTopBar(\"Edit tracker\""))
        let flow = try String(contentsOf: Self.sources.appendingPathComponent("MiraFeatures/Today/TrackerFlow.swift"), encoding: .utf8)
        #expect(!flow.contains("FormFooter("), "the steps keep their own top header")
    }

    /// Every footer is pinned: a file that draws `FormFooter(` puts it in `.formButtonBar`.
    @Test func everyFooterIsPinned() {
        for (file, text) in Self.swiftFiles() where text.contains("FormFooter(") && file != "MiraDesign/ProtoKit.swift" {
            #expect(text.contains(".formButtonBar"), "\(file) draws FormFooter outside .formButtonBar")
            let footers = text.components(separatedBy: "FormFooter(").count - 1
            let pinned = text.components(separatedBy: ".formButtonBar { FormFooter(").count - 1
            #expect(pinned == footers, "\(file): \(footers - pinned) footer(s) not straight inside .formButtonBar")
        }
    }

    @Test func theSharedBarSitsBelowOnAMac() throws {
        let text = try String(contentsOf: Self.sources.appendingPathComponent("MiraDesign/FormButtonBar.swift"), encoding: .utf8)
        let mac = try #require(text.range(of: "#if os(macOS)"))
        let other = try #require(text.range(of: "#else", range: mac.upperBound..<text.endIndex))
        let macBranch = text[mac.upperBound..<other.lowerBound]
        #expect(macBranch.contains("VStack") && !macBranch.contains("safeAreaInset"))
    }

    /// Build 14, 5.10 at the largest text size: New collection ran off the foot of its card sheet
    /// with no Create. On iPhone a card sheet (`miraSheet`) taller than the screen opens full
    /// height, and its form scrolls under the bar: one copy of the form in one scroll view (a
    /// second copy, swapped in as it grew, lost what was typed).
    @Test func aTallCardFormScrollsUnderItsBar() throws {
        let bar = try String(contentsOf: Self.sources.appendingPathComponent("MiraDesign/FormButtonBar.swift"), encoding: .utf8)
        #expect(bar.contains("if inCardSheet {\n            ScrollView { content }"))
        #expect(!bar.contains("ViewThatFits"), "two copies of the form lose what was typed")
        let sheet = try String(contentsOf: Self.sources.appendingPathComponent("MiraDesign/ProtoKit.swift"), encoding: .utf8)
        #expect(sheet.contains(".environment(\\.inCardSheet, true)"))
        #expect(sheet.contains(".fixedSize(horizontal: false, vertical: fits(fitted))"))
        #expect(sheet.contains("fits(fitted) ? SheetFit.detents(content: fitted) : [.large]"))
        // The iPad's centred sheet too: a form taller than the screen scrolls at the tallest height.
        #expect(sheet.contains(".environment(\\.inCardSheet, !fits(fitted))"))
        #expect(sheet.contains("idealHeight: fits(fitted) ? nil : Self.tallest"))
        // With the keys up an iPhone form gets the room above them and scrolls under its bar; held
        // at its own height, a small iPhone's number pad covered Set the total's Save.
        #expect(sheet.contains(".fixedSize(horizontal: false, vertical: fits(fitted) && !keyboardUp)"))
        #expect(sheet.contains("guard fits(fitted), !keyboardUp else { return }"))
        #expect(sheet.contains("keyboardWillShowNotification)) { _ in keyboardUp = true }"))
        #expect(sheet.contains("keyboardWillHideNotification)) { _ in keyboardUp = false }"))
    }
}
