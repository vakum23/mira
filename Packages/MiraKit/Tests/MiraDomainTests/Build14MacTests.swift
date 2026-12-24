#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
import MiraPreviewData
@testable import MiraDomain
@testable import MiraDesign
@testable import MiraFeatures

/// Build 14, last batch part 3, the Mac app (5.83 to 5.90; 5.82 is done elsewhere).
@MainActor
@Suite("Build 14 Mac")
struct Build14MacTests {
    static let kit = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func source(_ path: String) throws -> String {
        try String(contentsOf: kit.appendingPathComponent("Sources/" + path), encoding: .utf8)
    }

    static func swiftFiles(_ dir: String) -> [URL] {
        let e = FileManager.default.enumerator(at: kit.appendingPathComponent("Sources/" + dir), includingPropertiesForKeys: nil)
        return (e?.allObjects as? [URL] ?? []).filter { $0.pathExtension == "swift" }
    }

    // MARK: 5.83

    @Test("5.83 No page stops short of the window's width")
    func pagesUseTheWholeWidth() throws {
        for url in Self.swiftFiles("MiraFeatures") {
            let src = try String(contentsOf: url, encoding: .utf8)
            #expect(!src.contains("maxWidth: 1180"), "\(url.lastPathComponent) caps its page at 1180")
        }
        // Each of them keeps the shared page edges.
        for page in ["Vision/VisionView.swift", "Library/LibraryView.swift", "Inbox/InboxView.swift"] {
            #expect(try Self.source("MiraFeatures/" + page).contains(".miraPagePadding(miraLayout"), "\(page)")
        }
    }

    // MARK: 5.84

    /// Every label Add can show fits its one width, so nothing beside it moves.
    @Test("5.84 The Mac's Add keeps one width, and every label fits it")
    func addHasOneWidth() throws {
        let d = LocalDay(iso: "2026-12-23")!
        let all: [AddTarget] = [.event(d), .task(day: d, project: nil), .habit, .routine, .project(area: nil), .area,
                                .anytime, .page, .note, .collection, .item, .person, .personTask, .personNote,
                                .list, .line, .anything]
        for t in all {
            #expect(MacTitleBar.addNeeds(t.label) <= MacTitleBar.addWidth, "\(t.label)")
        }
        let root = try Self.source("MiraFeatures/Root/RootView.swift")
        let bar = try #require(root.range(of: "struct MacTitleBar: View {"))
        let body = root[bar.lowerBound...].prefix(6000)
        #expect(body.contains(".frame(width: Self.addWidth, height: 34)"))
    }

    // MARK: 5.85

    @Test("5.85 The Mac's Add says New page on the Notebook; Inbox keeps Add anything")
    func notebookAddsAPage() throws {
        #expect(AddTarget.mac(place: .notebook, spot: nil) == .page)
        #expect(AddTarget.mac(place: .notebook, spot: nil).label == "New page")
        #expect(AddTarget.mac(place: .inbox, spot: nil).label == "Add anything")
        #expect(AddTarget.mac(place: .ask, spot: nil) == .anything)
        #expect(AddTarget.mac(place: .vision, spot: .vision(.projects)) == .project(area: nil))
        // iPhone and iPad still have no + on the notebook.
        #expect(AddTarget.for(place: .notebook, spot: nil) == nil)
        #expect(AddTarget.for(place: .notebook, spot: .notebook) == nil)
        // The notebook does the adding: a new page.
        let nb = try Self.source("MiraFeatures/Notebook/NotebookView.swift")
        #expect(nb.contains(".offersAdd(Device.isMac ? .notebook : nil) { t in if t == .page { newPage() } }"))
    }

    // MARK: 5.86

    @Test("5.86 Settings… (⌘,) is in the app's menu, not Go")
    func settingsInTheAppMenu() throws {
        #expect(!Place.goMenu.contains(.settings))
        #expect(Set(Place.goMenu + [.settings]) == Set(Place.menu))
        #expect(Place.settingsMenuTitle == "Settings…")
        #expect(Place.settings.shortcut.label == "⌘,")
        let menus = try Self.source("MiraFeatures/Root/MacCommands.swift")
        #expect(menus.contains("CommandGroup(replacing: .appSettings)"))
        #expect(menus.contains("ForEach(Place.goMenu)"))
        #expect(!menus.contains("ForEach(Place.menu)"))
    }

    // MARK: 5.87

    @Test("5.87 No keyboard button on the Mac's notebook")
    func noTypeButtonOnMac() {
        #expect(!NotebookBar.showsTypeButton(.mac, mac: true))
        #expect(!NotebookBar.showsTypeButton(.padP, mac: true), "a narrow Mac window too")
        #expect(NotebookBar.showsTypeButton(.phone, mac: false))
        #expect(NotebookBar.showsTypeButton(.padP, mac: false))
    }

    // MARK: 5.88

