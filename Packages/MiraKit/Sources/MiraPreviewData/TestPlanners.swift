import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraDomain

/// Made-up planners for the component, layout and data tests (build 10): nothing at all, a
/// handful, a very full life, and the text that breaks layouts: right to left, Chinese, Japanese
/// and Korean with long unbroken runs, emoji, very long titles, nothing optional filled in, huge
/// counts, and dates in 1970 and 2099. Every title is invented and generic; none comes from
/// anyone's real planner or backup.
public enum TestPlanner: String, CaseIterable, Sendable, CustomStringConvertible {
    case empty, light, veryFull, rightToLeft, cjk, emoji, longTitles, bare, hugeCounts, farDates

    public var description: String { rawValue }

    /// The planner's today: Dec 17, 2026, as the demo day.
    public static var today: LocalDay { LocalDay(iso: "2026-12-17")! }

    /// An in-memory store holding this planner.
    @MainActor public func makeContainer() -> ModelContainer {
        let container = try! MiraStoreFactory.makeContainer(.preview)
        seed(into: container.mainContext)
        return container
    }

    @MainActor public func commands(_ context: ModelContext) -> Commands {
        Commands(context: context, today: { Self.today })
    }

    /// Titles in this planner's voice, for laying a single piece out with it (a row, a chip, a
    /// dropdown). Never empty: the empty planner offers the empty title.
    public var titles: [String] {
        switch self {
        case .empty: [""]
        case .light: ["Water the plants", "Call the bank", "Dentist"]
        case .veryFull: Self.full.prefix(4).map { $0 } + ["Item 487 of the spring clean list"]
        case .rightToLeft: Self.rtl
        case .cjk: Self.cjkTitles
        case .emoji: Self.emojiTitles
        case .longTitles: Self.long
        case .bare: ["Untitled thing", "x"]
        case .hugeCounts: ["12,345,678 steps", "Chapter 1,999 of 2,000", "Task 9,999"]
        case .farDates: ["Ring in 2100", "Since 1970", "The very first day"]
        }
    }

    // MARK: Words

    static let full = ["Plan the week", "Pick up the parcel", "Book the boiler service", "Return the library books",
                       "Draft the newsletter", "Tidy the shed", "Order printer ink", "Reply to the school",
                       "Pay the water bill", "Prep lunches", "Fix the bike light", "Sort the photos"]
    static let rtl = ["مراجعة الميزانية الشهرية مع الفريق", "קניות לשבת ותיקון הברז במטבח", "اجتماع",
                      "Call אבא about the trip", "قراءة ٢٠ صفحة من كتاب جديد قبل النوم"]
    static let cjkTitles = ["整理书架并把旧书捐给社区图书馆然后去超市买菜准备晚饭",
                            "週末に部屋の大掃除をしてから友達と映画を見に行く予定",
                            "주말에 대청소하고 친구랑 영화 보러 가기",
                            "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめも",
                            "会议"]
    static let emojiTitles = ["🧺🧺🧺", "👩‍👩‍👧‍👦 Family dinner 🍝", "🇬🇭🇯🇵🇧🇷 trip ideas", "✅ done thing", "🎉",
                              "🏃🏽‍♀️ Run 5k then 🧘 stretch then 💧 drink water"]
    static let long = [
        "Go through every single drawer in the kitchen and the hallway cupboard and put aside everything we have not used in the last two years so it can go to the charity shop on Saturday morning",
        "Pneumonoultramicroscopicsilicovolcanoconiosis",
        "Donaudampfschifffahrtsgesellschaftskapitänsmützenhalterung reparieren lassen",
        "https://example.com/a/very/long/link/that/has/no/spaces/at/all/and/keeps/on/going/forever",
    ]

    // MARK: Seeding

