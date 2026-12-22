import SwiftUI
import Testing
import MiraCore
@testable import MiraDesign

/// Every shared MiraDesign piece, on its own, at 320 · 375 · 430 · 744 · 1024 points, every text
/// size from xSmall to AX5, light and dark, with made-up nasty content (a 34-letter word, an
/// emoji first, 12,345, nothing). See `Grid` for how text size is modelled on the Mac.
///
/// What each checks: it never runs wider than its room; a trailing action or count stays shown,
/// whole and inside the room; the title is never squeezed (adding the trailing part may only add
/// a line under it, never pile the title up a letter at a time); tappable parts keep their height.
/// A break that is already known is listed in `known` and reported as a known issue for its owner.
@MainActor
@Suite("Component fit", .serialized)
struct ComponentFitTests {

    // MARK: Task row

    @Test("MiraTaskRow: task, repeating task, done, with a count beside it", arguments: [RowDensity.compact, .comfortable])
    func taskRow(_ density: RowDensity) {
        var f = Findings(component: "MiraTaskRow (\(density))")
        let chrome = density.box + density.gap
        Host.grid(chrome: chrome) { w, size, scheme, room in
            for title in Grid.titles {
                for done in [false, true] {
                    let p = Probes()
                    let bare = Host.lay(row(title, done: done, density, Probes(), beside: false), room: room, size: size, scheme: scheme)
                    let full = Host.lay(row(title, done: done, density, p, beside: true), room: room, size: size, scheme: scheme, probes: p)
                    f.check(full["whole"].shown(in: room), "row wider than its room", w: w, size: size, "\(full["whole"]) in \(room)")
                    f.check(full["box"].shown(in: room), "tick box hidden", w: w, size: size, "\(full["box"])")
                    f.check(full["beside"].shown(in: room), "count beside the title cut or hidden", w: w, size: size, "\(full["beside"]) in \(room)")
                    // The count may move under the title (one more line); it may never squeeze it.
                    let allowed = bare.size.height + lineHeight(12.5) + 4
                    let fits = longestWordFits(title, .serif, size: density.title, room: room - chrome - 160)
                    f.check(!fits || full.size.height <= allowed, "title squeezed by the count beside it", w: w, size: size,
                            "\(title.prefix(20))…: \(full.size.height) high, \(bare.size.height) without the count")
                    let letterByLetter = CGFloat(Grid.longWord.count) * lineHeight(density.title)
                    f.check(full.size.height < letterByLetter, "title one letter per line", w: w, size: size, "\(full.size.height)")
                    // The tick box's own frame plus the 10 points its tap shape reaches past it.
                    let tap = full["box"].height + 20
                    f.check(tap >= 44, "tick box tap area under 44", w: w, size: size, "\(tap) points")
                }
            }
        }
        f.report(known: Known.taskRow)
    }

    private func row(_ title: String, done: Bool, _ density: RowDensity, _ p: Probes, beside: Bool) -> some View {
        MiraTaskRow(title, done: done, density: density, open: {}) {
            Check(isDone: done, size: density.box, label: title) {}.probe("box", p).onFirstLine(density)
        } beside: {
            if beside {
                HStack(spacing: 4) {
                    RepeatMark()
                    Text("Tomorrow · 12,345 left").font(MiraTheme.Fonts.inter(density.note)).lineLimit(1).fixedSize()
                }
                .probe("beside", p)
            }
        }
    }

    // MARK: Reorderable row

