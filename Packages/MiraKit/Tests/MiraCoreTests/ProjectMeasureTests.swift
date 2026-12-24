import Testing
@testable import MiraCore

/// Build 14, 5.18 / 5.20: a project's count and bar always show the same one measure, named.
struct ProjectMeasureTests {
    @Test func milestonesWinAndTheBarFollowsTheWords() {
        let p = ProjectProgress(done: 0, total: 3, reached: 2, milestones: 4)
        #expect(p.words == "2 of 4 milestones")
        #expect(p.fraction == 0.5)
        #expect(p.measured == (2, 4))
        #expect(p.bothWords == "2 of 4 milestones · 0 of 3 tasks")
    }

    @Test func withoutMilestonesItCountsTasks() {
        let p = ProjectProgress(done: 5, total: 12)
        #expect(p.words == "5 of 12 tasks")
        #expect(abs(p.fraction - 5.0 / 12.0) < 0.0001)
        #expect(p.bothWords == "5 of 12 tasks")
        #expect(ProjectProgress(done: 0, total: 1).words == "0 of 1 task")
        #expect(ProjectProgress(done: 0, total: 0, reached: 1, milestones: 1).words == "1 of 1 milestone")
    }

    @Test func zeroShowsAnEmptyTrackAndNothingToCountShowsNothing() {
        let zero = ProjectProgress(done: 0, total: 4)
        #expect(zero.showsBar && zero.fraction == 0 && zero.words == "0 of 4 tasks")
        let none = ProjectProgress(done: 0, total: 0)
        #expect(!none.showsBar && none.words == nil && none.bothWords == nil)
    }

    /// Every caller's words agree with its fraction: the numbers in the words are the fraction's.
    @Test func wordsAndFractionAlwaysAgree() {
        for (done, total, reached, ms) in [(0, 3, 2, 4), (3, 9, 1, 3), (7, 7, 0, 0), (0, 5, 0, 0), (2, 2, 3, 3)] {
            let p = ProjectProgress(done: done, total: total, reached: reached, milestones: ms)
            let (d, t) = p.measured
            #expect(p.words?.hasPrefix("\(d) of \(t) ") == true)
            #expect(p.fraction == Double(d) / Double(t))
        }
    }

    @Test func aDeadlineNotThisYearSaysItsYear() {
        let today = LocalDay(iso: "2026-12-17")!
        #expect(DeadlineWords.date(LocalDay(iso: "2027-08-31")!, today: today) == "Aug 31, 2027")
        #expect(DeadlineWords.date(LocalDay(iso: "2026-12-31")!, today: today) == "Dec 31")
        #expect(DeadlineWords.line(due: LocalDay(iso: "2027-08-31")!, hard: false, today: today) == "Aug 31, 2027")
        #expect(DeadlineWords.line(due: LocalDay(iso: "2027-01-05")!, hard: true, today: today).hasPrefix("Must be done by Jan 5, 2027 · "))
        #expect(DeadlineWords.spoken(due: LocalDay(iso: "2027-08-31")!, hard: false, today: today) == "Aim for Aug 31, 2027")
    }
}

/// Build 14, 5.52: what Search opened last.
struct SearchOpenedTests {
    @Test func newestFirstEachOnceFiveAtMost() {
        var lines: [String] = []
        for i in 0..<7 { lines = SearchOpened.adding(SearchDoc(id: "e:\(i)", kind: .item, title: "thing \(i)"), to: lines) }
        lines = SearchOpened.adding(SearchDoc(id: "e:4", kind: .item, title: "thing 4"), to: lines)
        let docs = lines.compactMap(SearchOpened.doc)
        #expect(docs.map(\.id) == ["e:4", "e:6", "e:5", "e:3", "e:2"])
        #expect(docs.first?.title == "thing 4" && docs.first?.kind == .item)
    }

    @Test func aTitleWithATabStillReadsBack() {
        let d = SearchDoc(id: "m:1#2", kind: .list, title: "oat\tmilk")
        #expect(SearchOpened.doc(SearchOpened.line(d)) == SearchDoc(id: "m:1#2", kind: .list, title: "oat\tmilk"))
    }
}