    @Test("5.88 A dropdown has search only when its list can grow past 8")
    func searchOnlyWhenItGrows() throws {
        #expect(!MiraDropdown.showsSearch(count: 8, fixed: false))
        #expect(MiraDropdown.showsSearch(count: 9, fixed: false))
        #expect(!MiraDropdown.showsSearch(count: 40, fixed: true))
        let form = try Self.source("MiraFeatures/Calendar/EventForm.swift")
        #expect(form.contains(#"noneLabel: "No alert", fixed: true)"#))
        let dd = try Self.source("MiraDesign/Dropdown.swift")
        #expect(dd.contains("if Self.showsSearch(count: options.count, fixed: fixed)"))
    }

    // MARK: 5.89

    /// A timed task whose time has passed goes last; one still to come stays first.
    @Test("5.89 Do these first puts a time already past last")
    func pastTimesGoLast() throws {
        let container = PreviewWorld.makeContainer()
        let context = container.mainContext
        let c = PreviewWorld.commands(context)
        let q = Queries(context)
        let day = PreviewWorld.today.adding(days: 30)
        for i in 0..<9 { _ = try c.add(EntryDraft(kind: .task, title: "chore \(i)", day: day)) }
        var lunch = EntryDraft(kind: .task, title: "lunch", day: day)
        lunch.startMinute = 12 * 60
        _ = try c.add(lunch)
        var call = EntryDraft(kind: .task, title: "call the vet", day: day)
        call.startMinute = 21 * 60 + 30
        _ = try c.add(call)
        let plan = try #require(q.planMyDay(on: day, now: 20 * 60, awake: .standard, weekStart: .monday))
        #expect(plan.keep.contains { $0.title == "call the vet" })
        #expect(!plan.keep.contains { $0.title == "lunch" })
        // A timed task is never moved, past or not.
        #expect(!plan.moves.contains { $0.title == "lunch" || $0.title == "call the vet" })
    }

    @Test("5.89 Do these first: a square box that ticks, a name that opens the task")
    func doTheseFirstHasBoxes() throws {
        let src = try Self.source("MiraFeatures/Today/PlanMyDayCard.swift")
        let row = try #require(src.range(of: "private func firstRow("))
        let body = src[row.lowerBound...].prefix(1400)
        #expect(body.contains("Check(isDone:"))
        #expect(body.contains("session.tick(entry, on: today, leaves: true)"))
        #expect(body.contains("editing = EditorTarget(mode: .edit(entry, day: today))"))
        #expect(src.contains("ForEach(plan.keep, id: \\.id) { t in firstRow(t) }"))
        #expect(!src.contains(#"Text("\(i + 1). \(t.title)")"#))
    }

    // MARK: 5.90

    @Test("5.90 On the Mac a form's buttons are at the bottom right; iPhone and iPad keep the top")
    func macFormsKeepButtonsBottomRight() throws {
        #expect(FormButtons.onTop(mac: false))
        #expect(!FormButtons.onTop(mac: true))
        // A bar hands its buttons to the foot only on a Mac, under a host; never left without them.
        #expect(FormButtons.footed(mac: true, host: true))
        #expect(!FormButtons.footed(mac: true, host: false))
        #expect(!FormButtons.footed(mac: false, host: true))
        let kit = try Self.source("MiraDesign/ProtoKit.swift")
        let bar = try #require(kit.range(of: "public struct FormSheetBar: View {"))
        #expect(kit[bar.lowerBound...].prefix(4000).contains("if FormButtons.footed(host: footHost) {"))
        let sheet = try #require(kit.range(of: "private struct MiraSheetModifier"))
        let mac = try #require(kit.range(of: "#if os(macOS)", range: sheet.upperBound..<kit.endIndex))
        #expect(kit[mac.upperBound...].prefix(300).contains(".formFootHost()"))
        let foot = try Self.source("MiraDesign/FormButtons.swift")
        #expect(foot.contains("Spacer(minLength: 0)\n            content"), "the foot's buttons sit at the right")
        // Every form sheet with the shared bar has a host: `miraSheet` or its own.
        for url in Self.swiftFiles("MiraFeatures") + Self.swiftFiles("MiraDesign") {
            let src = try String(contentsOf: url, encoding: .utf8)
            guard src.contains("FormSheetBar("), url.lastPathComponent != "ProtoKit.swift" else { continue }
            let bars = src.components(separatedBy: "FormSheetBar(").count - 1
            let hosts = src.components(separatedBy: ".miraSheet(").count - 1 + src.components(separatedBy: ".formFootHost(").count - 1
            #expect(hosts >= bars, "\(url.lastPathComponent): \(bars) form bars, \(hosts) hosts")
        }
        // The editor and the event form end their bottom row with Cancel, then the main button.
        for (file, row) in [("MiraDesign/ItemEditor.swift", "Spacer(minLength: 0)\n                cancelButton\n                saveButton"),
                            ("MiraFeatures/Calendar/EventForm.swift", "Spacer(minLength: 0)\n                    cancelButton\n                    saveButton")] {
            #expect(try Self.source(file).contains(row), "\(file)")
        }
    }
}
#endif