    @Test("A reorderable row is laid out exactly as the plain row")
    func reorderable() {
        var f = Findings(component: "reorderable row")
        Host.grid(chrome: 26) { w, size, scheme, room in
            for title in Grid.titles {
                let plain = Host.lay(row(title, done: false, .compact, Probes(), beside: true), room: room, size: size, scheme: scheme)
                let moving = Host.lay(row(title, done: false, .compact, Probes(), beside: true)
                    .reorderable("test:", id: title, moves: ReorderMoves(up: {}, down: {})) { _ in },
                                      room: room, size: size, scheme: scheme)
                f.check(moving["whole"].shown(in: room), "row wider than its room", w: w, size: size, "\(moving["whole"])")
                f.check(abs(moving.size.height - plain.size.height) < 0.5, "reordering changes the row", w: w, size: size,
                        "\(moving.size.height) vs \(plain.size.height)")
            }
        }
        f.report()
    }

    // MARK: Card and card header

    @Test("Card and CardHeader: title, count and a trailing button")
    func card() {
        var f = Findings(component: "Card / CardHeader")
        Host.grid(chrome: 40 + 18 + 30) { w, size, scheme, room in
            for title in Grid.titles {
                let p = Probes()
                let bare = Host.lay(Card { CardHeader(title) }, room: room, size: size, scheme: scheme)
                let full = Host.lay(Card {
                    CardHeader(title, detail: "12,345 left") { Button("Add") {}.probe("add", p) }
                    Text(title).font(MiraTheme.Fonts.body)
                }, room: room, size: size, scheme: scheme, probes: p)
                f.check(full["whole"].shown(in: room), "card wider than its room", w: w, size: size, "\(full["whole"]) in \(room)")
                f.check(full["add"].shown(in: room), "trailing button cut or hidden", w: w, size: size, "\(full["add"]) in \(room)")
                // The body text adds its own lines; the header may add one more line, no more.
                let text = Host.lay(Card { Text(title).font(MiraTheme.Fonts.body) }, room: room, size: size, scheme: scheme)
                let header = full.size.height - (text.size.height - 36) // 36: the card's own padding
                let fits = longestWordFits(title, .serifItalic, size: 22, room: room - 40 - 140)
                f.check(!fits || header <= bare.size.height + 12 + lineHeight(22) + 6, "header title squeezed by count and button", w: w, size: size,
                        "\(title.prefix(20))…: \(full.size.height) with, \(bare.size.height) without")
            }
        }
        f.report(known: Known.card)
    }

    // MARK: Fold section

    @Test("FoldSection with a count and with meta words", arguments: [false, true])
    func fold(_ meta: Bool) {
        var f = Findings(component: "FoldSection (\(meta ? "meta" : "count"))")
        Host.grid(chrome: 8 + 8 + 12) { w, size, scheme, room in
            for title in Grid.titles {
                let bare = Host.lay(FoldSection(title, id: "test.fold.bare") { EmptyView() }, room: room, size: size, scheme: scheme)
                let full = Host.lay(FoldSection(title, id: "test.fold", count: meta ? nil : 12_345,
                                                meta: meta ? "12,345 of 20,000 done" : nil, dot: MiraTheme.accent) { EmptyView() },
                                    room: room, size: size, scheme: scheme)
                f.check(full["whole"].shown(in: room), "header wider than its room", w: w, size: size, "\(full["whole"]) in \(room)")
                f.check(full.size.height >= 44, "header under 44 high", w: w, size: size, "\(full.size.height)")
                // Beside the title the count may cost it one line; it may not pile it up.
                let fits = longestWordFits(title, .serifItalic, size: 19, room: room - 28 - 150)
                f.check(!fits || full.size.height <= bare.size.height + lineHeight(19) + 4, "title squeezed by the count", w: w, size: size,
                        "\(title.prefix(20))…: \(full.size.height) with, \(bare.size.height) without")
            }
        }
        f.report(known: meta ? Known.foldMeta : [:])
    }

    // MARK: Page header and section tabs