    @MainActor public func seed(into context: ModelContext) {
        let today = Self.today
        switch self {
        case .empty:
            break
        case .light:
            let home = Area(name: "Home")
            context.insert(home)
            let p = Project(title: "Paint the spare room", why: "A calm place for guests")
            p.area = home
            context.insert(p)
            let m = Milestone(title: "Colours picked", order: 0)
            m.project = p
            context.insert(m)
            for (i, t) in ["Buy sample pots", "Move the bed"].enumerated() {
                let e = Entry(kind: .task, title: t, isAnytime: true)
                e.project = p
                e.milestone = i == 0 ? m : nil
                e.sortOrder = Double(i)
                context.insert(e)
            }
            context.insert(Entry(kind: .task, title: "Water the plants", day: today))
            context.insert(Entry(kind: .task, title: "Call the bank", day: today, startMinute: 10 * 60, durationMinutes: 30))
            context.insert(Entry(kind: .event, title: "Dentist", day: today, startMinute: 14 * 60, durationMinutes: 60))
            context.insert(Entry(kind: .note, title: "Gift ideas"))
            context.insert(Habit(title: "Stretch", rhythm: .daily))
            context.insert(Person(name: "Sam", about: "neighbour"))
            let c = LibraryCollection(title: "Films to watch", style: .poster)
            context.insert(c)
            context.insert(CollectionItem(title: "A quiet film", status: "want", collection: c))
        case .veryFull:
            fill(context, titles: Self.full, scale: 1)
        case .rightToLeft:
            fill(context, titles: Self.rtl, scale: 0.15)
        case .cjk:
            fill(context, titles: Self.cjkTitles, scale: 0.15)
        case .emoji:
            fill(context, titles: Self.emojiTitles, scale: 0.15)
        case .longTitles:
            fill(context, titles: Self.long, scale: 0.15)
        case .bare:
            // Nothing optional: no notes, no dates, no area, no project, no times, no why.
            context.insert(Area(name: ""))
            context.insert(Project(title: "Untitled thing"))
            let m = Milestone(title: "", order: 0)
            context.insert(m)
            context.insert(Entry(kind: .task, title: "x"))
            context.insert(Entry(kind: .task, title: "Untitled thing", day: today))
            context.insert(Entry(kind: .event, title: "Untitled thing", day: today))
            context.insert(Entry(kind: .event, title: "No length", day: today, startMinute: 9 * 60))
            context.insert(Entry(kind: .note, title: ""))
            context.insert(Entry(kind: .task, title: "Inbox line", state: .inbox))
            context.insert(Habit(title: "x", rhythm: .amountPerDay(0)))
            context.insert(Person(name: ""))
            context.insert(LibraryCollection(title: "", style: .box))
            context.insert(Tracker(kind: .custom, name: "", style: .count))
        case .hugeCounts:
            let p = Project(title: "Chapter 1,999 of 2,000")
            context.insert(p)
            var milestones: [Milestone] = []
            for k in 0..<120 {
                let m = Milestone(title: "Part \(k + 1)", order: k)
                m.project = p
                context.insert(m)
                milestones.append(m)
            }
            for i in 0..<2_000 {
                let e = Entry(kind: .task, title: "Task \(i + 1)", isAnytime: true)
                e.project = p
                e.milestone = milestones[i % milestones.count]
                e.sortOrder = Double(i)
                if i % 3 == 0 { e.status = .done }
                context.insert(e)
            }
            for i in 0..<150 { context.insert(Entry(kind: .task, title: "Task 9,\(String(format: "%03d", i))", day: today)) }
            let h = Habit(title: "Walk", rhythm: .amountPerDay(12_345_678), unit: "steps")
            context.insert(h)
            for d in 0..<1_100 { context.insert(HabitLog(day: today.adding(days: -d), value: 12_345_678, habit: h)) }
            let t = Tracker(kind: .steps, name: "12,345,678 steps", style: .number, unit: "steps", goal: 99_999_999)
            context.insert(t)
            for d in 0..<400 { context.insert(TrackerLog(day: today.adding(days: -d), value: 12_345_678, tracker: t)) }
            let c = LibraryCollection(title: "Everything", style: .shelf)
            context.insert(c)
            for i in 0..<600 { context.insert(CollectionItem(title: "Book \(i + 1)", status: "finished", collection: c)) }
        case .farDates:
            let first = LocalDay(iso: "1970-01-01")!, last = LocalDay(iso: "2099-12-31")!
            let p = Project(title: "Ring in 2100", why: "Long plans")
            p.deadline = last
            p.deadlineKind = .hard
            context.insert(p)
            let m = Milestone(title: "Halfway", order: 0, day: LocalDay(iso: "2063-06-30")!)
            m.project = p
            context.insert(m)
            let old = Entry(kind: .task, title: "Since 1970", day: first, startMinute: 0, durationMinutes: 24 * 60 - 5)
            old.repeatRule = RepeatRule(freq: .monthly)
            context.insert(old)
            context.insert(Entry(kind: .event, title: "The very first day", day: first, startMinute: 9 * 60, durationMinutes: 60))
            let late = Entry(kind: .task, title: "Ring in 2100", day: last, startMinute: 23 * 60 + 55, durationMinutes: 5)
            late.project = p
            context.insert(late)
            context.insert(Entry(kind: .event, title: "Late night", day: today, startMinute: 23 * 60 + 30, durationMinutes: 240))
            context.insert(Entry(kind: .task, title: "Midnight", day: today, startMinute: 0, durationMinutes: 15))
            context.insert(Person(name: "Leap", about: "born on the 29th", birthday: MonthDay(month: 2, day: 29, year: 1972)))
            let h = Habit(title: "Since 1970", rhythm: .daily)
            context.insert(h)
            context.insert(HabitLog(day: first, habit: h))
            context.insert(HabitLog(day: last, habit: h))
            let t = Tracker(kind: .countdown, name: "Until 2099", style: .count)
            t.targetDay = last
            context.insert(t)
        }
        try? context.save()
    }

