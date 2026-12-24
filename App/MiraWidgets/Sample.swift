import Foundation
import MiraCore
import WidgetKit

/// The prototype's Thursday, Dec 17 at 1:42 PM: the widget gallery's placeholders and the
/// snapshot tests draw this.
enum Sample {
    static let day = LocalDay(year: 2026, month: 12, day: 17)!
    static let now = day.date(minute: 13 * 60 + 42)

    static let habitRows: [HabitsSnap.Row] = [
        .init(id: "h1", title: "spanish", done: true, note: "12 days"),
        .init(id: "h2", title: "vitamins", done: true, note: "4 days"),
        .init(id: "h3", title: "stretch", done: false, note: "1 of 3 this week"),
    ]
    static let habits = HabitsSnap(rows: habitRows)

    static let today = TodaySnap(
        day: day,
        schedule: [
            .init(id: "e1", title: "lunch", start: 12 * 60, end: 13 * 60, isEvent: true, done: false, note: nil),
            .init(id: "e2", title: "design review", start: 14 * 60, end: 15 * 60, isEvent: true, done: false, note: "deck is in Library"),
            .init(id: "e3", title: "sprint planning", start: 16 * 60, end: 17 * 60, isEvent: true, done: false, note: nil),
            .init(id: "e4", title: "walk", start: 17 * 60 + 30, end: 18 * 60, isEvent: true, done: false, note: "garden shop: seeds"),
            .init(id: "e5", title: "yoga", start: 18 * 60 + 15, end: 19 * 60 + 30, isEvent: true, done: false, note: "leave by 6:05"),
            .init(id: "e6", title: "bake bread", start: 20 * 60, end: 21 * 60, isEvent: true, done: false, note: nil),
        ],
        tasks: [
            .init(id: "t1", title: "plant the basil", start: nil, end: nil, isEvent: false, done: false, note: nil),
            .init(id: "t2", title: "call the vet", start: nil, end: nil, isEvent: false, done: false, note: nil),
            .init(id: "t3", title: "renew passport", start: nil, end: nil, isEvent: false, done: false, note: nil),
            .init(id: "t4", title: "return the library books", start: nil, end: nil, isEvent: false, done: false, note: nil),
            .init(id: "t5", title: "water the ferns", start: nil, end: nil, isEvent: false, done: false, note: nil),
            .init(id: "t6", title: "order prints", start: nil, end: nil, isEvent: false, done: true, note: nil),
        ],
        habits: habitRows,
        trackers: [mood, water, steps, reading])