    @Test("PageHeader: title with buttons, and section tabs")
    func pageHeader() {
        var f = Findings(component: "PageHeader / SectionTabs")
        let tabs: [[String]] = [["Day", "Week", "Month", "Year"], ["Projects", "Notebook", "Areas", "Collections", "Archive"]]
        Host.grid(chrome: 0) { w, size, scheme, room in
            for title in Grid.titles {
                let p = Probes()
                let plain = Host.lay(PageHeader(title, subtitle: "12,345 things", sections: [(Int, String)](), selection: .constant(0)) {
                    Button("New") {}.frame(minWidth: 44, minHeight: 44).probe("new", p)
                }, room: room, size: size, scheme: scheme, probes: p)
                f.check(plain["whole"].shown(in: room), "header wider than its room", w: w, size: size, "\(plain["whole"]) in \(room)")
                f.check(plain["new"].shown(in: room), "header button cut or hidden", w: w, size: size, "\(plain["new"]) in \(room)")
            }
            for words in tabs {
                let p = Probes()
                let laid = Host.lay(PageHeader("Library", sections: Array(words.enumerated()).map { ($0.offset, $0.element) },
                                               selection: .constant(0)) {
                    Button("New") {}.frame(minWidth: 44, minHeight: 44).probe("new", p)
                }, room: room, size: size, scheme: scheme, probes: p)
                f.check(laid["whole"].shown(in: room), "tabs wider than their room (\(words.count) words)", w: w, size: size,
                        "\(laid["whole"]) in \(room)")
                f.check(laid["new"].shown(in: room), "button beside the tabs cut or hidden (\(words.count) words)", w: w, size: size,
                        "\(laid["new"]) in \(room)")
            }
        }
        f.report(known: Known.pageHeader)
    }

    // MARK: Segment

    @Test("MiraSegment, two and three options, both sizes", arguments: [false, true])
    func segment(_ small: Bool) {
        var f = Findings(component: "MiraSegment (\(small ? "small" : "regular"))")
        let sets: [[String]] = [["Planner", "Mira"], ["Agenda", "Blocks", "Journal"], ["12,345", "🧺 Laundry", Grid.longWord]]
        for words in sets {
            let chrome = (small ? 6 : 8) + CGFloat(words.count) * (small ? 22 : 36)
            Host.grid(chrome: chrome) { w, size, scheme, room in
                let options = words.enumerated().map { MiraSegment<Int>.Option($0.offset, $0.element) }
                let laid = Host.lay(MiraSegment(options, selection: .constant(0), small: small), room: room, size: size, scheme: scheme)
                f.check(laid["whole"].shown(in: room), "switch wider than its room (\(words.joined(separator: " | ").prefix(24)))",
                        w: w, size: size, "\(laid["whole"]) in \(room)")
                let button = laid.size.height - (small ? 6 : 8)
                f.check(button >= 30, "option under the 30-point floor", w: w, size: size, "\(button) high")
            }
        }
        f.report(known: small ? Known.segmentSmall : [:])
    }

    // MARK: Toast

    @Test("ToastView: long message with Undo and Open")
    func toast() {
        var f = Findings(component: "ToastView")
        let messages = Grid.titles.filter { !$0.isEmpty } + ["Moved 12,345 to Trash"]
        Host.grid(chrome: 18 + 12 + 14 + 24 + 14) { w, size, scheme, room in
            let room = room - 28 // the host's 14-point sides
            for message in messages {
                for open in [false, true] {
                    var t = ToastCenter.Toast(message: message, undo: Undo("x") {}, onExpire: nil)
                    if open { t.open = {} }
                    let laid = Host.lay(ToastView(toast: t, undo: {}), room: room, size: size, scheme: scheme)
                    f.check(laid["whole"].shown(in: room), "toast wider than its room\(open ? " (with Open)" : "")", w: w, size: size,
                            "\(laid["whole"]) in \(room)")
                    f.check(laid.size.height <= 60, "toast not one line", w: w, size: size, "\(laid.size.height)")
                }
            }
        }
        f.report(known: Known.toast)
    }

    // MARK: Back link

