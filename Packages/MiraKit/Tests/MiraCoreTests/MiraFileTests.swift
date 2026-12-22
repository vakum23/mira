import Foundation
import Testing
@testable import MiraCore

/// The Mira file's reading and writing, on plain values: runs anywhere, Linux included.
struct MiraFileTests {
    /// The hand-written example in Design/import/mira-format.md, read from the spec itself, so
    /// the example there has to keep working.
    static func specExample() throws -> Data {
        let spec = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../../Design/import/mira-format.md").standardizedFileURL
        let text = try String(contentsOf: spec, encoding: .utf8)
        let start = try #require(text.range(of: "## Full example"))
        let open = try #require(text.range(of: "```json\n", range: start.upperBound..<text.endIndex))
        let close = try #require(text.range(of: "\n```", range: open.upperBound..<text.endIndex))
        return Data(text[open.upperBound..<close.lowerBound].utf8)
    }

    @Test func theSpecExampleReadsWhole() throws {
        let r = try MiraFile.read(Self.specExample())
        #expect(r.unreadable.isEmpty, "\(r.unreadable.map(\.words))")
        #expect(r.unknown.isEmpty, "\(r.unknown.map(\.words))")
        let f = r.file
        #expect(!f.isBackup)
        #expect(f.areas.map(\.name) == ["🏃 Health", "💼 Career"])
        #expect(f.areas[0].vision == "Strong, rested, and running for fun")
        let run = try #require(f.projects.first)
        #expect(run.deadline?.day.iso == "2027-06-30" && run.deadlineKind?.value == .hard && run.status?.value == .active && run.focus == true)
        #expect(run.milestones.map(\.title) == ["Run a 10k", "Run 18k"])
        let long = try #require(f.tasks.first { $0.title == "Long run" })
        #expect(long.repeat?.rule == .weekly([.saturday]) && long.time?.minute == 8 * 60 && long.duration == 90)
        #expect(f.events.first?.end?.minute == 21 * 60)
        #expect(f.habits.map { $0.rhythm?.rhythm } == [.daily, .onDays([.tuesday, .thursday]), .amountPerDay(8)])
        #expect(f.habits[2].rhythm?.unit == "glasses")
        #expect(f.people.first?.birthday?.day == MonthDay(month: 3, day: 14) && f.people.first?.checkInEvery == 14)
        #expect(f.lists.first?.items.count == 3)
        #expect(f.collections.first?.type?.value == .book)
        #expect(f.trackers.map { $0.kind?.value } == [.number, .number])
        #expect(f.inbox.count == 2)
    }

    @Test func daysTimesAndMoments() throws {
        let both = try MiraDate(text: "2027-01-06 07:00")
        #expect(both.day.iso == "2027-01-06" && both.minute == 7 * 60)
        #expect(try MiraDate(text: "2027-01-06T19:30:00Z").minute == 19 * 60 + 30)
        #expect(try MiraClock(text: "7:30 pm").minute == 19 * 60 + 30)
        #expect(try MiraClock(text: "12am").minute == 0)
        #expect(throws: MiraUnreadable.self) { try MiraClock(text: "noonish") }
        #expect(throws: MiraUnreadable.self) { try MiraDate(text: "2027-13-01") }
        #expect(throws: MiraUnreadable.self) { try MiraDate(text: "2027-02-30") }
        // A moment written and read again is the same to the microsecond, whatever the zone.
        for raw in [0.0, 1.5, 798_765_432.123_456_7, -12.25, 1e9 + 0.000_001] {
            let once = MiraMoment(Date(timeIntervalSinceReferenceDate: raw)).text
            let again = try MiraMoment(text: once).text
            #expect(once == again)
        }
        #expect(MiraMoment(Date(timeIntervalSinceReferenceDate: 0)).text == "2001-01-01T00:00:00Z")
        #expect(try MiraMoment(text: "2001-01-01T02:00:00+02:00").date == Date(timeIntervalSinceReferenceDate: 0))
    }

