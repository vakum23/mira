#if canImport(AppKit)
import Foundation
import Testing
import MiraDesign
@testable import MiraFeatures

/// Build 10: one compact header on every section page. The tabs, then at most one control; never
/// a count line and never an add button. The control row fits its width or scrolls sideways, at
/// every width and text size, and nothing in it is ever cut.
@MainActor
struct PageHeaderTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/\(path)"), encoding: .utf8)
    }

    /// The text sizes from xSmall to AX5, as the factor the header's 14-point Inter grows by
    /// (Apple's subheadline sizes over the default 15).
    static let textScales: [CGFloat] = [12, 13, 14, 15, 17, 19, 21, 25, 30, 36, 42, 49].map { $0 / 15 }
    /// The tabs' 21-point serif grows as title 2 (22 at the default size).
    static let tabScales: [CGFloat] = [19, 20, 21, 22, 24, 26, 28, 34, 39, 44, 50, 56].map { $0 / 22 }
    static let widths: [CGFloat] = [320, 375, 430, 768, 1024]

    @Test func everyPageHasAtMostOneControlRowAndNoAddButton() {
        for page in HeaderPage.allCases {
            #expect(page.control.rows <= 1, "\(page) has \(page.control.rows) control rows")
            #expect(!page.control.adds, "\(page) has an add button in its header")
        }
        // What the owner approved, page by page.
        #expect(HeaderPage.projects.control == .segment(["All", "Active", "Paused", "Someday", "Done"], counted: true))
        #expect(HeaderPage.habits.control == .segment(["Habits", "Routines"], counted: false))
        #expect(HeaderPage.anytime.control == .segment(["My order", "Newest", "By project"], counted: false))
        #expect(HeaderPage.notes.control == .segment(["By topic", "By date"], counted: false))
        // Build 14, 5.47: the search field alone; the floating + adds a page.
        #expect(HeaderPage.notebook.control == .search(button: nil))
        for page in [HeaderPage.areas, .collections, .people] { #expect(page.control == .none) }
    }

    /// The header itself has one slot for a control and nothing that adds, counts or says "New".
    @Test func theHeaderHoldsNoCountLineAndNoPlus() throws {
        let file = try source("MiraDesign/PageHeader.swift")
        // PageHeader alone, up to the top-bar edge pieces that follow it in the file.
        let header = String(file[file.range(of: "public struct PageHeader")!.lowerBound..<file.range(of: "public enum TopBarEdge")!.lowerBound])
        #expect(header.components(separatedBy: "@ViewBuilder").count - 1 == 1, "One control slot, no more")
        for banned in [".plus", "\"New", "Text(\"\\(", "count"] {
            #expect(!header.contains(banned), "The page header has \(banned)")
        }
        // The pages' headers: Vision's and Library's build only the one control.
        let vision = try source("MiraFeatures/Vision/VisionView.swift")
        let visionHeader = String(vision[vision.range(of: "private var listHeader")!.lowerBound..<vision.range(of: "private func backLink")!.lowerBound])
        let library = try source("MiraFeatures/Library/LibraryView.swift")
        let libraryHeader = String(library[library.range(of: "private var header: some View")!.lowerBound..<library.range(of: "private func backBar")!.lowerBound])
        for h in [visionHeader, libraryHeader] {
            #expect(!h.contains(".plus") && !h.contains("\"New") && !h.contains("Add "), "A page header still adds")
        }
        // The removed count lines and their + buttons.
        #expect(!vision.contains("shown.count == 1 ? \"project\" : \"projects\""))
        #expect(!library.contains("\"page\" : \"pages\")\").foregroundStyle(MiraTheme.sub)"))
        let calendar = try source("MiraFeatures/Calendar/CalendarKit.swift")
        #expect(!calendar.contains("NewEventButton("))
    }

    /// Every switch in a header, at every width and text size, either shares the whole row with
    /// each option whole, or scrolls sideways at its own width. Never cut, never wrapped.
    @Test(arguments: [320.0, 375.0, 430.0, 768.0, 1024.0] as [CGFloat])
    func controlRowFitsOrScrolls(width: CGFloat) {
        let room = width - (width < 700 ? 32 : 56)
        for page in HeaderPage.allCases {
            guard case .segment(let labels, let counted) = page.control else { continue }
            for scale in Self.textScales {
                for chosen in labels.indices {
                    let counts: [Int?] = labels.indices.map { counted && $0 == chosen ? 120 : nil }
                    let ideal = labels.indices.map { HeaderFit.optionWidth(labels[$0], count: counts[$0], scale: scale) }
                    let natural = HeaderFit.segmentWidth(labels, counts: counts, scale: scale)
                    if HeaderFit.scrolls(labels, counts: counts, width: room, scale: scale) {
                        #expect(natural > room - 1, "\(page) scrolls at \(width) though it fits")
                    } else {
                        let shares = HeaderFit.shares(ideal, width: room - 2 * HeaderFit.inset, spacing: HeaderFit.spacing)
                        for (i, w) in shares.enumerated() {
                            #expect(w + 0.5 >= ideal[i], "\(page) '\(labels[i])' cut at \(width), ×\(scale): \(w) < \(ideal[i])")
                        }
                        let used = shares.reduce(0, +) + HeaderFit.spacing * CGFloat(shares.count - 1) + 2 * HeaderFit.inset
                        #expect(abs(used - room) < 1, "\(page) doesn't fill the row at \(width)")
                    }
                }
            }
        }
    }

    /// At the default text size on every iPhone, no header switch needs to scroll: the approved
    /// layout is one full-width row ("All 20 | Active | Paused | Someday | Done").
    @Test func phoneSwitchesFitAtTheDefaultSize() {
        for width: CGFloat in [375, 393, 430] {
            for page in HeaderPage.allCases {
                guard case .segment(let labels, let counted) = page.control else { continue }
                let counts: [Int?] = labels.indices.map { counted && $0 == 0 ? 20 : nil }
                #expect(!HeaderFit.scrolls(labels, counts: counts, width: width - 32, scale: 1),
                        "\(page) scrolls at \(width): \(HeaderFit.segmentWidth(labels, counts: counts, scale: 1))")
            }
        }
    }

    /// Equal shares where every option fits one; else each its own and an equal part of the rest.
    @Test func sharesAreEqualWhenTheyCanBe() {
        #expect(HeaderFit.shares([40, 50, 60], width: 304, spacing: 2) == [100, 100, 100])
        #expect(HeaderFit.shares([40, 50, 150], width: 250, spacing: 2) == [42, 52, 152])
        #expect(HeaderFit.shares([40, 50, 150], width: 100, spacing: 2) == [40, 50, 150])
    }

    /// Build 11: Areas is a Vision tab on iPad and Mac as on iPhone, in place of the Focus | Areas
    /// switch that sat over Projects, so Projects keeps one control (its status switch).
    @Test func visionHasTheSameFourTabsOnEveryDevice() throws {
        let four = ["Projects", "Areas", "Habits", "Anytime"]
        for page in [HeaderPage.projects, .areas, .habits, .anytime] {
            #expect(page.tabs(compact: true) == four, "\(page) on iPhone")
            #expect(page.tabs(compact: false) == four, "\(page) on iPad and Mac")
        }
        #expect(VisionView.tabs.map(\.1) == four)
        #expect(VisionView.tabs.map(\.0) == [.projects, .areas, .habits, .anytime])
        let vision = try source("MiraFeatures/Vision/VisionView.swift")
        let list = String(vision[vision.range(of: "struct ProjectsList: View")!.lowerBound..<vision.range(of: "struct AreaCards: View")!.lowerBound])
        #expect(!list.contains("\"Focus\"") && !list.contains("AreaCards("), "Projects still has the Focus | Areas switch")
        #expect(!list.contains("MiraSegment("), "Projects draws a switch of its own besides the header's")
    }

    /// iPad and Mac: the control beside the tabs where both fit, else a row of its own (portrait).
    @Test func iPadPutsTheControlBesideTheTabsWhereItFits() {
        let tabs = HeaderPage.projects.tabs(compact: false)
        let control = HeaderPage.projects.control
        // iPad landscape, sidebar out of the way: one row.
        #expect(HeaderFit.sameRow(tabs: tabs, control: control, width: 1024 - 56, tabScale: 1, textScale: 1))
        // Never beside the tabs when they wouldn't both fit whole.
        for width in Self.widths {
            for i in Self.textScales.indices {
                let room = width - 56
                let beside = HeaderFit.sameRow(tabs: tabs, control: control, width: room,
                                               tabScale: Self.tabScales[i], textScale: Self.textScales[i])
                let need = HeaderFit.tabsWidth(tabs, scale: Self.tabScales[i]) + HeaderFit.besideGap
                    + HeaderFit.controlWidth(control, scale: Self.textScales[i])
                #expect(beside == (need <= room))
            }
        }
        // Tabs alone never take a second row.
        #expect(!HeaderFit.sameRow(tabs: tabs, control: .none, width: 1024, tabScale: 1, textScale: 1))
        // At the largest sizes the 1024-point row is too narrow for both, so the control goes under.
        #expect(!HeaderFit.sameRow(tabs: tabs, control: control, width: 1024 - 56, tabScale: 56 / 22, textScale: 49 / 15))
    }
}
#endif
