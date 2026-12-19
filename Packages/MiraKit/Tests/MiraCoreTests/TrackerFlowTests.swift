import Foundation
import Testing
@testable import MiraCore

@Suite("Tracker flow rules")
struct TrackerFlowTests {
    @Test func theNamePicksTheKind() {
        #expect(TrackerSuggest.from(name: "Reading")?.choice == .thing)
        #expect(TrackerSuggest.from(name: "Reading")?.itemType == .book)
        #expect(TrackerSuggest.from(name: "Energy")?.choice == .check)
        #expect(TrackerSuggest.from(name: "Water")?.kind == .water)
        #expect(TrackerSuggest.from(name: "Water")?.choice == .number)
        #expect(TrackerSuggest.from(name: "My mantra")?.choice == .words)
        #expect(TrackerSuggest.from(name: "Puerto Rico trip")?.choice == .place)
        #expect(TrackerSuggest.from(name: "Anime")?.itemType == .anime)
        #expect(TrackerSuggest.from(name: "Bedtime reading")?.itemType == .book)
        #expect(TrackerSuggest.from(name: "Sleep")?.kind == .sleep)
        #expect(TrackerSuggest.from(name: "zzz") == nil)
    }

    @Test func aFilmLooksUpUnderShows() {
        #expect(TrackerSuggest.lookupRow(for: .film) == .show)
        #expect(TrackerSuggest.lookupRow(for: .manga) == .manga)
        // Every kind of thing has its own row, and "Nothing" is last.
        for t in ItemType.allCases where t != .film {
            #expect(TrackerSuggest.lookups.contains { $0.type == t }, "\(t) has no row")
        }
        #expect(TrackerSuggest.lookups.last?.type == nil)
    }

    @Test func whereSheStoppedReadsAsThePrototype() {
        #expect(WhereStopped.amount(reaching: 60, from: 40) == 20)
        #expect(WhereStopped.pageLine(60, total: 256) == "Page 60 of 256")
        #expect(WhereStopped.todayLine(from: 40, to: 60) == "Today 40 → 60 · 20 pages")
        #expect(WhereStopped.todayLine(from: 40, to: 41) == "Today 40 → 41 · 1 page")
        #expect(WhereStopped.timeLeft(page: 40, total: 256) == "about 5h left")
        #expect(WhereStopped.timeLeft(page: 250, total: 256) == "about 10m left")
        #expect(WhereStopped.timeLeft(page: 256, total: 256) == nil)
    }

    @Test func olderConfigsStillRead() throws {
        // A tracker saved before the new fields decodes with them empty.
        let old = #"{"mode":"thing","itemType":"book"}"#.data(using: .utf8)!
        let c = try JSONDecoder().decode(TrackerConfig.self, from: old)
        #expect(c.resolvedMode == .thing && c.copy == nil && c.resolvedTile == .widget)
    }
}
