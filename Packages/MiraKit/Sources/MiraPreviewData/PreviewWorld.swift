import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraDomain

/// The prototype's world on Thursday, December 17, 2026, as Swift fixtures.
///
/// SwiftUI previews and tests seed an in-memory store with it, so previews match the
/// prototype screen for screen. The data is the prototype's mock data (js/data.js and
/// js/model.js): no money or body-weight data anywhere.
@MainActor
public enum PreviewWorld {
    /// Dec 17, or the real day when a backup is loaded (its dates are real ones).
    public static let today = UserDefaults.standard.string(forKey: "MiraBackup") == nil ? LocalDay(iso: "2026-12-17")! : LocalDay(Date(), calendar: .current)

    /// An in-memory container already filled with the Dec 17 world.
    public static func makeContainer() -> ModelContainer {
        let container = try! MiraStoreFactory.makeContainer(.preview)
        if let path = backupPath { importBackup(path, into: container.mainContext) } else { seed(into: container.mainContext) }
        return container
    }

    /// Commands pinned to Dec 17.
    public static func commands(_ context: ModelContext) -> Commands {
        Commands(context: context, today: { today })
    }

    private static func day(_ offset: Int) -> LocalDay { today.adding(days: offset) }
    private static func iso(_ s: String) -> LocalDay { LocalDay(iso: s)! }
    private static func at(_ h: Double) -> Int { Int((h * 60).rounded()) }
    /// "2026-12-17 13:48" in the user's time zone.
    static func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: s) ?? Date()
    }

    public static func seed(into context: ModelContext) {
        // -MiraLongTitles YES: the same day with long titles, to check nothing is cut off
        // where there's room (screenshots and UI tests).
        defer { if UserDefaults.standard.bool(forKey: "MiraLongTitles") { lengthenTitles(context) } }
        defer { if UserDefaults.standard.bool(forKey: "MiraBigWorld") { fillTheWorld(context) } }
        defer { if UserDefaults.standard.bool(forKey: "MiraFullDay") { fillTheDay(context) } }
        // -MiraMoreTrackers YES: a film tracker (Endgame, logged today, as astrid had it) and a
        // game tracker, for the tracker button tests.
        defer { if UserDefaults.standard.bool(forKey: "MiraMoreTrackers") { addFilmAndGame(context) } }
        // Areas
        let writing = Area(name: "Writing", sortOrder: 0)
        let side = Area(name: "Side projects", sortOrder: 1)
        [writing, side].forEach(context.insert)

        // People
        let zoya = Person(name: "Zoya", about: "friend · maybe co-hosting the club", birthday: MonthDay(month: 4, day: 3))
        let maria = Person(name: "Maria", about: "friend from work", birthday: MonthDay(month: 8, day: 21))
        let mom = Person(name: "Mom", about: "family", birthday: MonthDay(month: 1, day: 9))
        let kemi = Person(name: "Kemi", about: "friend · dinner saturday", birthday: MonthDay(month: 2, day: 14))
        [zoya, maria, mom, kemi].forEach(context.insert)

        // Projects and milestones
        var projectOrder = 0.0
        func project(_ title: String, why: String, area: Area?, status: ProjectStatus, focus: Bool,
                     deadline: String?, kind: DeadlineKind?) -> Project {
            let p = Project(title: title, why: why, status: status, isFocus: focus)
            p.area = area
            projectOrder += 1
            p.sortOrder = projectOrder
            p.deadline = deadline.map(iso)
            p.deadlineKind = kind
            context.insert(p)
            return p
        }
        func milestone(_ p: Project, _ title: String, _ order: Int, due: String? = nil, tasks: [(String, Bool)]) -> Milestone {
            let m = Milestone(title: title, order: order, day: due.map(iso))
            m.project = p
            context.insert(m)
            for (i, t) in tasks.enumerated() {
                let e = Entry(kind: .task, title: t.0)
                e.project = p
                e.milestone = m
                e.status = t.1 ? .done : .open
                e.sortOrder = Double(i)
                // Planned with the project, weeks ago.
                e.createdAt = Self.date("2026-11-20 19:00").addingTimeInterval(Double(order * 10 + i))
                e.updatedAt = e.createdAt
                context.insert(e)
            }
            return m
        }

        let club = project("social club", why: "a place for interest-based meetups, not partying", area: side,
                           status: .active, focus: true, deadline: "2027-03-31", kind: .hard)
        _ = milestone(club, "name and concept", 0, due: "2026-12-11",
                      tasks: [("pick a name", true), ("write the one-pager", true), ("ask zoya to co-host", true)])
        let venue = milestone(club, "find a venue", 1, due: "2027-02-15",
                              tasks: [("visit three venues", false), ("compare capacity and dates", false)])
        _ = milestone(club, "founding members", 2, due: "2027-03-01",
                      tasks: [("list 40 people to invite", false), ("interest form", false), ("send the invites", false)])
        _ = milestone(club, "first event", 3, due: "2027-03-31",
                      tasks: [("pay the venue deposit", false), ("plan the book swap night", false), ("run of show", false)])

        let stars = project("Of All the Stars", why: "finish the first draft", area: writing,
                            status: .active, focus: true, deadline: "2027-06-30", kind: .soft)
        _ = milestone(stars, "act one · chapters 1 to 6", 0,
                      tasks: [("chapters 1 to 3", true), ("chapters 4 and 5", true), ("chapter 6 · 2,400 words", true)])
        let actTwo = milestone(stars, "act two · chapters 7 to 12", 1, due: "2027-02-28",
                               tasks: [("ch 8 beats", true), ("draft ch 8", false), ("chapters 9 to 12", false)])
        _ = milestone(stars, "act three · chapters 13 to 24", 2, due: "2027-05-31",
                      tasks: [("outline the ending", false), ("chapters 13 to 18", false), ("chapters 19 to 24", false)])

        let pvl = project("Player vs. Love", why: "romance draft, slow and steady", area: writing,
                          status: .paused, focus: false, deadline: nil, kind: nil)
        _ = milestone(pvl, "act one", 0, tasks: [("chapters 1 to 3", true), ("outline act two", false)])

        let trip = project("Puerto Rico trip", why: "warm week in January", area: nil,
                           status: .active, focus: true, deadline: "2027-01-12", kind: .hard)
        _ = milestone(trip, "flights", 0, tasks: [("book flights", true), ("passport still valid", true)])
        let stay = milestone(trip, "stay", 1, due: "2026-12-31", tasks: [])
        _ = milestone(trip, "packing list", 2, due: "2027-01-10",
                      tasks: [("sunscreen and snorkel", false), ("download offline maps", false)])

        let miraApp = project("Mira app", why: "the planner I actually want", area: side,
                              status: .active, focus: false, deadline: nil, kind: nil)
        let proto = milestone(miraApp, "prototype", 1, tasks: [("Vision pages", false)])
        _ = milestone(miraApp, "Today design", 0, tasks: [("Studio direction", true), ("Stationery schedule", true)])

        _ = project("learn to DJ", why: "", area: side, status: .someday, focus: false, deadline: nil, kind: nil)

        // Today's schedule
        var seeded = 0
        func entry(_ title: String, kind: EntryKind = .task, day d: LocalDay? = today, at h: Double? = nil,
                   for hours: Double? = nil, repeats: RepeatRule? = nil, done: Bool = false,
                   project p: Project? = nil, milestone m: Milestone? = nil, body: String = "",
                   people: [Person] = []) -> Entry {
            let e = Entry(kind: kind, title: title, day: d, startMinute: h.map(at), durationMinutes: hours.map(at))
            e.body = body
            e.repeatRule = repeats
            e.status = done ? .done : .open
            // Done stamps read as times on Dec 17, not the clock on the device.
            e.doneAt = done ? (d ?? today).date(minute: (e.startMinute ?? 10 * 60) + (e.durationMinutes ?? 30)) : nil
            e.project = p
            e.milestone = m
            e.people = people
            // Written on its day (things ahead were planned last week), in the order seeded,
            // so Search's Latest shows today's lines and not whatever the device clock made last.
            seeded += 1
            let written = d.map { $0 <= today ? $0 : iso("2026-12-10") } ?? iso("2026-12-12")
            e.createdAt = written.date(minute: 8 * 60).addingTimeInterval(Double(seeded))
            e.updatedAt = e.createdAt
            context.insert(e)
            return e
        }

        let weekdays = RepeatRule.weekdays
        _ = entry("work from home", kind: .event, day: iso("2026-12-14"), at: 9, for: 8, repeats: weekdays, body: "9 to 5")
        _ = entry("team standup", kind: .event, day: iso("2026-12-14"), at: 10, for: 0.5, repeats: weekdays, body: "Zoom")
        _ = entry("lunch", at: 12, for: 0.75, body: "anti-inflammatory")
        _ = entry("design review", kind: .event, at: 14, for: 1, project: miraApp, milestone: proto, body: "service assistant")
        _ = entry("sprint planning", kind: .event, at: 16, for: 0.5)
        _ = entry("walk", at: 17.5, for: 0.5, body: "toward 15k")
        _ = entry("bible study", kind: .event, day: iso("2026-12-17"), at: 18.25, for: 1.25,
                  repeats: .weekly([.thursday]), body: "grace community")
        _ = entry("draft ch 7", at: 20, for: 1, project: stars, milestone: actTwo, body: "of all the stars")

        // Today's tasks
        _ = entry("cat food for nebula", body: "petco is on your walk")
        // Done at 12:40, kept as its done time, never as words in a margin note (QA Q5): a note
        // would stay after it was unticked.
        let texted = entry("text zoya re: co-host", done: true, people: [zoya])
        texted.doneAt = today.date(minute: 12 * 60 + 40)
        _ = entry("venue shortlist", project: club, milestone: venue, body: "3 saved in Library")
        _ = entry("wedding guest dress")
        _ = entry("mistakes log template", day: day(1))

        // Anytime
        let anytime = ["buy flight to bwi", "practice djing", "return library book", "restock sunscreen",
                       "back up phone photos", "repot the monstera", "gift for mom", "renew renters insurance",
                       "new running shoes", "book muay thai fight night", "thank-you card for kemi"]
        for (i, t) in anytime.enumerated() {
            let e = entry(t, day: nil, people: t.contains("mom") ? [mom] : [])
            e.isAnytime = true
            e.sortOrder = Double(i)
        }
        let airbnb = entry("confirm puerto rico airbnb", day: nil, project: trip, milestone: stay)
        airbnb.isAnytime = true

        // The rest of the week
        _ = entry("muay thai", day: iso("2026-12-14"), at: 18, for: 1.5, repeats: .weekly([.monday]), body: "gym on 4th")
        _ = entry("spanish class", kind: .event, day: iso("2026-12-16"), at: 19, for: 1, repeats: .weekly([.wednesday]))
        _ = entry("farmers market", kind: .event, day: iso("2026-12-19"), at: 11, for: 1.5)
        _ = entry("kemi’s dinner", kind: .event, day: iso("2026-12-19"), at: 20, for: 2)
        _ = entry("church", kind: .event, day: iso("2026-12-20"), at: 10, for: 1.5, repeats: .weekly([.sunday]))
        _ = entry("christmas eve", kind: .event, day: iso("2026-12-24"))
        _ = entry("year review", kind: .event, day: iso("2026-12-31"))

        // Inbox
        let dj = entry("dj class saturday?", day: nil)
        dj.state = .inbox
        dj.suggestion = "event · Sat 2 PM"
        let vet = entry("nebula vet in january", day: nil)
        vet.state = .inbox
        vet.suggestion = "task · January"
        let dupe = entry("venue shortlist, 3 max", day: nil)
        dupe.state = .inbox
        dupe.suggestion = "task · today"
        let scrawl = entry("spanish flashcards?", day: nil)
        scrawl.state = .inbox
        scrawl.suggestion = "illegible"
        let shoes = entry("what maria said about the shoes", day: nil)
        shoes.state = .inbox
        for (t, ago) in [("look into podcast mics", 16), ("label maker?", 19)] {
            let old = entry(t, day: nil)
            old.state = .inbox
            old.createdAt = Self.date("2026-12-17 09:00").addingTimeInterval(Double(-ago) * 86_400)
        }

        // Notes
        func note(_ title: String, topic: String, _ text: String, project p: Project? = nil,
                  pinned: Bool = false, people: [Person] = [], at stamp: String? = nil) {
            let e = entry(title, kind: .note, day: nil, project: p, body: text, people: people)
            e.topic = topic
            e.isPinned = pinned
            if let stamp { e.createdAt = Self.date(stamp); e.updatedAt = e.createdAt }
        }
        note("Social club one-pager", topic: "Plans", "what: interest-based meetups,\nnot partying. a third place.\nwho: 25 to 35, new-ish in the bay\nhow: 2 nights a month",
             project: club, pinned: true, people: [zoya], at: "2026-11-20 19:00")
        note("Club book swap night", topic: "Ideas", "club book swap night\neveryone brings one book they loved\nand leaves with another",
             project: club, pinned: true, at: "2026-12-15 22:04")
        note("Zoya as co-host", topic: "Things to remember", "zoya has run supper clubs before\nask her about thursdays",
             project: club, pinned: true, people: [zoya], at: "2026-12-16 21:31")
        note("Club name ideas", topic: "Ideas", "third place\nthe common room\nthursday people", project: club, at: "2026-12-03 19:02")
        note("Mira principles", topic: "Ideas", "Everything on the device. Calm by default, never pushy.", at: "2026-12-10 21:15")
        note("Ch 7 beats", topic: "Plans", "arrival at the observatory\nthe protector lies\nend on the second star", project: stars, at: "2026-12-08 21:15")
        note("What a good week feels like", topic: "Reflections", "walks every day\none long writing night\nphone off by 10", at: "2026-12-13 17:20")
        note("Slow Sundays", topic: "Reflections", "more walks, less phone", at: "2026-11-12 07:45")
        note("Packing for Puerto Rico", topic: "Lists", "sunscreen, linen shirt, snorkel, book", project: trip, at: "2026-12-12 20:10")
        note("Gift ideas for Mom", topic: "Lists", "a soft scarf\nphoto book of the year", people: [mom], at: "2026-12-14 18:40")
        note("Nebula’s vet", topic: "Things to remember", "annual check in january", at: "2026-11-04 22:10")
        note("Unsorted", topic: "Inbox", "string lights for the club?", at: "2026-12-13 17:22")

        // Habits with a December history
        func habit(_ title: String, _ rhythm: HabitRhythm, unit: String? = nil, source: HabitSource = .manual,
                   order: Double, done: [Int], amount: Double = 1) -> Habit {
            let h = Habit(title: title, rhythm: rhythm, unit: unit, source: source)
            h.sortOrder = order
            h.startedOn = iso("2026-11-01")
            context.insert(h)
            for d in done {
                context.insert(HabitLog(day: LocalDay(year: 2026, month: 12, day: d)!, value: amount, habit: h))
            }
            return h
        }
        _ = habit("spanish lesson", .daily, order: 0, done: Array(1...16))
        let vitamins = habit("vitamins", .daily, order: 1, done: Array(1...17))
        _ = habit("bible study", .timesPerWeek(3), order: 2, done: [1, 3, 5, 8, 10, 12, 15])
        _ = habit("walk 15k steps", .amountPerDay(15_000), unit: "steps", source: .health, order: 3,
                  done: [14, 15, 16], amount: 15_400)
        _ = habit("reading", .amountPerDay(20), unit: "pages", order: 4, done: [12, 13, 14, 15, 16], amount: 24)

        // Routines
        let morning = Routine(title: "morning routine", timeMinute: 7 * 60, steps: [
            RoutineStep(title: "make the bed"),
            RoutineStep(title: "vitamins", habitID: vitamins.id),
            RoutineStep(title: "glass of water"),
            RoutineStep(title: "ten minutes of bible"),
        ])
        let night = Routine(title: "night routine", timeMinute: 22 * 60, steps: [
            RoutineStep(title: "tidy the desk"), RoutineStep(title: "skin care"),
            RoutineStep(title: "lay out clothes"), RoutineStep(title: "read in bed"),
        ])
        [morning, night].forEach(context.insert)
        vitamins.routine = morning

        // Trackers on Today
        func tracker(_ kind: TrackerKind, _ name: String, _ style: TrackerStyle, unit: String? = nil,
                     goal: Double? = nil, order: Double, health: Bool = false, today value: Double? = nil,
                     label: String? = nil) -> Tracker {
            let t = Tracker(kind: kind, name: name, style: style, unit: unit, goal: goal)
            t.sortOrder = order
            t.readsHealth = health
            context.insert(t)
            if let value { context.insert(TrackerLog(day: today, value: value, label: label, tracker: t)) }
            return t
        }
        _ = tracker(.mood, "mood", .faces, order: 0, today: 4, label: "calm")
        let water = tracker(.water, "water", .count, unit: "glasses", goal: 8, order: 1, today: 5)
        // A good week of water, so "Mira noticed" has something real to say.
        for (offset, n) in [(-7, 8.0), (-6, 9.0), (-5, 5.0), (-4, 8.0), (-3, 8.0), (-2, 10.0), (-1, 6.0)] {
            context.insert(TrackerLog(day: day(offset), value: n, label: nil, tracker: water))
        }
        _ = tracker(.steps, "steps", .number, unit: "steps", goal: 15_000, order: 2, health: true)
        _ = tracker(.sleep, "sleep", .number, unit: "hours", goal: 8, order: 3, health: true)
        _ = tracker(.mindful, "mindful", .number, unit: "minutes", goal: 20, order: 4, health: true)
        let reading = tracker(.reading, "reading", .number, unit: "pages", goal: 320, order: 5, today: 10)
        context.insert(TrackerLog(day: day(-1), value: 24, label: nil, tracker: reading))
        context.insert(TrackerLog(day: day(-6), value: 108, label: nil, tracker: reading))
        let watching = tracker(.watching, "watching", .count, unit: "episodes", goal: 8, order: 6)
        for (offset, n) in [(-9, 1.0), (-5, 2.0), (-2, 1.0)] {
            context.insert(TrackerLog(day: day(offset), value: n, label: nil, tracker: watching))
        }
        let countdown = tracker(.countdown, "New Year’s Day", .count, order: 7)
        countdown.targetDay = iso("2027-01-01")

        // Collections
        func collection(_ title: String, _ style: CollectionStyle, order: Double,
                        _ items: [(String, String, String, Int?)]) {
            let c = LibraryCollection(title: title, style: style)
            c.sortOrder = order
            context.insert(c)
            for (t, by, status, rating) in items {
                let i = CollectionItem(title: t, creator: by, status: status, collection: c)
                i.rating = rating
                context.insert(i)
                if t == "The Salt Orchard" { reading.itemID = i.id }
                if t == "Harbor Lights" { watching.itemID = i.id }
            }
            // Her old statuses become tags, as they do on a real store.
            TagUpgrade.fill(context)
        }
        collection("Books", .shelf, order: 0, [
            ("The Salt Orchard", "Ines Calloway", "in progress", nil),
            ("A Glass of Rivers", "Noor Ade", "finished", 4),
            ("Ember Year", "T. Okafor", "want to", nil),
            ("Quiet Hours", "Lena Moss", "finished", 5),
            ("Mango Season", "Ama Boateng", "finished", 4),
            ("Hollow Bay", "R. Castellanos", "want to", nil),
            ("The Long Kitchen", "June Abara", "finished", 5),
            ("Small Fires", "Theo Marsh", "want to", nil),
            ("The Ninth Lantern", "Ines Calloway", "want to", nil),
        ])
        collection("Shows", .poster, order: 1, [
            ("Harbor Lights", "season 1", "in progress", nil),
            ("North Field", "season 2", "want to", nil),
        ])
        collection("Films", .poster, order: 2, [
            ("Paper Moons", "2025", "finished", 4),
            ("Saturn Summer", "2024", "finished", 5),
            ("Low Tide", "2026", "want to", nil),
        ])
        collection("Games", .box, order: 3, [
            ("Lanternfall", "Switch", "in progress", nil),
            ("Tiny Orchard", "Switch", "finished", 4),
            ("Driftlight", "PC", "want to", nil),
        ])
        collection("Records", .record, order: 4, [
            ("Slow Bloom", "Ivory Lane", "in progress", nil),
            ("Gold Hours", "The Marlowes", "finished", 5),
            ("Neon Weather", "Paper Kites Club", "want to", nil),
        ])
        collection("Recipes", .card, order: 5, [
            ("Smoky jollof", "45 min", "finished", nil),
            ("Turmeric lentil bowl", "25 min", "want to", nil),
            ("Plantain + egg breakfast", "15 min", "in progress", nil),
        ])
        collection("Places", .stamp, order: 6, [
            ("The Loft on 9th", "venue · Oakland", "want to", nil),
            ("Garden Room", "venue · SF", "want to", nil),
            ("Mercer Hall", "venue · Berkeley", "want to", nil),
        ])

        // Lists, in Library › Collections
        context.insert(MasterList(title: "2027 big things", lines: [
            "land in Ghana", "first amateur Muay Thai fight", "finish Of All the Stars", "open the social club"]))
        context.insert(MasterList(title: "places to go", lines: ["Lisbon", "Puerto Rico", "Accra", "Kyoto"]))
        context.insert(MasterList(title: "learn this year", lines: ["DJing", "spanish to B1", "film photography"]))

        // Notebook pages, oldest first: a heading, lines in her hand, and Mira's marks
        // ("where it went" and, after a newline, her note in the margin).
        func page(_ stamp: String, _ head: String, _ paper: String, _ lines: [(String, String, String)], parsed: Bool = true) {
            let date = Self.date(stamp)
            let p = Page(day: iso(String(stamp.prefix(10))))
            p.paper = paper
            p.createdAt = date
            p.updatedAt = date
            p.typedText = (["# " + head] + lines.map { "✎ " + $0.0 }).joined(separator: "\n")
            context.insert(p)
            guard parsed else { return }
            p.parsedAt = date.addingTimeInterval(20 * 60)
            let dayISO = p.dayISO
            let sameDay = (try? context.fetch(FetchDescriptor<Entry>(predicate: #Predicate { $0.dayISO == dayISO }))) ?? []
            for (i, l) in lines.enumerated() {
                let c = CaptureLine(text: l.0, order: i, page: p)
                c.mark = l.2.isEmpty ? l.1 : l.1 + "\n" + l.2
                // Tie the line to the entry it became, so Mira's note can sit beside it on the schedule.
                let text = l.0.lowercased()
                c.entry = sameDay.filter { text.contains($0.title.lowercased()) }.max { $0.title.count < $1.title.count }
                context.insert(c)
            }
        }
        page("2026-10-18 10:12", "someday", "lined", [("lisbon someday", "note · lists", ""), ("learn to dj", "anytime", "")])
        page("2026-10-30 18:30", "mira", "dotted", [("the planner i actually want", "project · Mira app", ""),
                                                    ("sketch the today page", "task · Mira app", "")])
        page("2026-11-04 22:10", "tuesday", "blank", [("harbor lights ep 1, so good", "shows · in progress", ""),
                                                      ("back up phone photos", "task · anytime", "")])
        page("2026-11-12 07:45", "morning pages", "lined", [("spanish every day", "habit · every day", ""),
                                                            ("finished quiet hours ★★★★★", "books · finished", "rated 5"),
                                                            ("more walks, less phone", "note · reflections", "")])
        page("2026-11-20 20:05", "the club", "grid", [("start a social club by march 31", "project · Mar 31", "deadline Mar 31: soft or hard?"),
                                                      ("venues: oakland, sf, berkeley", "task · social club", ""),
                                                      ("interest-based, not partying", "note · social club", "")])
        page("2026-11-28 11:30", "after thanksgiving", "lined", [("jollof was a hit, save the recipe", "recipes · finished", "saved Smoky jollof"),
                                                                 ("thank-you card for kemi", "task · anytime", ""),
                                                                 ("puerto rico in january?", "project · Puerto Rico trip", "new project")])
        page("2026-12-03 19:02", "club names", "dotted", [("club name ideas: third place, the common room", "note · ideas", ""),
                                                          ("a third place, not a party", "note · social club", ""),
                                                          ("zoya ran supper clubs!!", "note · social club", "linked to Zoya")])
        page("2026-12-08 21:15", "ch 7 night", "blank", [("ch 7: the protector lies", "note · of all the stars", ""),
                                                         ("end on the second star", "note · of all the stars", ""),
                                                         ("1,200 words tonight", "project · of all the stars", "logged")])
        page("2026-12-11 08:40", "friday", "lined", [("muay thai 6pm", "event · 6 PM", ""),
                                                     ("maria’s wedding aug 22, book flights", "task · anytime", "wedding is Aug 22"),
                                                     ("nebula vet in january", "in Inbox", ""),
                                                     ("read 20 pages every day", "habit · 20 pages a day", "reading tracker counts it")])
        page("2026-12-13 17:20", "sunday reset", "grid", [("look back: 4 of 6 done", "note", ""),
                                                          ("this week: venue shortlist", "task · social club", "3 venues saved"),
                                                          ("ch 7 → the observatory", "note · of all the stars", ""),
                                                          ("mom gift: scarf? photo book?", "note · lists", "saved as Gift ideas for Mom")])
        page("2026-12-15 22:04", "sprint demo", "lined", [("demo went well", "note", ""),
                                                          ("look at venues in oakland", "task · social club", "3 saved"),
                                                          ("mom bday jan 9 → gift", "anytime", "birthday is in 3 weeks"),
                                                          ("idea: club book swap night", "note · ideas", "")])
        page("2026-12-16 21:31", "office day", "dotted", [("wedding guest dress", "task · today", "moved to Thursday"),
                                                          ("spanish ✓", "habit · day 22", ""),
                                                          ("zoya might co-host the club??", "note · social club", "ask her this week"),
                                                          ("ch 6 done!! 2,400 words", "project · of all the stars", ""),
                                                          ("tired. bed early", "mood · tired", "")])
        page("2026-12-17 07:52", "wfh, bible study tonight", "lined", [
            ("cat food for nebula!!", "task · today", "petco is on your walk route, open till 9"),
            ("text zoya re: co-host", "task", ""),
            ("venue shortlist, 3 max", "task · social club", "3 venues already saved in Library"),
            ("walk at 5:30 → 15k", "habit · 5:30", "feeds your steps"),
            ("draft ch 7 after dinner", "8:00 PM", "blocked 8 to 9"),
            ("wedding guest dress??", "anytime", ""),
            ("feeling calm today", "mood · calm", ""),
            ("bible study 6:15, bring the journal", "event · 6:15", "leave by 6:05")])
        // Page 2 of today, not parsed yet, so Parse has something to do.
        page("2026-12-17 13:48", "club + odds and ends", "lined", [
            ("ask maria which hotel for the wedding", "", ""), ("venue tour sat 2pm, the loft on 9th", "", ""),
            ("finished ember year!!", "", ""), ("supper club thursdays w/ zoya", "", ""),
            ("call mom sunday re: jan 9", "", ""), ("stretch every morning", "", ""), ("pricing??", "", "")], parsed: false)

        // What Mira did from this morning's page, with why, so "Mira did" has something to show.
        // Stamped from now, so they stay inside the week whenever the sample is opened.
        let pageLines = (try? context.fetch(FetchDescriptor<CaptureLine>()))?
            .filter { $0.page?.dayISO == today.iso && $0.entry != nil }
            .sorted { $0.order < $1.order } ?? []
        for (i, line) in pageLines.prefix(4).enumerated() {
            guard let e = line.entry else { continue }
            // The same answer as the page's margin and Filed today (QA: "walk" was a habit there
            // and a task here).
            let what = line.filedTo.lowercased().hasPrefix("habit") ? "a habit"
                : e.kind == EntryKind.event ? "an event" : e.kind == EntryKind.note ? "a note" : "a task"
            let place = e.project.map { " in \($0.title)" } ?? ""
            let why = e.project != nil ? "It names \(e.project!.title)"
                : e.startMinute != nil ? "You wrote a time"
                : line.text.contains("!!") ? "You wrote it with “!!”" : "It reads like a thing to do"
            let a = MiraAction(.filed, what: "Filed “\(e.title)” as \(what)\(place)", why: why, targetID: e.id)
            a.at = Date().addingTimeInterval(-Double(4 - i) * 600)
            context.insert(a)
        }

        // Today's ritual
        let record = DayRecord(day: today)
        record.intention = "protect the afternoon for design"
        record.startedAt = date("2026-12-17 08:12")
        context.insert(record)

        try? context.save()
    }

    /// -MiraFullDay YES: a real, full day (astrid's iPhone, Dec 21): over thirty things with
    /// emoji, twenty of them ticked off, long names and a work block. Nothing may widen the page.
    static func fillTheDay(_ context: ModelContext) {
        func add(_ title: String, kind: EntryKind = .task, at start: Int? = nil, for length: Int? = nil, done: Bool = false, body: String = "") {
            let e = Entry(kind: kind, title: title, day: today, startMinute: start, durationMinutes: length)
            e.status = done ? .done : .open
            e.doneAt = done ? today.date(minute: 10 * 60) : nil
            e.body = body
            context.insert(e)
        }
        for t in ["🏡 clean the whole apartment before everyone comes over on Saturday", "🧺 laundry", "💊 vitamins",
                  "📦 return the packages", "🍝 meal prep for the week and freeze half of it", "✈️ Ghana trip: visa photos",
                  "supercalifragilisticexpialidocious-and-then-some-more-letters", "https://example.com/a/very/long/link/with/no/spaces/in/it/at/all"] { add(t) }
        for n in ["☮ peace", "⚡ brother", "⭐ zoya", "🌊 isemi", "🌙 nan", "🌳 dad", "🌻 mom", "🔥 kofi", "🎧 ama", "🪴 the whole book club group chat",
                  "🦋 lina", "🍀 theo", "🌈 priya", "🎨 noor", "🏀 malik", "📚 june", "🐚 sade", "🚲 omar", "🧁 bea", "👩🏾‍💻 the design team"] {
            add("🤝 Check in with \(n)", done: true)
        }
        // Repeating tasks with times and without, for ticking one day of a series (build 8).
        for (title, start) in [("📖 read 10 pages", nil), ("💧 water the plants", nil), ("♟️ solve a chess puzzle", 21 * 60 + 15)] as [(String, Int?)] {
            let e = Entry(kind: .task, title: title, day: today.adding(days: -3), startMinute: start)
            e.repeatRule = .daily
            context.insert(e)
        }
        add("🏡 work (from home) with the longest calendar name anyone ever gave a block", kind: .event, at: 9 * 60, for: 8 * 60)
        add("🗓️ planning next year, all twelve months of it, one after another", kind: .event, at: 15 * 60, for: 90, body: "in my wellness challenge for December and the whole of next year")
        try? context.save()
    }

    static func lengthenTitles(_ context: ModelContext) {
        let longer = [
            "walk": "walk the long loop past the river and the bakery",
            "draft ch 7": "draft ch 7, the scene at the lake house",
            "cat food for nebula": "cat food for nebula and the big bag of litter",
            "team standup": "team standup with the whole design group",
        ]
        for e in (try? context.fetch(FetchDescriptor<Entry>())) ?? [] {
            if let t = longer[e.title] { e.title = t }
            if e.title.hasPrefix("walk") { e.body = "toward 15k, in my wellness challenge for December" }
        }
        for l in (try? context.fetch(FetchDescriptor<CaptureLine>())) ?? [] where l.text == "cat food for nebula!!" {
            l.text = "Eat my chicken for dinner tonight, the one in the freezer"
        }
        // Side by side with sprint planning, so an overlap lane shows too.
        let call = Entry(kind: .event, title: "call the venue about the deposit and the date", day: today,
                         startMinute: 16 * 60 + 15, durationMinutes: 30)
        context.insert(call)
        for e in (try? context.fetch(FetchDescriptor<Entry>())) ?? [] where e.title == "bible study" {
            e.body = "grace community, bring the journal and the study guide"
        }
        for r in (try? context.fetch(FetchDescriptor<Routine>())) ?? [] where r.title == "night routine" {
            r.title = "night routine with skin care and reading in bed"
        }
        try? context.save()
    }

    static func addFilmAndGame(_ context: ModelContext) {
        let c = commands(context)
        if let (film, _, _) = try? c.trackThing(ThingPick(title: "Avengers: Endgame", type: .film), name: "Film study") {
            _ = c.logThing(film, amount: 1, on: today)
            _ = c.answerFinish(film, finished: false)
        }
        _ = try? c.trackThing(ThingPick(title: "Tears of the Kingdom", type: .game), name: "Playing")
        try? context.save()
    }
}