    /// A whole life in these words: areas, projects with milestones, Anytime and today's tasks
    /// (many at overlapping times), events, habits, people, collections, notes and inbox lines.
    /// `scale` 1 is hundreds of tasks; text planners use fewer of each, in their own words.
    @MainActor private func fill(_ context: ModelContext, titles: [String], scale: Double) {
        let today = Self.today
        func n(_ count: Int) -> Int { max(2, Int((Double(count) * scale).rounded())) }
        func t(_ i: Int) -> String { titles[i % titles.count] }
        let areas = (0..<n(12)).map { i in Area(name: t(i), sortOrder: Double(i)) }
        areas.forEach(context.insert)
        var projects: [Project] = []
        for i in 0..<n(40) {
            let p = Project(title: t(i + 1), why: i % 2 == 0 ? t(i + 2) : "", status: i % 9 == 8 ? .someday : .active, isFocus: i < 3)
            p.area = i % 4 == 3 ? nil : areas[i % areas.count]
            p.sortOrder = Double(i)
            if i % 3 == 0 { p.deadline = today.adding(days: i * 5 - 20) }
            context.insert(p)
            projects.append(p)
            var ms: [Milestone] = []
            for k in 0..<(i % 6) {
                let m = Milestone(title: t(i + k), order: k, day: k == 0 ? today.adding(days: k + i) : nil)
                m.project = p
                context.insert(m)
                ms.append(m)
            }
            for k in 0..<(i % 7 + 1) {
                let e = Entry(kind: .task, title: t(i * 3 + k), isAnytime: true)
                e.project = p
                e.milestone = ms.isEmpty ? nil : ms[k % ms.count]
                e.sortOrder = Double(k)
                if k % 3 == 1 { e.status = .done }
                context.insert(e)
            }
        }
        for i in 0..<n(300) {
            let e = Entry(kind: .task, title: t(i), isAnytime: true)
            if i % 5 == 0 { e.area = areas[i % areas.count] }
            if i % 7 == 0 { e.body = t(i + 3) }
            e.sortOrder = Double(i)
            context.insert(e)
        }
        // Today: many timed things, overlapping, and many with no time.
        for i in 0..<n(60) {
            let start = 6 * 60 + (i * 25) % (16 * 60)
            let e = Entry(kind: i % 4 == 0 ? .event : .task, title: t(i + 5), day: today,
                          startMinute: start, durationMinutes: [15, 30, 45, 60, 90, 240][i % 6])
            if i % 6 == 2 { e.status = .done }
            context.insert(e)
        }
        for i in 0..<n(80) {
            let e = Entry(kind: .task, title: t(i + 7), day: today)
            if i % 4 == 1 { e.status = .done }
            context.insert(e)
        }
        for i in 0..<n(20) { context.insert(Entry(kind: .event, title: t(i + 2), day: today.adding(days: i % 7 - 3), startMinute: 9 * 60 + i * 30, durationMinutes: 60)) }
        let repeating = Entry(kind: .task, title: t(4), day: today.adding(days: -30))
        repeating.repeatRule = RepeatRule(freq: .daily)
        context.insert(repeating)
        for i in 0..<n(60) {
            let rhythm: HabitRhythm = [.daily, .timesPerWeek(3), .amountPerDay(8), .onDays([.monday, .thursday])][i % 4]
            let h = Habit(title: t(i), rhythm: rhythm, unit: i % 4 == 2 ? "glasses" : nil)
            h.sortOrder = Double(i)
            context.insert(h)
            if i % 2 == 0 { context.insert(HabitLog(day: today, value: 1, habit: h)) }
        }
        for i in 0..<n(80) { context.insert(Person(name: t(i), about: i % 3 == 0 ? t(i + 1) : "")) }
        for i in 0..<n(15) {
            let c = LibraryCollection(title: t(i), style: CollectionStyle.allCases[i % CollectionStyle.allCases.count])
            c.sortOrder = Double(i)
            context.insert(c)
            for k in 0..<(i % 5) { context.insert(CollectionItem(title: t(i + k), creator: k % 2 == 0 ? t(k) : nil, status: "want", collection: c)) }
        }
        for i in 0..<n(30) { context.insert(Entry(kind: .note, title: t(i))) }
        for i in 0..<n(25) { context.insert(Entry(kind: .task, title: t(i + 1), state: .inbox)) }
        let tracker = Tracker(kind: .water, name: t(0), style: .count, unit: "glasses", goal: 8)
        context.insert(tracker)
        context.insert(TrackerLog(day: today, value: 5, tracker: tracker))
    }
}
