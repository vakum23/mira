#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraPreviewData

/// Ask on a full planner (Dec 21: "what's left" was a wall of 39 lines): answers summarise, and a
/// question about one thing is answered about that thing.
@MainActor
@Suite("Ask on a full planner")
struct AskFullPlannerTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var commands: Commands { PreviewWorld.commands(context) }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today
    /// A day the sample leaves empty.
    var far: LocalDay { today.adding(days: 1) }

    func engine(minute: Int = 9 * 60) -> AskEngine { AskEngine(queries: queries, today: today, minute: minute) }

    func add(_ title: String, _ day: LocalDay?, at minute: Int? = nil) throws {
        _ = try commands.add(EntryDraft(kind: minute == nil ? .task : .event, title: title, day: day, startMinute: minute,
                                        durationMinutes: minute == nil ? nil : 30, isAnytime: day == nil))
    }

    @Test func aFullDayIsSummarised() throws {
        for i in 0..<20 { try add("🌿 Check in with friend \(i)", far) }
        for i in 0..<12 { try add("errand number \(i) \(["red", "blue"][i % 2])", far) }
        try add("dentist", far, at: 7 * 60)
        let a = engine().answer("what's left tomorrow?")
        let total = queries.items(on: far).filter { $0.kind != .note && $0.status == .open }.count
        #expect(a.lead.hasPrefix("\(total) things tomorrow"))
        #expect(a.rows.first?.text == "7 AM: dentist")
        #expect(a.rows.contains { $0.text == "20 check-ins" })
        #expect(a.rows.count <= AskSummary.timedShown + AskSummary.restShown)
        // Every thing is either on a line, inside "20 check-ins", or in "+N more".
        let more = try #require(a.more)
        #expect(a.rows.count - 1 + 20 + more.count == total)
        #expect(more.place == .day(far))
        #expect(more.label == "+\(more.count) more")
        #expect(a.facts.last?.contains("\(total) in all") == true)
    }

    @Test func aShortDayIsListedInFull() throws {
        let rows = AskSummary.rows([AskThing(title: "a"), AskThing(title: "b", minute: 600)], place: .inbox)
        #expect(rows.rows.map(\.text) == ["10 AM: b", "a"])
        #expect(rows.hidden == 0)
    }

    @Test func repeatsBecomeOneLine() {
        func titles(_ t: [String]) -> [String] { AskSummary.rows(t.map { AskThing(title: $0) }, place: .inbox).rows.map(\.text) }
        #expect(titles(["Check-in with Zoya", "check in with 🌙 Dad", "Check in with Kofi"]) == ["3 check-ins"])
        #expect(titles(["🌿 water ferns", "Water ferns"]) == ["2 × water ferns"])
        #expect(titles(["write to Ama", "write to Theo", "write to June"]) == ["3 that start “write to”"])
        // Two alike are still two things.
        #expect(titles(["lunch with Ama", "lunch with Theo"]) == ["lunch with Ama", "lunch with Theo"])
    }

    @Test func anytimeInboxHabitsAndBirthdaysAreCapped() throws {
        for i in 0..<30 {
            try add("someday \(i) thing", nil)
            _ = try commands.add(EntryDraft(title: "waiting \(i) thing", state: .inbox))
            _ = try commands.addHabit(title: "habit \(i) thing", rhythm: .daily)
            let p = Person(name: "🌿 friend \(i)")
            p.birthday = MonthDay(month: today.adding(days: 3).month, day: today.adding(days: 3).day)
            context.insert(p)
        }
        for (q, place) in [("what's in anytime?", AskPlace.anytime), ("what's in my inbox?", .inbox),
                           ("how are my habits going?", .habits), ("whose birthday is coming up?", .people)] {
            let a = engine().answer(q)
            #expect(a.rows.count <= 5, "\(q)")
            #expect(a.more?.place == place, "\(q)")
            #expect((a.more?.count ?? 0) >= 25, "\(q)")
        }
    }

    // MARK: About one thing

    @Test func aProjectIsFoundByPartOfItsName() throws {
        let (p, _) = try commands.addProject(title: "🥊 compete in the december fight night")
        for i in 0..<4 {
            var d = EntryDraft(title: "train \(i)", isAnytime: true)
            d.project = p
            _ = try commands.add(d)
        }
        for q in ["what's left for fight night?", "what's due for the fight night?", "how is fight night going with 🥊 compete in the december fight night"] {
            let a = engine().answer(q)
            #expect(a.text.contains("fight night is at 0 of 4 tasks"), "\(q): \(a.text)")
            #expect(a.more == AskMore(3, .project(p.id), label: "+3 more to do"))
        }
    }

    @Test func nothingByThatNameSaysSo() {
        for q in ["what's left for the zeppelin club?", "what's due for zeppelin?"] {
            let a = engine().answer(q)
            #expect(a.text.hasPrefix("I couldn’t find anything called “zeppelin"), "\(q): \(a.text)")
            #expect(a.rows.isEmpty && a.facts.isEmpty)
        }
    }

    /// A project's name inside another word isn't a match.
    @Test func aShortNameIsMatchedAsAWord() throws {
        _ = try commands.addProject(title: "art")
        #expect(!engine().answer("when do I start?").text.hasPrefix("Art is"))
    }

    @Test func anAreaIsAnsweredAsAnArea() throws {
        let area = Area(name: "🪁 Kiteflying")
        context.insert(area)
        let (p, _) = try commands.addProject(title: "new sail")
        p.area = area
        var d = EntryDraft(title: "buy ripstop", isAnytime: true)
        d.project = p
        _ = try commands.add(d)
        let a = engine().answer("what's left for kiteflying?")
        #expect(a.lead == "One thing open in 🪁 Kiteflying:")
        #expect(a.rows.map(\.text) == ["buy ripstop"])
    }

    @Test func aPersonIsAnsweredAsAPerson() throws {
        let p = Person(name: "🌙 Quillon")
        p.birthday = MonthDay(month: 1, day: 9)
        context.insert(p)
        #expect(engine().answer("what's left with quillon?").text.hasPrefix("Nothing open with 🌙 Quillon."))
        #expect(engine().answer("when is Quillon’s birthday?").text == "🌙 Quillon’s birthday is Sat, Jan 9, 2027.")
        #expect(engine().answer("when is bartleby's birthday?").text == "I couldn’t find anyone called “bartleby”.")
        var closed = engine()
        closed.readsPeople = false
        #expect(!closed.answer("what's left with quillon?").text.contains("🌙"))
    }

    @Test func aNamedDayIsThatDay() throws {
        let day = today.adding(days: 2)
        try add("quokka errand", day)
        let a = engine().answer("what's left on \(day.weekday.fullName.lowercased())?")
        #expect(a.text.contains("quokka errand"))
        #expect(engine().answer("what's left this week?").text.contains("this week"))
        #expect(engine().answer("what's on tomorrow?").text.contains("tomorrow"))
    }
}
#endif
