import Foundation
import Testing
import MiraCore
import MiraDesign
@testable import MiraFeatures

/// Build 10 (astrid, Dec 21): one + per page, bottom right, adding what the page is about.
@Suite("The one +")
struct FloatingAddTests {
    let day = LocalDay(iso: "2026-12-21")!
    let id = UUID()

    /// Every page in the owner's table: where it is, what the + adds, what VoiceOver hears.
    @Test("Each page's + adds what the page is about")
    func pageMap() {
        let rows: [(Place, AddSpot?, AddTarget?, String?)] = [
            (.today, .today(.day, day), .event(day), "New event"),
            (.today, .today(.todo, day), .task(day: day, project: nil), "New task"),
            (.today, .today(.habits, day), .habit, "New habit"),
            (.calendar, .calendar(day), .event(day), "New event"),
            (.vision, .vision(.projects), .project(area: nil), "New project"),
            (.vision, .vision(.areas), .area, "New area"),
            (.vision, .vision(.habits), .habit, "New habit"),
            (.vision, .vision(.routines), .routine, "New routine"),
            (.vision, .vision(.anytime), .anytime, "New task"),
            (.vision, .project(id), .task(day: nil, project: id), "New task"),
            (.vision, .area("a1"), .project(area: "a1"), "New project"),
            (.vision, .other, .anything, "Add anything"),
            (.library, .notebook, .page, "New page"),
            (.library, .notes, .note, "New note"),
            // Build 13: lists live in Collections; the + makes a list there, and inside one, a line.
            (.library, .collections, .list, "New list"),
            (.library, .list, .line, "New line"),
            (.library, .collection, .item, "New item"),
            (.library, .people, .person, "New person"),
            (.library, .person, .personTask, "New task"),
            (.library, .personNotes, .personNote, "New note"),
            (.inbox, nil, .anything, "Add anything"),
            // No + at all: Ask, the Planner (notebook), an open note or page, Search, Settings.
            (.ask, nil, nil, nil),
            (.notebook, nil, nil, nil),
            (.library, .hidden, nil, nil),
            (.search, nil, nil, nil),
            (.settings, nil, nil, nil),
        ]
        for (place, spot, want, label) in rows {
            let got = AddTarget.for(place: place, spot: spot)
            #expect(got == want, "\(place) \(String(describing: spot))")
            #expect(got?.label == label, "\(place) \(String(describing: spot))")
        }
    }

    @Test("A page that hasn't said where it is, or a spot from another place, adds anything")
    func fallsBackToAddAnything() {
        for place in [Place.today, .calendar, .vision, .library] {
            #expect(AddTarget.for(place: place, spot: nil) == .anything)
        }
        #expect(AddTarget.for(place: .today, spot: .vision(.projects)) == .anything)
        #expect(AddTarget.for(place: .vision, spot: .calendar(day)) == .anything)
        #expect(AddTarget.for(place: .calendar, spot: .list) == .anything)
        // An open note or page hides it wherever it shows.
        #expect(AddTarget.for(place: .vision, spot: .hidden) == nil)
    }

    @Test("The shell opens what it can; the rest is the page's")
    func whoOpens() {
        for t: AddTarget in [.event(day), .task(day: day, project: nil), .habit, .project(area: nil), .area, .anytime, .anything] {
            #expect(t.shellOpens, "\(t)")
        }
        for t: AddTarget in [.routine, .page, .note, .collection, .item, .person, .personTask, .personNote, .list, .line] {
            #expect(!t.shellOpens, "\(t)")
        }
    }

    @Test("Calendar's Week and Year: today when it's in view, else the first day shown")
    func calendarDay() {
        let mon = LocalDay(iso: "2026-12-14")!
        #expect(AddTarget.day(today: day, shown: mon...mon.adding(days: 6)) == mon)
        #expect(AddTarget.day(today: day, shown: day.adding(days: -1)...day.adding(days: 5)) == day)
    }

    @Test("Holding the + offers everything, Add anything first")
    func menu() {
        #expect(AddMenuItem.allCases.map(\.label) == ["Say or write anything", "Note", "Habit", "Project", "Task", "Event"])
    }

    @Test("On Collections the + makes a list; held, it offers a list and a collection first")
    func collectionsHold() throws {
        let target = try #require(AddTarget.for(place: .library, spot: .collections))
        #expect(target == .list)
        #expect(target.heldFirst.map(\.label) == ["New list", "New collection"])
        #expect(AddTarget.event(day).heldFirst.isEmpty && AddTarget.collection.heldFirst.isEmpty)
        #expect(try Self.source("Root/RootView.swift").contains("floatingTarget?.heldFirst"))
    }

