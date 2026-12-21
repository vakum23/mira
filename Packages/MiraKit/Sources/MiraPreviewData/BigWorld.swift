import Foundation
import SwiftData
import MiraCore
import MiraModel
import MiraDomain

/// Test worlds the size of a real life, so every screen is checked full, not only on the small
/// demo day (astrid, Dec 21: "import it into the app and see how things look in a full app").
extension PreviewWorld {
    /// -MiraBackup <path>: a Nebula backup from a private folder on this Mac, run through the real
    /// importer into a store in memory. Its contents never go in the repo.
    static var backupPath: String? { UserDefaults.standard.string(forKey: "MiraBackup") }

    static func importBackup(_ path: String, into context: ModelContext) {
        do {
            let backup = try NebulaBackup.read(Data(contentsOf: URL(fileURLWithPath: path)))
            let importer = NebulaImporter(backup: backup, commands: commands(context), today: today)
            _ = try importer.run(Set(NebulaGroup.allCases.filter(\.onByDefault)))
        } catch {
            NSLog("MiraBackup: couldn't read it, %@", String(describing: error))
        }
    }

    /// -MiraBigWorld YES: made-up things in the numbers a full planner has: 8 areas, 20 projects,
    /// 45 habits, 244 Anytime tasks, 32 people with emoji names, 42 books and an empty collection.
    static func fillTheWorld(_ context: ModelContext) {
        let emoji = ["🌿", "✈️", "💼", "🏡", "🎨", "💪", "📚", "🤝", "🍝", "🎧", "🪴", "⚡", "🌙", "🧺", "💊", "🎬"]
        func pick(_ i: Int) -> String { emoji[i % emoji.count] }
        let areas = ["Health and strength", "Career", "Home", "Friends and family", "Creative work", "Money", "Travel", "Learning new things"]
            .enumerated().map { i, n in Area(name: "\(pick(i)) \(n)", sortOrder: Double(10 + i)) }
        areas.forEach(context.insert)
        let goals = ["compete in the december fight night", "launch a digital planner people love", "interview-ready for senior roles",
                     "finish the second draft of the novel", "a home that feels calm", "ghana trip with the whole family",
                     "read forty books", "pay off the last card", "learn to swim properly", "host a dinner every month",
                     "a real morning routine", "build the garden beds", "portfolio site", "conversational spanish", "run a half marathon",
                     "declutter the storage unit", "photo book for mom", "start the podcast", "renew every document", "learn to DJ"]
        var projects: [Project] = []
        for (i, g) in goals.enumerated() {
            let p = Project(title: "\(pick(i + 3)) \(g)", why: "because it matters to me and to the people I love",
                            status: i % 7 == 6 ? .someday : i % 9 == 8 ? .done : .active, isFocus: i < 4)
            p.area = areas[i % areas.count]
            p.sortOrder = Double(100 + i)
            if i % 2 == 0 { p.deadline = today.adding(days: 12 + i * 9) }
            context.insert(p)
            projects.append(p)
            for k in 0..<4 {
                let m = Milestone(title: "\(k == 0 ? "✅ " : "")step \(k + 1) of getting there, with a name that runs long", order: k, day: k == 1 ? today.adding(days: 5 + i) : nil)
                m.project = p
                context.insert(m)
            }
        }
        for i in 0..<244 {
            let words = ["call", "email", "beat the high score of", "look into", "buy", "write up", "plan", "finish"]
            let things = ["the landlord about the lease", "a new lamp", "chapter \(i)", "the dentist", "tickets for the spring show with everyone",
                          "that recipe", "photos", "the insurance form"]
            let e = Entry(kind: .task, title: "\(i % 3 == 0 ? pick(i) + " " : i % 10 == 1 ? "✅ " : "")\(words[i % 8]) \(things[(i / 8 + i) % 8])")
            if i % 4 != 0 { e.project = projects[i % projects.count] }
            e.createdAt = today.date(minute: 9 * 60).addingTimeInterval(Double(-i) * 40_000)
            context.insert(e)
        }
        for i in 0..<45 {
            let names = ["drink water", "stretch", "read", "walk outside", "journal", "no phone in bed", "cook at home", "practice spanish", "call someone I love"]
            let h = Habit(title: "\(pick(i)) \(names[i % 9])\(i < 9 ? "" : " \(i / 9 + 1)")",
                          rhythm: i % 3 == 0 ? .daily : i % 3 == 1 ? .timesPerWeek(3) : .amountPerDay(20), unit: i % 3 == 2 ? "minutes" : nil)
            h.sortOrder = Double(100 + i)
            context.insert(h)
        }
        let people = ["peace", "brother", "zoya", "isemi", "nan", "dad", "auntie", "kofi", "ama", "lina", "theo", "priya", "noor", "malik", "june", "sade",
                      "omar", "bea", "ruth", "tunde", "ivy", "carlos", "mei", "sam", "dee", "ola", "nia", "remy", "faye", "hugo", "lola", "the book club"]
        for (i, n) in people.enumerated() {
            context.insert(Person(name: "\(pick(i + 5)) \(n)", about: i % 3 == 0 ? "friend · closest friend. Check in every 10 days." : i % 3 == 1 ? "family" : "friend from work"))
        }
        let books = LibraryCollection(title: "📚 books to read before thirty", style: .shelf)
        books.sortOrder = 50
        context.insert(books)
        for i in 0..<42 {
            let t = ["Cracking the Coding Interview", "The Book of Five Rings", "Beloved", "A Very Long Title About Learning to Live Slowly and Well"][i % 4]
            context.insert(CollectionItem(title: "\(t) \(i + 1)", creator: ["Gayle Laakmann McDowell", "Miyamoto Musashi", "Toni Morrison", "Nobody Inparticular"][i % 4],
                                          status: "finished", collection: books))
        }
        for t in ["🎞️ cinephile", "anime watch list"] {
            let c = LibraryCollection(title: t, style: .poster)
            c.sortOrder = 60
            context.insert(c)
        }
        TagUpgrade.fill(context)
        try? context.save()
    }
}
