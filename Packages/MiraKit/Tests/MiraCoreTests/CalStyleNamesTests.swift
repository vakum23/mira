import Testing
@testable import MiraCore

struct CalStyleNamesTests {
    @Test func dayAndWeekShareNamesAndOrder() {
        let day = CalStyleNames.ordered(["Agenda", "Blocks", "Journal", "To do", "Habits"]).map(CalStyleNames.label)
        let week = CalStyleNames.ordered(["Spread", "Blocks", "List"]).map(CalStyleNames.label)
        let phoneWeek = CalStyleNames.ordered(["List", "Blocks", "Spread", "Habits", "Projects"]).map(CalStyleNames.label)
        #expect(day == ["Agenda", "Schedule", "Pages", "Habits", "To do"])
        #expect(week == ["Agenda", "Schedule", "Pages"])
        #expect(phoneWeek == ["Agenda", "Schedule", "Pages", "Habits", "Projects"])
    }
}