    @Test("MiraBackLink: short and long places, 44 high")
    func backLink() {
        var f = Findings(component: "MiraBackLink")
        Host.grid(chrome: 17) { w, size, scheme, room in
            for label in ["Today"] + Grid.titles.filter({ !$0.isEmpty }) {
                let laid = Host.lay(HStack { MiraBackLink(label) {}; Spacer(minLength: 0) }, room: room, size: size, scheme: scheme)
                f.check(laid["whole"].shown(in: room), "link wider than its room", w: w, size: size, "\(laid["whole"]) in \(room)")
                f.check(laid.size.height >= 44, "link under 44 high", w: w, size: size, "\(laid.size.height)")
            }
        }
        f.report(known: Known.backLink)
    }

    // MARK: Chips in a flow

    @Test("Chips and chip buttons in a FlowLayout", arguments: [false, true])
    func chips(_ form: Bool) {
        var f = Findings(component: "FlowLayout chips\(form ? " (form)" : "")")
        let words = ["Today", "Tomorrow", "12,345", "🧺 Laundry", Grid.longWord, "Every other weekday", "Ends…", "Edit"]
        Host.grid(chrome: 0) { w, size, scheme, room in
            let p = Probes()
            let laid = Host.lay(FlowLayout {
                ForEach(Array(words.enumerated()), id: \.offset) { i, word in
                    ChipButton(word, isOn: i == 0) {}.probe("chip\(i)", p)
                }
            }.environment(\.formControls, form), room: room, size: size, scheme: scheme, probes: p)
            f.check(laid["whole"].shown(in: room), "chips wider than their room", w: w, size: size, "\(laid["whole"]) in \(room)")
            for i in words.indices {
                f.check(laid["chip\(i)"].shown(in: room), "chip “\(words[i])” cut or hidden", w: w, size: size, "\(laid["chip\(i)"]) in \(room)")
                let floor = form ? MiraTheme.Metrics.controlHeight : MiraTheme.Metrics.chipHeight
                f.check(laid["chip\(i)"].height >= floor - 0.5, "chip under its height", w: w, size: size, "\(laid["chip\(i)"].height)")
            }
        }
        f.report(known: Known.chips)
    }

    // MARK: Progress: tracker tile

    @Test("TrackerTile: name, 12,345 of a goal, a note and its button")
    func trackerTile() {
        var f = Findings(component: "TrackerTile")
        Host.grid(chrome: 28 + 14 + 44) { w, size, scheme, room in
            for name in Grid.titles {
                let p = Probes()
                let laid = Host.lay(TrackerTile(name: name, value: "12,345", goal: "of 20,000 steps", note: name, tint: MiraTheme.accent,
                                                actionLabel: "Add 1,000", action: {}) {
                    HabitRing(progress: 0.6) { EmptyView() }.frame(width: 44, height: 44).probe("ring", p)
                }, room: room, size: size, scheme: scheme, probes: p)
                f.check(laid["whole"].shown(in: room), "tile wider than its room", w: w, size: size, "\(laid["whole"]) in \(room)")
                f.check(laid["ring"].shown(in: room), "progress ring cut or hidden", w: w, size: size, "\(laid["ring"])")
            }
        }
        f.report(known: Known.tracker)
    }

    // MARK: Buttons

    @Test("MiraButtonStyle pills keep their words and height", arguments: [false, true])
    func buttons(_ small: Bool) {
        var f = Findings(component: "MiraButtonStyle\(small ? " (small)" : "")")
        Host.grid(chrome: small ? 20 : 30) { w, size, scheme, room in
            for label in ["Undo", "Delete forever", "12,345", "Move “\(Grid.titles[0])” to Trash"] {
                let laid = Host.lay(HStack { Button(label) {}.buttonStyle(MiraButtonStyle(kind: .dark, small: small)); Spacer(minLength: 0) },
                                    room: room, size: size, scheme: scheme)
                f.check(laid["whole"].shown(in: room), "button wider than its room", w: w, size: size, "\(laid["whole"]) in \(room)")
                f.check(laid.size.height >= (small ? 30 : 44), "pill under \(small ? 30 : 44) high", w: w, size: size, "\(laid.size.height)")
            }
        }
        f.report(known: small ? Known.buttonsSmall : Known.buttons)
    }