    @Test("The button is Apple's 56 points, its menu 264 wide with 54-tall rows")
    func sizes() {
        #expect(FloatingAdd.size == 56 && FloatingAdd.glyph == 25 && FloatingAdd.glyphWeight == 2)
        #expect(FloatingAdd.phoneInset == 16 && FloatingAdd.padInset == 24)
        #expect(FloatingAdd.menuRow == 54 && FloatingAdd.menuWidth == 264 && FloatingAdd.menuGap == 12)
        #expect(FloatingAdd.pageRoom == 88)
    }

    // MARK: One add button per page

    static let features = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Sources/MiraFeatures")

    static func source(_ rel: String) throws -> String {
        try String(contentsOf: features.appendingPathComponent(rel), encoding: .utf8)
    }

    /// The page-level adds the + replaced. Each would be a second way to add the page's own
    /// thing beside the +, so none may come back.
    @Test("No page has a second add button")
    func oneAddPerPage() throws {
        let gone: [(String, String)] = [
            ("Root/RootView.swift", "struct PlusButton"),
            ("Root/RootView.swift", "PlusButton("),
            ("Vision/VisionView.swift", ".accessibilityLabel(\"New project\")"),
            ("Vision/VisionView.swift", "Text(\"New project\") } }"),
            ("Vision/HabitsAndAnytime.swift", "Text(\"New habit\")"),
            ("Vision/HabitsAndAnytime.swift", ".accessibilityLabel(phoneFilter == .routines ? \"New routine\" : \"New habit\")"),
            ("Vision/HabitsAndAnytime.swift", "private var addButton"),
            ("Calendar/EventForm.swift", "struct NewEventButton"),
            ("Calendar/CalendarKit.swift", "NewEventButton("),
            ("Calendar/CalendarPages.swift", "\"Add to this day\""),
            ("Today/TodayCards.swift", "\"Add to the schedule\""),
            ("Today/TodayCards.swift", "Text(\"+ Add\")"),
            ("Library/LibraryView.swift", "Text(\"New note\")"),
            ("Library/LibraryView.swift", "Text(\"New page\")"),
            // The words may appear as the floating +'s own question (New list / New collection); a
            // button of the page's own may not.
            ("Library/LibraryView.swift", "Button(\"New collection\")"),
            ("Library/LibraryView.swift", "Text(\"New collection\")"),
            ("Library/LibraryView.swift", "Text(\"Add person\")"),
            ("Library/CollectionsAndPeople.swift", "LineIcon(.plus, size: 12); Text(\"Add\")"),
        ]
        for (file, text) in gone {
            #expect(!(try Self.source(file)).contains(text), "\(file) has \(text) again: the page's + adds that")
        }
        // The pluses that stay add something other than the page's own thing (a step, a tag, a
        // line to a day, one collection's item), or are the + itself. A new one needs a reason.
        let kept: [String: Int] = [
            "Settings/SettingsView.swift": 1, "Calendar/CalendarPages.swift": 2,
            "Today/TrackerBuilder.swift": 1, "Today/TrackersGrid.swift": 1, "Library/LibraryView.swift": 1,
            "Vision/HabitsAndAnytime.swift": 2, "Library/CollectionsAndPeople.swift": 2, "Library/CollectionSheets.swift": 2,
            "Root/RootView.swift": 1, "Notebook/NotebookView.swift": 1,
            // A milestone's "Add a task" row on a project's page (5.50): it adds a task, not a project.
            "Vision/VisionView.swift": 1,
        ]
        let files = FileManager.default.enumerator(at: Self.features, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(!files.isEmpty)
        for url in files {
            let rel = String(url.path.dropFirst(Self.features.path.count + 1))
            let n = try String(contentsOf: url, encoding: .utf8).components(separatedBy: "LineIcon(.plus").count - 1
            #expect(n <= kept[rel] ?? 0, "\(rel): \(n) pluses, \(kept[rel] ?? 0) allowed. Is it the page's own add? That's the floating +.")
        }
        // Every page that shows the + says what it adds there.
        for rel in ["Vision/VisionView.swift", "Vision/HabitsAndAnytime.swift", "Today/TodayView.swift", "Calendar/CalendarView.swift",
                    "Library/LibraryView.swift", "Library/CollectionsAndPeople.swift"] {
            #expect(try Self.source(rel).contains(".offersAdd("), "\(rel) doesn't tell the + where it is")
        }
    }
}
