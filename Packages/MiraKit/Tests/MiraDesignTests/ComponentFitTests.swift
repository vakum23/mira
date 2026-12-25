import SwiftUI
import Testing
import MiraCore
@testable import MiraDesign

/// Every shared MiraDesign piece, on its own, at 320 · 375 · 430 · 768 · 1024 points, every text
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
                    // The tick box's own frame plus how far its tap shape reaches past it on each side.
                    let tap = full["box"].height + 2 * Check.reach(full["box"].height)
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
                    Text("Tomorrow · 12,345 left").font(MiraTheme.Fonts.inter(density.note)).besideWords()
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

    @Test("PageHeader: section tabs, then one full-width switch or a search with its button")
    func pageHeader() {
        var f = Findings(component: "PageHeader / SectionTabs")
        let tabs: [[String]] = [["Day", "Week", "Month", "Year"], ["Projects", "Notebook", "Areas", "Collections", "Archive"]]
        let filters = ["All", "Active", "Paused", "Someday", "Done"]
        Host.grid(chrome: 0) { w, size, scheme, room in
            for words in tabs {
                let sections = Array(words.enumerated()).map { ($0.offset, $0.element) }
                let p = Probes()
                let laid = Host.lay(PageHeader("Library", sections: sections, selection: .constant(0),
                                               control: .segment(filters, counted: true)) {
                    MiraSegment(filters.enumerated().map { .init($0.offset, $0.element, count: $0.offset == 0 ? 12_345 : nil, said: "12,345 projects") },
                                selection: .constant(0), fill: true).probe("switch", p)
                }, room: room, size: size, scheme: scheme, probes: p)
                f.check(laid["whole"].shown(in: room), "tabs wider than their room (\(words.count) words)", w: w, size: size,
                        "\(laid["whole"]) in \(room)")
                f.check(laid["switch"].shown(in: room), "header switch cut or hidden (\(words.count) words)", w: w, size: size,
                        "\(laid["switch"]) in \(room)")
                f.check(laid["switch"].height >= 44, "header switch under 44 high", w: w, size: size, "\(laid["switch"].height)")
            }
        }
        // The search's button, icon and insets don't grow with text: 110 points of chrome.
        Host.grid(chrome: 110) { w, size, scheme, room in
            let q = Probes()
            let search = Host.lay(PageHeader("Library", sections: [(0, "Notebook"), (1, "Notes")], selection: .constant(0),
                                             control: .search(button: "Open notebook")) {
                HeaderSearch("Search your handwriting", text: .constant(""), icon: .pencil, button: "Open notebook") {}.probe("search", q)
            }, room: room, size: size, scheme: scheme, probes: q)
            f.check(search["search"].shown(in: room), "header search cut or hidden", w: w, size: size, "\(search["search"]) in \(room)")
            f.check(search["search"].height >= 44, "header search under 44 high", w: w, size: size, "\(search["search"].height)")
        }
        f.report(known: Known.pageHeader)
    }

    // MARK: Segment

    @Test("MiraSegment, two and three options, both sizes", arguments: [false, true])
    func segment(_ small: Bool) {
        var f = Findings(component: "MiraSegment (\(small ? "small" : "regular"))")
        let sets: [[String]] = [["Page", "Day"], ["Agenda", "Blocks", "Journal"], ["12,345", "🧺 Laundry", Grid.longWord]]
        for words in sets {
            let chrome = (small ? 6 : 8) + CGFloat(words.count) * (small ? 22 : 36)
            Host.grid(chrome: chrome) { w, size, scheme, room in
                let options = words.enumerated().map { MiraSegment<Int>.Option($0.offset, $0.element) }
                let laid = Host.lay(MiraSegment(options, selection: .constant(0), small: small), room: room, size: size, scheme: scheme)
                f.check(laid["whole"].shown(in: room), "switch wider than its room (\(words.joined(separator: " | ").prefix(24)))",
                        w: w, size: size, "\(laid["whole"]) in \(room)")
                let button = laid.size.height - (small ? 6 : 8)
                f.check(button >= 30, "option under the 30-point floor", w: w, size: size, "\(button) high")
                // Build 14, 4.2: on a touch screen the small switch is 36 to look at, 44 to tap.
                if small {
                    f.check(button >= MiraTheme.Metrics.Touch.segmentSmall - 0.5, "small option under 36 drawn", w: w, size: size, "\(button) high")
                }
                for t in laid.taps {
                    f.check(t.reach.height >= HitSize.full - 0.5, "option tap under 44", w: w, size: size, "\(t.reach.size)")
                }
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
                    // One line; with Open and Undo, the buttons may take one more line under the message.
                    f.check(laid.size.height <= (open ? 60 + 28 + 6 : 60), "toast not one line", w: w, size: size, "\(laid.size.height)")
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
                // Build 14, 4.2: the pill is drawn 34 (26 small) and its tap reaches 44, measured
                // where the finger meets it (the button's frame and its hit area's reach).
                f.check(laid.size.height >= (small ? 26 : MiraTheme.Metrics.Touch.pill) - 0.5, "pill under its drawn height", w: w, size: size,
                        "\(laid.size.height)")
                f.check(!laid.taps.isEmpty, "pill not a button", w: w, size: size, label)
                for t in laid.taps {
                    f.check(t.reach.height >= HitSize.full - 0.5, "pill under 44 high to tap", w: w, size: size, "\(t.frame.size) reaching \(t.reach.size)")
                }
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

    // MARK: Marks (build 10): rules, dots, rings, progress lines, round and icon buttons

    @Test("Rule and edgeRule: a rule takes no room and never runs past it")
    func rules() {
        var f = Findings(component: "Rule / edgeRule")
        Host.grid(chrome: 0) { w, size, scheme, room in
            for title in Grid.titles {
                let p = Probes()
                let bare = Host.lay(Text(title).font(MiraTheme.Fonts.body), room: room, size: size, scheme: scheme)
                let ruled = Host.lay(Text(title).font(MiraTheme.Fonts.body).frame(maxWidth: .infinity, alignment: .leading)
                    .edgeRule(.bottom).edgeRule(.leading, MiraTheme.margin, weight: MiraTheme.Metrics.markRule, when: !title.isEmpty),
                                     room: room, size: size, scheme: scheme)
                f.check(ruled["whole"].shown(in: room) || title.isEmpty, "ruled row wider than its room", w: w, size: size, "\(ruled["whole"]) in \(room)")
                f.check(abs(ruled.size.height - bare.size.height) < 0.5, "edge rule changes the row's height", w: w, size: size,
                        "\(ruled.size.height) vs \(bare.size.height)")
                let rule = Host.lay(VStack(spacing: 0) { Rule().probe("rule", p); Rule(weight: MiraTheme.Metrics.boldRule, length: room * 0.4) },
                                    room: room, size: size, scheme: scheme, probes: p)
                f.check(rule["rule"].shown(in: room) && abs(rule["rule"].width - room) < 0.5, "rule not across its room", w: w, size: size,
                        "\(rule["rule"]) in \(room)")
                f.check(abs(rule["rule"].height - MiraTheme.Metrics.hairline) < 0.01, "rule not a hairline", w: w, size: size, "\(rule["rule"].height)")
            }
        }
        f.report()
    }

    @Test("Dot, Ring, DueRing and RoundIcon keep their sizes beside long words")
    func dotsAndRings() {
        var f = Findings(component: "Dot / Ring / DueRing / RoundIcon")
        Host.grid(chrome: 10 + 3 * 8 + 44) { w, size, scheme, room in
            for title in Grid.titles {
                let p = Probes()
                let laid = Host.lay(HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Dot(MiraTheme.accent).probe("dot", p)
                    Ring(MiraTheme.sub, dash: [2, 2], size: MiraTheme.Metrics.Calendar.legendRing).probe("ring", p)
                    DueRing(hard: true).probe("due", p)
                    Text(title).font(MiraTheme.Fonts.body).frame(maxWidth: .infinity, alignment: .leading)
                    RoundIcon(.plus, diameter: HitSize.full).probe("round", p)
                }, room: room, size: size, scheme: scheme, probes: p)
                f.check(laid["whole"].shown(in: room), "row wider than its room", w: w, size: size, "\(laid["whole"]) in \(room)")
                for (part, side) in [("dot", MiraTheme.Metrics.dot), ("ring", MiraTheme.Metrics.Calendar.legendRing),
                                     ("due", MiraTheme.Metrics.dueMark), ("round", HitSize.full)] {
                    f.check(laid[part].shown(in: room), "\(part) cut or hidden", w: w, size: size, "\(laid[part])")
                    f.check(abs(laid[part].width - side) < 0.5 && abs(laid[part].height - side) < 0.5, "\(part) squeezed", w: w, size: size,
                            "\(laid[part].size), wants \(side)")
                }
            }
        }
        f.report()
    }

    @Test("ProgressLine: fill stays on its track, at its weight, for any fraction", arguments: [false, true])
    func progressLine(_ grows: Bool) {
        var f = Findings(component: "ProgressLine\(grows ? " (grows)" : "")")
        Host.grid(chrome: 0) { w, size, scheme, room in
            for fraction in [-0.5, 0, 0.3, 1, 1.7] {
                let laid = Host.lay(ProgressLine(fraction, grows: grows), room: room, size: size, scheme: scheme)
                f.check(laid["whole"].shown(in: room), "line wider than its room (\(fraction))", w: w, size: size, "\(laid["whole"]) in \(room)")
                f.check(abs(laid.size.height - MiraTheme.Metrics.progressLine) < 0.5, "line not at its weight", w: w, size: size, "\(laid.size.height)")
            }
        }
        f.report()
    }

    @Test("IconTap: the whole box is the tap, at its size")
    func iconTap() {
        var f = Findings(component: "IconTap")
        Host.grid(chrome: 0) { w, size, scheme, room in
            for side in [MiraTheme.Metrics.smallIconTap, MiraTheme.Metrics.iconTap, HitSize.full] {
                let laid = Host.lay(HStack { Spacer(minLength: 0); IconTap(.close, size: 11, side: side) }, room: room, size: size, scheme: scheme)
                f.check(laid["whole"].shown(in: room), "box wider than its room", w: w, size: size, "\(laid["whole"]) in \(room)")
                f.check(abs(laid.size.height - side) < 0.5, "box not \(side) high", w: w, size: size, "\(laid.size.height)")
            }
        }
        f.report()
    }

    @Test("FindField: the words, and the clear button once there are some, inside its room")
    func findField() {
        var f = Findings(component: "FindField")
        Host.grid(chrome: 12 + 14 + 8 + 8 + 32 + 12) { w, size, scheme, room in
            for words in ["", "pottery", Grid.longWord, Grid.titles[0]] {
                let laid = Host.lay(FindField("Find something", text: .constant(words)), room: room, size: size, scheme: scheme)
                f.check(laid["whole"].shown(in: room), "field wider than its room", w: w, size: size, "\(laid["whole"]) in \(room)")
                f.check(laid.size.height >= MiraTheme.Metrics.findField - 0.5, "field under its height", w: w, size: size, "\(laid.size.height)")
            }
        }
        f.report()
    }

    @Test("TitleAndAside: one line; the aside only beside a whole title")
    func titleAndAside() {
        var f = Findings(component: "TitleAndAside")
        Host.grid(chrome: 0) { w, size, scheme, room in
            for title in Grid.titles {
                let p = Probes()
                let laid = Host.lay(TitleAndAside {
                    Text(title).font(MiraTheme.Fonts.serif(13.5)).lineLimit(1)
                } aside: {
                    Text("continues to Mar 4 →").font(MiraTheme.Fonts.serifItalic(12)).lineLimit(1).fixedSize().probe("aside", p)
                }, room: room, size: size, scheme: scheme, probes: p)
                // An empty title with no room for the aside leaves nothing to show, so the row is
                // zero wide there; it still must never run past its room.
                let whole = laid["whole"]
                f.check(title.isEmpty ? whole.maxX <= room + 0.5 : whole.shown(in: room), "row wider than its room", w: w, size: size,
                        "\(title.isEmpty ? "empty title: " : "")\(whole) in \(room)")
                f.check(laid.size.height <= lineHeight(13.5) + 4, "more than one line", w: w, size: size, "\(laid.size.height)")
                // A short title with room to spare keeps its aside.
                if title.count < 12, room >= 300 {
                    f.check(laid["aside"].shown(in: room), "aside hidden beside a short title", w: w, size: size, "\(laid["aside"])")
                }
            }
        }
        f.report()
    }

    @Test("StepTrack: four named steps fit their room")
    func stepTrack() {
        var f = Findings(component: "StepTrack")
        Host.grid(chrome: 18) { w, size, scheme, room in
            for current in [0, 3] {
                let laid = Host.lay(StepTrack(["Look back", "Move what’s open", "Check focus", "Plan the week"], current: current) { _ in },
                                    room: room, size: size, scheme: scheme)
                f.check(laid["whole"].shown(in: room), "track wider than its room", w: w, size: size, "\(laid["whole"]) in \(room)")
                f.check(laid.size.height <= MiraTheme.Metrics.stepLine + 4 + lineHeight(11) + 2, "a step's name took two lines", w: w, size: size,
                        "\(laid.size.height)")
            }
        }
        f.report()
    }

    // Counts show only in the page header's full-width switch (build 10), on the chosen option.
    @Test("MiraSegment with counts: one line, at the header row's height")
    func segmentCounts() {
        var f = Findings(component: "MiraSegment (counts)")
        let options: [MiraSegment<Int>.Option] = [.init(0, "All", count: 12_345), .init(1, "Active", count: 3, said: "3 projects"),
                                                  .init(2, "Done", count: 0)]
        Host.grid(chrome: 8 + 3 * 36) { w, size, scheme, room in
            let laid = Host.lay(MiraSegment(options, selection: .constant(1), fill: true), room: room, size: size, scheme: scheme)
            f.check(abs(laid.size.height - HeaderFit.row) < 0.5, "switch not one line high", w: w, size: size,
                    "\(laid.size.height)")
        }
        f.report()
    }
}

/// Breaks found by these tests and not fixed yet, by component: "what @width size" prefixes and
/// why. Each is reported as a known issue for the component's owner; one that stops happening
/// fails, so it is taken off.
enum Known {
    static let taskRow: [String: String] = [:]
    static let card: [String: String] = [:]
    static let foldMeta = [
        "title squeezed by the count @375": "build 9: meta now moves under the title when both don't fit (TitleRow's rule), but at 375 xxLarge the colour dot's 16 points still cost the emoji title one more line (112 high, 70 without dot and meta)",
    ]
    static let pageHeader: [String: String] = [:]
    static let segmentSmall: [String: String] = [:]
    static let toast = [
        "toast wider than its room (with Open) @320 accessibility5": "build 9: the buttons now go under the message when they don't fit, but at 320 AX5 Open and Undo side by side are 136 points in 130 of room; they would have to stack too",
    ]
    static let backLink: [String: String] = [:]
    static let chips: [String: String] = [:]
    static let tracker: [String: String] = [:]
    static let buttons: [String: String] = [:]
    static let buttonsSmall: [String: String] = [:]
}

/// Build 14 review (U): a hardware keyboard's thin bar doesn't count as a keyboard taking room.
@Suite("Keyboard room")
struct KeyboardRoomTests {
    @Test func onlyAnOnScreenKeyboardTakesRoom() {
        #expect(!KeyboardRoom.takesRoom(CGRect(x: 0, y: 1300, width: 1024, height: 69)))
        #expect(KeyboardRoom.takesRoom(CGRect(x: 0, y: 900, width: 1024, height: 398)))
        #expect(KeyboardRoom.takesRoom(nil))
    }
}
