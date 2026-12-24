import Testing
import MiraCore
@testable import MiraParse

/// The welcome lists a line by the span its words name, read by the shared date reader.
@Suite("Welcome groups by the span she wrote")
struct WelcomeSpanTests {
    static let thursday = LocalDay(iso: "2026-12-17")!

    /// Build 14, 5.8: it files with no day (Anytime, under This week) and the welcome says This week.
    @Test func thisWeekIsThisWeekThoughFiledWithNoDay() {
        let line = "book a dentist visit this week"
        let day = RuleParser.parse(line, context: ParseContext(pageDay: Self.thursday, people: [], projects: [], habits: [])).day
        #expect(day == nil)
        let span = RuleParser.span(in: line, today: Self.thursday)
        #expect(span == .week)
        #expect(WelcomeGroup.of(day, today: Self.thursday, span: span) == .week)
    }

    @Test func otherLinesKeepTheirDay() {
        #expect(RuleParser.span(in: "water the plants today", today: Self.thursday) == nil)
        #expect(RuleParser.span(in: "plan the party next week", today: Self.thursday) == nil)
        #expect(RuleParser.span(in: "sort the closet this month", today: Self.thursday) == nil)
        #expect(RuleParser.span(in: "clean the garage this weekend", today: Self.thursday) == .week)
        #expect(WelcomeGroup.of(Self.thursday, today: Self.thursday, span: nil) == .today)
    }
}