    static let mood = TrackerSnap(id: "mood", name: "Mood", look: .mood(mood: "calm", loggedAt: day.date(minute: 12 * 60 + 40)),
                                  value: 4, goal: nil, unit: nil, step: 1, stepLabel: "", showsButton: false,
                                  week: [4, 3, 4, 4, nil, nil, nil], weekMoods: ["content", "tired", "calm", "calm", nil, nil, nil], tint: .mood)
    static let moodOpen = TrackerSnap(id: "mood", name: "Mood", look: .mood(mood: nil, loggedAt: nil),
                                      value: 0, goal: nil, unit: nil, step: 1, stepLabel: "", showsButton: false,
                                      week: [4, 3, 4, nil, nil, nil, nil], weekMoods: ["content", "tired", "calm", nil, nil, nil, nil], tint: .mood)
    static let water = TrackerSnap(id: "water", name: "Water", look: .number, value: 5, goal: 8, unit: "glasses", step: 1,
                                   stepLabel: "+1 glass", showsButton: true, week: [8, 6, 7, 5, nil, nil, nil],
                                   weekMoods: Array(repeating: nil, count: 7), tint: .water)
    static let steps = TrackerSnap(id: "steps", name: "Steps", look: .health(source: "Apple Health"), value: 9240, goal: 15000,
                                   unit: nil, step: 0, stepLabel: "", showsButton: false, week: [12000, 15200, 8100, 9240, nil, nil, nil],
                                   weekMoods: Array(repeating: nil, count: 7), tint: .steps)
    static let reading = TrackerSnap(id: "reading", name: "The Salt Orchard",
                                     look: .thing(ThingSnap(kindLabel: "Reading", title: "The Salt Orchard", reached: 142, total: 320,
                                                            unit: "pages", line: "p. 142 of 320 · about 4h left", lastLine: "24 pages yesterday",
                                                            cover: nil, isYes: false, loggedToday: false, asksToFinish: false, finished: false)),
                                     value: 0, goal: 320, unit: "pages", step: 10, stepLabel: "+10 pages", showsButton: true,
                                     week: [20, 0, 24, 0, nil, nil, nil], weekMoods: Array(repeating: nil, count: 7), tint: .accent)
    static let countdown = TrackerSnap(id: "ny", name: "New Year's Day", look: .countdown(big: "15", line: "days to go", title: "New Year's Day"),
                                       value: 0, goal: nil, unit: nil, step: 1, stepLabel: "", showsButton: false,
                                       week: Array(repeating: nil, count: 7), weekMoods: Array(repeating: nil, count: 7), tint: .accent)
    static let sleep = TrackerSnap(id: "sleep", name: "Sleep", look: .number, value: 7.5, goal: 8, unit: "hours", step: 0.5,
                                   stepLabel: "+0.5 hours", showsButton: false, week: [7, 6.5, 8, 7.5, nil, nil, nil],
                                   weekMoods: Array(repeating: nil, count: 7), tint: .sleep)

    static func trackerEntry(_ family: WidgetFamily) -> TrackerEntry {
        TrackerEntry(date: now, trackers: [mood, water, steps, reading, countdown, sleep, moodOpen, water].prefix(8).map { $0 },
                     pencil: "calm 2 days running", today: day, weekStart: .monday)
    }

    static let noticed = NoticedSnap(kind: "Habit streaks", text: "Spanish, twelve days in a row. That's your longest run yet.")

    static let week = WeekSnap(today: day, days: (0..<7).map { i in
        let d = day.adding(days: i)
        let lines: [(String?, String?)] = [
            ("2 PM design review", "then 3 more events · 3 tasks"), ("9 AM dentist", "then 1 task"),
            ("10 AM garden plan", "pick the raised beds"), (nil, nil), ("pack for the trip", "then 2 tasks"),
            ("Christmas Eve", "train home"), ("Christmas Day", nil),
        ]
        return WeekSnap.Day(day: d, first: lines[i].0, sub: lines[i].1)
    })

    static let month: MonthSnap = {
        let first = day.firstOfMonth
        let moods = ["calm", "content", "tired", "calm", "joyful", "calm", "focused", "tired", "calm", "content",
                     "calm", "hopeful", "tired", "calm", "loved", "calm", "calm"]
        let cells = (0..<31).map { i -> MonthSnap.Cell in
            let d = first.adding(days: i)
            return MonthSnap.Cell(day: d, mood: d <= day && i < moods.count && i % 6 != 5 ? moods[i] : nil,
                                  planned: d > day && [18, 19, 23, 24, 25, 31].contains(d.day))
        }
        return MonthSnap(today: day, weekStart: .monday, cells: cells,
                         coming: [.init(title: "Sat 19 · garden plan", sub: "pick the raised beds"),
                                  .init(title: "Thu 24 · Christmas Eve", sub: "train home"),
                                  .init(title: "Fri 1 · New Year's Day", sub: "15 days")],
                         pencil: "mostly calm this month, tired on Mondays", hasMoodTracker: true)
    }()

    static let project = ProjectSnap(id: nil, area: "Home", title: "garden plan", done: 4, total: 10, next: "pick the raised beds",
                                     words: "4 of 10 tasks", fraction: 0.4)
    static let notebook = NotebookSnap(day: day, lines: ["water the plants!!", "walk at 5:30 → 15k", "bread dough after dinner"])
    static let inbox = InboxSnap(count: 4, fromPage: 2, other: 2)
}