    // MARK: Word bar

    @Test("WordBarFit: the five words fit with their gaps at every width and size")
    func wordBar() {
        let words = ["Today", "Calendar", "Mira", "Vision", "Library"]
        let headline: [CGFloat] = [14, 15, 16, 17, 19, 21, 23, 28, 33, 40, 47, 53]
        var f = Findings(component: "WordBarFit")
        for w in Grid.widths {
            for (i, s) in Grid.sizes.enumerated() {
                let size = WordBarFit.size(words: words, width: w - 28, wanted: headline[i])
                f.check(WordBarFit.needed(words: words, size: size) <= w - 28, "words don't fit", w: w, size: s, "at \(size)")
                f.check(size >= WordBarFit.floor, "words below the floor", w: w, size: s, "\(size)")
            }
        }
        f.report()
    }
}

/// Breaks found by these tests and not fixed yet, by component: "what @width size" prefixes and
/// why. Each is reported as a known issue for the component's owner; one that stops happening
/// fails, so it is taken off.
enum Known {
    static let taskRow = [
        "count beside the title cut or hidden @320 accessibility": "at AX2–AX5 on a 320-point phone the line beside the title moves under it but stays one fixed line (“Tomorrow · 12,345 left”, about 145 points) and runs past the row; MiraTaskRow gives it no way to wrap",
        "count beside the title cut or hidden @375 accessibility": "as at 320, AX3–AX5",
        "count beside the title cut or hidden @430 accessibility": "as at 320, AX4–AX5",
        "tick box tap area under 44": "Check's tap shape reaches 10 points past a 16 (compact) or 18 (comfortable) point box: 36 or 38 points, at every width and size",
    ]
    static let card = [
        "header title squeezed by count and button @320": "CardHeader's title shares its row with the detail and the trailing button and wraps to extra lines instead of moving them under it",
        "header title squeezed by count and button @375": "as at 320, small to xxxLarge",
        "header title squeezed by count and button @430": "as at 320, xLarge to AX1",
        "header title squeezed by count and button @744 accessibility": "as at 320, AX3 to AX5",
        "header title squeezed by count and button @1024 accessibility5": "as at 320",
    ]
    static let foldMeta = [
        "title squeezed by the count @320": "FoldSection keeps meta words (\"12,345 of 20,000 done\") beside the title below the accessibility sizes; the title loses its room and wraps to extra lines (small to xLarge)",
        "title squeezed by the count @375": "as at 320, large to xxxLarge",
        "title squeezed by the count @430": "as at 320, xxLarge and xxxLarge",
    ]
    static let pageHeader: [String: String] = [:]
    static let segmentSmall = [
        "option under the 30-point floor": "MiraSegment(small:) options are 28 points high at every width and size",
    ]
    static let toast = [
        "toast wider than its room (with Open) @320 accessibility4": "with Open and Undo both fixed-size, the pill is wider than a 320-point screen at AX4",
        "toast wider than its room (with Open) @320 accessibility5": "as above, AX5",
        "toast wider than its room (with Open) @375 accessibility5": "as above, 375 points at AX5",
    ]
    static let backLink: [String: String] = [:]
    static let chips: [String: String] = [:]
    static let tracker: [String: String] = [:]
    static let buttons = [
        "pill under 44 high": "MiraButtonStyle's regular pill is 34 points high (minHeight 34) at every width and size",
    ]
    static let buttonsSmall = [
        "pill under 30 high": "MiraButtonStyle(small: true) is 26 points high (minHeight 26) at every width and size",
    ]
}