    @Test func repeatsReadAndWriteTheSame() throws {
        func round(_ r: RepeatRule) throws -> RepeatRule {
            try JSONDecoder().decode(MiraRepeat.self, from: JSONEncoder().encode(MiraRepeat(r))).rule
        }
        var until = RepeatRule.weekdays
        until.until = LocalDay(iso: "2027-12-31")
        for r in [RepeatRule.daily, .weekdays, until, .weekly([.monday, .friday]), .monthly,
                  RepeatRule(freq: .custom, every: 2, unit: .week, days: [.monday]),
                  RepeatRule(freq: .custom, every: 12, unit: .month), RepeatRule(freq: .custom, every: 3, unit: .day)] {
            #expect(try round(r) == r)
        }
        let yearly = try JSONDecoder().decode(MiraRepeat.self, from: Data(#"{"every":1,"unit":"year"}"#.utf8))
        #expect(yearly.rule == RepeatRule(freq: .custom, every: 12, unit: .month))
        #expect(String(decoding: try JSONEncoder().encode(MiraRepeat(.weekdays)), as: UTF8.self) == #""weekdays""#)
    }

    @Test func oneBadThingDoesntSinkTheFile() throws {
        let json = #"""
        {"mira": 1, "colour": "blue",
         "tasks": [
           {"title": "Fine", "date": "2027-01-04", "mood": "good"},
           {"title": "Bad day", "date": "2027-13-40"},
           {"title": "Bad repeat", "date": "2027-01-04", "repeat": {"every": 1, "unit": "fortnight"}},
           {"date": "2027-01-04"},
           {"title": "Combined", "date": "2027-01-06 07:00"}
         ],
         "projects": [{"title": "Trip", "milestones": [{"title": "Book", "date": "soon"}, {"title": "Pack"}]}],
         "habits": "not a list"}
        """#
        let r = try MiraFile.read(Data(json.utf8))
        #expect(r.file.tasks.map(\.title) == ["Fine", "Combined"])
        #expect(r.file.tasks.last?.date?.minute == 7 * 60)
        #expect(r.file.projects.first?.milestones.map(\.title) == ["Pack"], "the project stays; only its bad milestone goes")
        let why = r.unreadable.map(\.words)
        #expect(why.contains { $0.hasPrefix("Task “Bad day”") && $0.contains("isn't a date") })
        #expect(why.contains { $0.hasPrefix("Task “Bad repeat”") && $0.contains("fortnight") })
        #expect(why.contains { $0.hasPrefix("Task 4") && $0.contains("no title") })
        #expect(why.contains { $0.contains("Milestone “Book” in project “Trip”") || $0.contains("Milestone “Book” in project 1") })
        #expect(why.contains { $0.contains("“habits”") && $0.contains("list") })
        #expect(r.unknown.map(\.words).contains("The file: “colour”"))
        #expect(r.unknown.map(\.words).contains("Task “Fine”: “mood”"))
    }

    @Test func filesThatArentMiraFilesSaySo() {
        func why(_ s: String) -> MiraFileError? {
            do { _ = try MiraFile.read(Data(s.utf8)); return nil } catch { return error as? MiraFileError }
        }
        #expect(why("") == .empty)
        #expect(why("  \n") == .empty)
        #expect(why("not json at all") == .notJSON)
        #expect(why(#"{"mira": 1, "tasks": [}"#) == .notJSON)
        #expect(why(#"{"tasks": []}"#) == .notMira)
        #expect(why(#"[1, 2]"#) == .notMira)
        #expect(why(#"{"mira": 2, "tasks": []}"#) == .newer)
        #expect(why(#"{"version": 1, "nebulaBackup": {}}"#) == .nebula)
        #expect(why(#"{"exportedAt": "x", "items": []}"#) == .oldSummary)
        #expect(why(#"{"mira": 1}"#) == nil, "an empty Mira file is a Mira file")
        #expect(MiraFileError.newer.words.contains("newer Mira"))
    }

    @Test func aFileWrittenReadsBackTheSame() throws {
        var f = MiraFile()
        f.exported = MiraMoment(Date(timeIntervalSinceReferenceDate: 820_000_000.25))
        var a = MiraFile.Area(); a.id = UUID().uuidString; a.name = "Home"; a.order = 2
        f.areas = [a]
        var t = MiraFile.Item(); t.id = UUID().uuidString; t.title = "Water\u{2007}plants"; t.date = MiraDate(LocalDay(iso: "2027-01-04")!)
        t.repeat = MiraRepeat(.weekly([.saturday])); t.time = MiraClock(25 * 60)
        var o = MiraFile.Occurrence(); o.date = t.date; o.skipped = true
        t.history = [o]
        f.tasks = [t]
        var p = MiraFile.Page(); p.date = t.date; p.text = "\u{2007}\u{2007}\nhello"; p.drawing = Data([0, 1, 2, 255])
        var line = MiraFile.PageLine(); line.text = "x"; line.bounds = LineBounds(x: 1, y: 2, width: 3, height: .infinity)
        p.lines = [line]
        f.pages = [p]
        var tr = MiraFile.Tracker(); tr.name = "Reading"; var c = TrackerConfig(mode: .thing); c.itemSince = Date(timeIntervalSinceReferenceDate: 5)
        tr.settings = c
        f.trackers = [tr]
        let data = try f.data()
        let back = try MiraFile.read(data)
        #expect(back.unreadable.isEmpty && back.unknown.isEmpty, "\(back.unreadable.map(\.words)) \(back.unknown.map(\.words))")
        #expect(back.file == f)
        #expect(try back.file.data() == data)
    }

    @Test func shortIdsAreTheSameEveryTime() {
        let a = MiraFileID.uuid("sam-2", section: "people", name: "Sam")
        #expect(a != nil && a == MiraFileID.uuid("SAM-2", section: "people", name: "sam"))
        #expect(a != MiraFileID.uuid("sam-2", section: "areas", name: "Sam"))
        let u = UUID()
        #expect(MiraFileID.uuid(u.uuidString, section: "x", name: "y") == u)
        #expect(MiraFileID.uuid(nil, section: "x", name: "y") == nil)
    }
}
