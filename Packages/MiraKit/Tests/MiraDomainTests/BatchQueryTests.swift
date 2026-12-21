#if canImport(SwiftData)
import Foundation
import SwiftData
import Testing
import MiraCore
import MiraModel
@testable import MiraDomain
import MiraServices
import MiraPreviewData

/// UX review W1/P5: the batched reads answer exactly what the one-at-a-time ones did.
@MainActor
struct BatchQueryTests {
    let container = PreviewWorld.makeContainer()
    var context: ModelContext { container.mainContext }
    var queries: Queries { Queries(context) }
    let today = PreviewWorld.today

    @Test func carriedFromInOneReadMatchesEachRead() throws {
        let c = PreviewWorld.commands(context)
        let yesterday = today.adding(days: -1)
        let (planned, _) = try c.add(EntryDraft(kind: .task, title: "planned", day: today))
        let (late, _) = try c.add(EntryDraft(kind: .task, title: "late", day: yesterday))
        let (back, _) = try c.add(EntryDraft(kind: .task, title: "there and back", day: yesterday))
        _ = c.move(late, to: .day(today))
        _ = c.move(back, to: .day(today))
        _ = c.move(back, to: .day(yesterday))
        let all = [planned, late, back]
        let batch = queries.carriedFrom(all)
        for e in all { #expect(batch[e.id] == queries.carriedFrom(e), "\(e.title)") }
        #expect(batch[late.id] == yesterday)
    }

    @Test func movedOnForAWeekMatchesEachDay() throws {
        let c = PreviewWorld.commands(context)
        let from = today.adding(days: -3)
        let (t, _) = try c.add(EntryDraft(kind: .task, title: "carried", day: from))
        _ = c.move(t, to: .day(from.adding(days: 1)))
        let range = today.adding(days: -6)...today
        let week = queries.movedOn(in: range)
        var d = range.lowerBound
        while d <= range.upperBound {
            #expect((week[d] ?? []).map(\.id) == queries.movedOn(from: d).map(\.id), "\(d.iso)")
            d = d.adding(days: 1)
        }
        #expect(week[from]?.map(\.entry.id) == [t.id])
    }
}
#endif
