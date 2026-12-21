import Testing
@testable import MiraCore

struct CalStyleNamesTests {
    @Test func dayAndWeekShareNamesAndOrder() {
        let day = CalStyleNames.ordered(["Agenda", "Blocks", "Journal", "To do", "Habits"]).map(CalStyleNames.label)
        let week = CalStyleNames.ordered(["Spread", "Blocks", "List"]).map(CalStyleNames.label)
        let phoneWeek = CalStyleNames.ordered(["List", "Blocks", "Spread", "Habits", "Projects"]).map(CalStyleNames.label)
        #expect(day == ["Agenda", "Blocks", "Pages", "Habits", "To do"])
        #expect(week == ["Agenda", "Blocks", "Pages"])
        #expect(phoneWeek == ["Agenda", "Blocks", "Pages", "Habits", "Projects"])
    }
}
