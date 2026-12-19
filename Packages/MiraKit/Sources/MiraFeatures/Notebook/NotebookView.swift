import SwiftUI
import SwiftData
import MiraCore
import MiraModel
import MiraDomain
import MiraParse
import MiraDesign
#if canImport(PencilKit) && os(iOS)
import PencilKit
#endif

/// The notebook (`library.js` nbBar, paperHTML). On iPad you write with Pencil on ruled paper with
/// holes, a stamp and Mira's margin; everywhere you can type a line. Parse reads the page and
/// files each line, with Mira's pencil marks beside them and her notes in the margin.
public struct NotebookView: View {
    @Environment(MiraSession.self) private var session
    @Environment(\.openPlace) private var openPlace
    /// The page on show. nil: today's newest page, or a fresh one for today.
    @State private var pageID: UUID?
    @State private var typed = ""
    @FocusState private var typing: Bool
    @State private var parsing = false
    @State private var chip: ParseChip?
    @State private var speaking = false
    @State private var pop: UUID?
    @State private var showMore = false
    @State private var confirmDelete = false
    @State private var editing: EditorTarget?
    @State private var pageWidth: CGFloat = 0
    @State private var ink = InkState.load()
    @State private var toolPop = false
    @State private var parsedTick = 0
    @State private var review: ReviewBatch?
    /// Pinch zoom on the page (1 to 3) and the zoom box's window, when it's open.
    @State private var zoom: CGFloat = 1
    @State private var pinchFrom: CGFloat?
    @State private var contentHeight: CGFloat = 0
    @State private var zoomTrack: ZoomTrack?
    @Environment(\.horizontalSizeClass) private var sizeClass
    #if canImport(PencilKit) && os(iOS)
    @State private var canvas = PKCanvasView()
    #endif
    /// Whether the page's ink has a step to undo or redo, read from the canvas's undo manager
    /// whenever it changes, so the bar's buttons are off when there's nothing to do.
    @State private var canUndo = false
    @State private var canRedo = false

    struct ParseChip: Equatable {
        let id = UUID()
        let text: String
        static func == (a: ParseChip, b: ParseChip) -> Bool { a.id == b.id }
    }

    public init(startDay: LocalDay? = nil) {}

    public init(pageID: UUID?) {
        _pageID = State(initialValue: pageID)
    }

    private var layout: Layout {
        if Device.isMac { return .mac }
        if sizeClass == .compact { return .phone }
        return pageWidth > 0 && pageWidth < 900 ? .padP : .padL
    }

    public var body: some View {
        let _ = session.revision
        let pages = session.queries.pages()
        let page = currentPage(pages)
        let index = page.flatMap { p in pages.firstIndex { $0.id == p.id } }

        // The width comes from the space the screen gives the notebook, never from what's in
        // it (Dec 19). It used to be read off the page's scroll view, which sits under the bar:
        // turned to portrait, the landscape bar held the column wide, so the width stayed
        // landscape (page and Parse cut off), and near the 900-point switch the two layouts
        // kept swapping each other until iOS stopped Mira.
        GeometryReader { space in
        VStack(spacing: 0) {
            NotebookBar(layout: layout, page: page, pageNumber: index.map { pages.count - $0 },
                        today: session.today, hasPrev: index.map { $0 + 1 < pages.count } ?? !pages.isEmpty,
                        hasNext: index.map { $0 > 0 } ?? false, ink: $ink, toolPop: $toolPop,
                        showMarks: Binding(get: { session.showMarks }, set: { session.showMarks = $0 }),
                        parsing: parsing, parsedTick: parsedTick,
                        flip: { flip(by: $0, pages: pages, current: index) },
                        allPages: { openPlace(.library) },
                        undo: undoInk, redo: redoInk, canUndo: canUndo, canRedo: canRedo,
                        type: { typing = true },
                        parse: { Task { await parse(page) } },
                        more: { showMore = true },
                        speak: { speaking = true },
                        zoomBox: { toggleZoomBox(page) }, zoomBoxOn: zoomTrack != nil)
            ScrollView(zoom > 1.01 ? [.vertical, .horizontal] : .vertical) {
                sheet(page)
                    .padding(.horizontal, layout.sheetInset)
                    .padding(.top, 14)
                    .padding(.bottom, zoomTrack == nil ? (layout == .phone ? 30 : 36) : 260)
                    .frame(maxWidth: layout == .mac ? 1060 : 1120)
                    // Straight from the space, not the stored copy: a turn that keeps the same
                    // layout (portrait 820 to a 590 split) didn't always update the copy.
                    .frame(width: space.size.width)
                    // Its own height, whatever the zoomed frame around it offers (no feedback loop).
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                    .scaleEffect(zoom, anchor: .topLeading)
                    .frame(width: space.size.width * zoom, height: contentHeight > 0 ? contentHeight * zoom : nil, alignment: .topLeading)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("Notebook page")
            }
            .scrollDismissesKeyboard(.interactively)
            .overlay {
                // Tapping the page closes the pen menu, as in the prototype.
                if toolPop {
                    Color.clear.contentShape(Rectangle())
                        .onTapGesture { withAnimation(MiraTheme.Motion.ease) { toolPop = false } }
                }
            }
            .overlay(alignment: .bottomLeading) {
                if zoom > 1.01 {
                    Button { withAnimation(MiraTheme.Motion.ease) { zoom = 1 } } label: {
                        Text("\(Int((zoom * 100).rounded()))% · Fit page")
                            .font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.ink)
                            .padding(.horizontal, 12).frame(height: 30)
                            .background(MiraTheme.card, in: Capsule())
                            .overlay(Capsule().strokeBorder(MiraTheme.line))
                            .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
                    }
                    .buttonStyle(PressScale())
                    .padding(16)
                    .accessibilityLabel("Zoom \(Int((zoom * 100).rounded())) percent. Fit the page")
                }
            }
            #if canImport(PencilKit) && os(iOS)
            if let track = zoomTrack, Device.isPad {
                ZoomBox(canvas: canvas, track: Binding(get: { track }, set: { zoomTrack = $0 }), ink: ink) {
                    withAnimation(MiraTheme.Motion.ease) { zoomTrack = nil }
                }
                .transition(.move(edge: .bottom))
            }
            #endif
        }
        .frame(width: space.size.width, height: space.size.height)
        .onChange(of: space.size.width, initial: true) { _, w in
            if abs(w - pageWidth) > 0.5 { pageWidth = w }
        }
        }
        .background(MiraTheme.paper)
        // Not the undo manager's checkpoint: that fires on every pass of the run loop, and
        // reading it kept Mira from ever going idle. A stroke closes a group; undo and redo say so.
        .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerDidCloseUndoGroup)) { _ in readUndo() }
        .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerDidUndoChange)) { _ in readUndo() }
        .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerDidRedoChange)) { _ in readUndo() }
        .onChange(of: pageID) { readUndo() }
        .sheet(isPresented: $showMore) {
            NotebookMoreSheet(page: page, showMarks: Binding(get: { session.showMarks }, set: { session.showMarks = $0 }),
                              newPage: newPage, allPages: { openPlace(.library) }, delete: { confirmDelete = true })
        }
        .sheet(isPresented: $confirmDelete) {
            if let page { DeletePageSheet(page: page, onlyPage: pages.count < 2) { pageID = nil } }
        }
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(isPresented: $speaking) {
            VoiceCaptureSheet(ontoPage: { said in
                let p = page ?? session.commands.page(for: session.today)
                if pageID == nil { pageID = p.id }
                for line in said { _ = session.commands.appendLine(line, to: p) }
                session.changed()
            })
        }
        .sheet(item: $review) { batch in
            ParseReviewSheet(batch: batch) { lines in
                let (summary, undo) = session.commands.file(lines, on: batch.page)
                finishParse(summary, undo)
            }
        }
        .sensoryFeedback(.success, trigger: parsedTick)
        .onChange(of: ink) { _, now in now.save() }
    }

    // MARK: Page

    private func currentPage(_ pages: [Page]) -> Page? {
        if let pageID, let p = pages.first(where: { $0.id == pageID }) { return p }
        return session.queries.page(on: session.today)
    }

    @ViewBuilder
    private func sheet(_ page: Page?) -> some View {
        let lh = layout.lineHeight
        let textLines = page?.textLines ?? []
        let rowsAbove = 1 + textLines.count + (showsTypeRow ? 1 : 0)
        let fill = max(layout == .phone ? 6 : 12, (layout == .phone ? 14 : 20) - rowsAbove)
        let parsed = page?.parsedAt != nil
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                headRow(page, lh: lh)
                ForEach(Array(textLines.enumerated()), id: \.offset) { i, line in
                    textRow(line, index: i, page: page, lh: lh, parsed: parsed)
                }
                if showsTypeRow { typeRow(page, lh: lh) }
                ForEach(0..<fill, id: \.self) { _ in blankRow(lh: lh, paper: page?.paper) }
            }
            .padding(.top, 30)
            .padding(.bottom, 34)
            .background(alignment: .topLeading) { PaperPattern(paper: page?.paper ?? "lined", lineHeight: lh) }
            if layout != .phone {
                Rectangle().fill(MiraTheme.margin).frame(width: 1.5)
                    .frame(maxHeight: .infinity)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, layout.marginWidth)
                    .allowsHitTesting(false)
                Holes().padding(.leading, 22).allowsHitTesting(false)
            }
            #if canImport(PencilKit) && os(iOS)
            if Device.isPad {
                InkCanvas(canvas: canvas, ink: ink, drawing: page?.drawing, onChange: { data in
                    let p = page ?? session.commands.page(for: session.today)
                    if pageID == nil { pageID = p.id }
                    session.commands.setDrawing(data, on: p, strokes: Self.strokeBounds(data))
                }, onPinch: { scale, ended in
                    // Pinch to zoom the page, 1× to 3×, like paper under a loupe.
                    let from = pinchFrom ?? zoom
                    if pinchFrom == nil { pinchFrom = zoom }
                    zoom = min(3, max(1, from * scale))
                    if ended {
                        pinchFrom = nil
                        if zoom < 1.08 { withAnimation(MiraTheme.Motion.ease) { zoom = 1 } }
                    }
                })
                .allowsHitTesting(ink.tool != .text && ink.tool != .lasso)
                if ink.tool == .lasso { LassoLayer(canvas: canvas) }
            }
            #endif
            if let t = zoomTrack {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(MiraTheme.accent, lineWidth: 1.5)
                    .background(MiraTheme.accent.opacity(0.06), in: RoundedRectangle(cornerRadius: 4))
                    .frame(width: t.width, height: t.lineHeight)
                    .offset(x: t.x, y: t.y)
                    .allowsHitTesting(false)
                    .animation(MiraTheme.Motion.ease, value: t)
            }
            if session.showMarks, layout != .phone, let page {
                ForEach(inkMarks(page), id: \.id) { m in
                    MarginNote(text: m.text, inbox: m.inbox)
                        .frame(width: layout.marginWidth - 34, alignment: .leading)
                        .offset(x: max(0, pageWidthInSheet - layout.marginWidth + 18), y: m.y)
                }
            }
            if let page, let id = pop, let line = page.shownLines.first(where: { $0.id == id }) {
                MarkPopover(line: line, close: { withAnimation(MiraTheme.Motion.ease) { pop = nil } },
                            open: { if let e = line.entry { editing = EditorTarget(mode: .edit(e, day: e.day)) } })
                    .padding(.leading, max(8, layout.gutter - 6))
                    .padding(.top, CGFloat((textLines.firstIndex { $0.text == line.text } ?? 0) + 2) * lh + (layout == .phone ? 18 : 26))
                    .transition(.offset(y: 12).combined(with: .opacity))
                    .zIndex(5)
            }
        }
        .overlay(alignment: .topTrailing) {
            if let page {
                Text(Self.stamp(page.createdAt))
                    .font(Font.custom("Inter", size: 9.5, relativeTo: .caption2).weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(MiraTheme.faint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(MiraTheme.cardWarm.opacity(0.85), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(MiraTheme.line))
                    .padding(.top, 9)
                    .padding(.trailing, 16)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .top) {
            if let chip {
                FiledChip(text: chip.text) { undoParse() }
                    .padding(.top, 12)
                    .id(chip.id)
                    .transition(.offset(y: -8).combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottomTrailing) {
            // Flip mode (`.nb-curl`): the corner turns to the next page, or a new one at the end.
            if session.preferences.pageFlow != "scroll" { PageCurl(action: turnPage) }
        }
        .background(MiraTheme.cardWarm)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.05)))
        .shadow(color: Color(red: 90 / 255, green: 60 / 255, blue: 20 / 255).opacity(0.3), radius: 22, y: 20)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidthInSheet = $0 }
    }

    @State private var pageWidthInSheet: CGFloat = 0

    private var showsTypeRow: Bool { !Device.isPad || ink.tool == .text }

    private func headRow(_ page: Page?, lh: CGFloat) -> some View {
        let filed = (page?.shownLines ?? []).filter { !$0.filedTo.isEmpty && !$0.isInInbox }.count
        return row(lh: lh, paper: page?.paper) {
            if let head = page?.heading {
                Text(head)
                    .font(MiraTheme.Fonts.hand(layout == .phone ? 29 : 36))
                    .foregroundStyle(MiraTheme.accentInk)
                    .padding(.horizontal, 4)
                    .lineLimit(1)
                    .background(alignment: .bottom) {
                        HeadUnderline().stroke(MiraTheme.accentInk, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                            .frame(height: 6).offset(y: 9).padding(.horizontal, -8)
                    }
            }
        } margin: {
            if session.showMarks && filed > 0 && page?.hasUnparsedChanges == false {
                PencilNote("\(filed) filed", size: 16).foregroundStyle(MiraTheme.faint)
            }
        }
    }

    private func textRow(_ line: Page.TextLine, index: Int, page: Page?, lh: CGFloat, parsed: Bool) -> some View {
        let capture = page?.capture(for: line.text)
        let marks = session.showMarks
        let filed = capture.map { !$0.filedTo.isEmpty } ?? false
        let inbox = capture?.isInInbox ?? false
        let done = capture?.entry?.status == .done
        return row(lh: lh, paper: page?.paper) {
            ZStack(alignment: .bottomLeading) {
                if capture == nil {
                    BreathDot().offset(x: -16, y: -8)
                }
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .lastTextBaseline, spacing: 12) {
                        Text(line.text)
                            .font(line.inHand ? MiraTheme.Fonts.hand(layout == .phone ? 26 : 31) : TypedFont.font(session.preferences.typedFont, size: 17.5))
                            .foregroundStyle(Color.miraNavy)
                            .lineLimit(1)
                            .padding(.horizontal, 4)
                            .highlighter(marks && filed && !inbox, opacity: 0.58)
                            .layoutPriority(1)
                            .underline(marks && inbox, pattern: .dot, color: MiraTheme.accent)
                        if marks, let capture, filed {
                            Button {
                                withAnimation(MiraTheme.Motion.pop) { pop = pop == capture.id ? nil : capture.id }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(inbox ? "? Inbox" : "→ " + capture.filedTo)
                                    if done { LineIcon(.check, size: 13).foregroundStyle(MiraTheme.accent) }
                                }
                                .font(MiraTheme.Fonts.hand(inbox ? 18 : 17).weight(inbox ? .semibold : .medium))
                                .foregroundStyle(inbox ? MiraTheme.accent : MiraTheme.accentInk)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .padding(.bottom, 4)
                            }
                            .buttonStyle(.plain)
                            .pop(on: parsedTick > 0)
                            .accessibilityLabel(inbox ? "In Inbox" : "Filed: \(capture.filedTo)")
                        }
                    }
                    if layout == .phone, marks, let note = capture?.marginNote, !inbox {
                        PencilNote(note, size: 16).padding(.leading, 4).writeIn()
                    }
                }
            }
        } margin: {
            if marks, !inbox, let note = capture?.marginNote {
                PencilNote(note, size: 18).writeIn(delay: 0.9 + Double(index) * 0.15)
            }
        }
    }

    private func typeRow(_ page: Page?, lh: CGFloat) -> some View {
        row(lh: lh, paper: page?.paper) {
            TextField(Device.isPad ? "Type a line…" : "Type a line onto the page…", text: $typed)
                .font(TypedFont.font(session.preferences.typedFont, size: 17.5))
                .foregroundStyle(Color.miraNavy)
                .textFieldStyle(.plain)
                .focused($typing)
                .submitLabel(.return)
                .onSubmit { addLine(to: page) }
                .padding(.horizontal, 4)
                .padding(.bottom, 2)
                .accessibilityLabel("Type a line")
        } margin: { EmptyView() }
    }

    private func blankRow(lh: CGFloat, paper: String?) -> some View {
        row(lh: lh, paper: paper) { Color.clear.frame(height: 1) } margin: { EmptyView() }
    }

    /// One ruled line: the ink area from the gutter, then Mira's margin on iPad and Mac.
    private func row<Ink: View, Margin: View>(lh: CGFloat, paper: String?, @ViewBuilder ink: () -> Ink,
                                              @ViewBuilder margin: () -> Margin) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            ZStack(alignment: .bottomLeading) { Color.clear; ink() }
                .padding(.leading, layout.gutter)
                .padding(.trailing, 14)
                .padding(.bottom, 7)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            if layout != .phone {
                margin()
                    .padding(EdgeInsets(top: 0, leading: 18, bottom: 8, trailing: 16))
                    .frame(width: layout.marginWidth, alignment: .bottomLeading)
                    .frame(maxHeight: .infinity, alignment: .bottomLeading)
            }
        }
        .frame(height: lh)
        .overlay(alignment: .bottom) {
            if (paper ?? "lined") == "lined" { Rectangle().fill(Color(miraHex: "#EBE2D3")).frame(height: 1) }
        }
    }

    // MARK: Marks for ink

    struct InkMark: Identifiable {
        let id: UUID
        let text: String
        let inbox: Bool
        let y: CGFloat
    }

    /// One mark per handwritten line, level with its line, in the margin, never on the writing.
    private func inkMarks(_ page: Page) -> [InkMark] {
        var out: [InkMark] = []
        // Below the heading row, so marks never sit on "3 filed".
        var nextFree: CGFloat = 30 + layout.lineHeight + 4
        let strokes = Self.strokeBounds(page.drawing)
        let lines = (page.lines ?? []).compactMap { l -> (CaptureLine, LineBounds)? in
            guard let b = l.bounds, !l.mark.isEmpty else { return nil }
            // Erased ink takes its margin note with it; the filed item stays.
            guard InkCoverage.stillWritten(b, strokes: strokes) else { return nil }
            return (l, b)
        }
        for (line, b) in lines.sorted(by: { $0.1.y < $1.1.y }) {
            let y = max(b.y + b.height - 26, nextFree)
            let text = line.isInInbox ? "? Inbox" : ["→ " + line.filedTo, line.marginNote].compactMap { $0 }.joined(separator: "\n")
            out.append(InkMark(id: line.id, text: text, inbox: line.isInInbox, y: y))
            nextFree = y + (line.marginNote == nil ? 28 : 50)
        }
        return out
    }

    /// The bounds of each stroke on a page, cached by the drawing's bytes.
    @MainActor private static var strokeCache: (Data, [LineBounds])?
    @MainActor static func strokeBounds(_ data: Data?) -> [LineBounds] {
        guard let data, !data.isEmpty else { return [] }
        if let c = strokeCache, c.0 == data { return c.1 }
        #if canImport(PencilKit) && os(iOS)
        let out = ((try? PKDrawing(data: data))?.strokes ?? []).map { s in
            let r = s.renderBounds
            return LineBounds(x: r.minX, y: r.minY, width: r.width, height: r.height)
        }
        #else
        let out: [LineBounds] = []
        #endif
        strokeCache = (data, out)
        return out
    }

    /// Opens the zoom box on the first free line below what's written, or closes it.
    private func toggleZoomBox(_ page: Page?) {
        toolPop = false
        if zoomTrack != nil { withAnimation(MiraTheme.Motion.ease) { zoomTrack = nil }; return }
        let lh = Double(layout.lineHeight)
        let top = 30.0 + lh * Double(1 + (page?.textLines.count ?? 0) + (showsTypeRow ? 1 : 0))
        let inkBottom = Self.strokeBounds(page?.drawing).map { $0.y + $0.height }.max() ?? 0
        let rows = max(0, ((max(top, inkBottom) - 30) / lh).rounded(.up))
        let left = Double(layout.gutter)
        let right = Double(max(pageWidthInSheet, 400) - layout.marginWidth - 16)
        ink.tool = ink.isPen && ink.tool != .text ? ink.tool : .pen
        withAnimation(MiraTheme.Motion.ease) {
            zoomTrack = ZoomTrack(x: left, y: 30 + rows * lh, width: min(260, (right - left) * 0.45), lineHeight: lh, left: left, right: right)
        }
    }

    // MARK: Actions

    private func flip(by step: Int, pages: [Page], current: Int?) {
        let i = (current ?? -1) + (step < 0 ? 1 : -1)
        guard i >= 0, i < pages.count else { return }
        withAnimation(MiraTheme.Motion.ease) {
            pop = nil
            pageID = pages[i].id
        }
    }

    private func turnPage() {
        let pages = session.queries.pages()
        let index = currentPage(pages).flatMap { p in pages.firstIndex { $0.id == p.id } }
        if let index, index > 0 { flip(by: 1, pages: pages, current: index) } else { newPage() }
    }

    private func newPage() {
        let (p, undo) = session.commands.newPage(on: session.today, paper: session.preferences.paper.pageID)
        session.show(undo)
        withAnimation(MiraTheme.Motion.ease) { pageID = p.id }
    }

    private func addLine(to page: Page?) {
        let text = typed.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        let p = page ?? session.commands.page(for: session.today)
        if pageID == nil { pageID = p.id }
        _ = session.commands.appendLine(text, to: p)
        session.changed()
        typed = ""
        typing = true
    }

    @State private var lastParse: Undo?

    private func parse(_ page: Page?) async {
        guard let page, page.hasUnparsedChanges else { return }
        parsing = true
        defer { parsing = false }
        let lines = await PageParser.read(page, day: page.day ?? session.today, session: session)
        // Nothing is filed until she's seen it: everything Mira read, to edit, then "Add to Mira".
        // Always, not a setting (call-out 14, Dec 18).
        guard !lines.isEmpty else {
            _ = session.commands.markRead(page)
            session.changed()
            session.toasts.show(message: "Nothing new to read on this page")
            return
        }
        review = ReviewBatch(page: page, lines: lines,
                             context: PageParser.parseContext(day: page.day ?? session.today, session: session))
    }

    private func finishParse(_ summary: FileSummary, _ undo: Undo) {
        lastParse = undo
        session.changed()
        parsedTick += 1
        let c = ParseChip(text: summary.label)
        withAnimation(MiraTheme.Motion.spring) { chip = c }
        Task {
            try? await Task.sleep(for: .seconds(5.2))
            if chip == c { withAnimation(MiraTheme.Motion.ease) { chip = nil } }
        }
    }

    private func undoParse() {
        guard let lastParse else { return }
        try? lastParse.revert()
        self.lastParse = nil
        session.changed()
        session.toasts.show(message: "Parse undone")
        withAnimation(MiraTheme.Motion.ease) { chip = nil }
    }

    private func undoInk() {
        #if canImport(PencilKit) && os(iOS)
        canvas.undoManager?.undo()
        #endif
        readUndo()
    }

    private func redoInk() {
        #if canImport(PencilKit) && os(iOS)
        canvas.undoManager?.redo()
        #endif
        readUndo()
    }

    private func readUndo() {
        #if canImport(PencilKit) && os(iOS)
        let u = canvas.undoManager
        if canUndo != (u?.canUndo ?? false) { canUndo = u?.canUndo ?? false }
        if canRedo != (u?.canRedo ?? false) { canRedo = u?.canRedo ?? false }
        #endif
    }

    /// "THU DEC 17 · 1:48 PM"
    static func stamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "EEE MMM d"
        let t = date.formatted(date: .omitted, time: .shortened)
        return (f.string(from: date) + " · " + t).uppercased()
    }
}

// MARK: - Layout

extension NotebookView {
    /// The prototype's sizes per device: line height, gutter and margin (`--lh`, `--gl`, `--mw`).
    enum Layout: Equatable {
        case padL, padP, phone, mac

        var lineHeight: CGFloat {
            switch self {
            case .padL, .mac: return 54
            case .padP: return 52
            case .phone: return 44
            }
        }
        var gutter: CGFloat {
            switch self {
            case .padL, .mac: return 74
            case .padP: return 58
            case .phone: return 16
            }
        }
        var marginWidth: CGFloat {
            switch self {
            case .padL: return 250
            case .padP: return 180
            case .mac: return 270
            case .phone: return 0
            }
        }
        var sheetInset: CGFloat {
            switch self {
            case .padL: return 24
            case .padP: return 22
            case .phone: return 16
            case .mac: return 36
            }
        }
    }
}

// MARK: - Reading ink

#if canImport(PencilKit) && os(iOS)
/// Turns ink into lines of text. Each written line is cut out on its own and drawn on solid white
/// at a size Vision reads well, so one messy line can't spoil its neighbours.
@MainActor
enum InkReader {
    /// Ink between two ruled lines, measured in page points.
    struct Row {
        var rect: CGRect
        var strokes: [PKStroke]
    }

    /// Measured with the ink bench (-MiraInkBench, 45 written lines, neat to small and messy):
    /// rows about 130 px tall, choosing among Vision's top five guesses the one with the most
    /// planner and personal words, read 37 of 45 lines exactly; the old whole-page reading, 24.
    struct Tuning {
        var rowHeightPx: CGFloat = 130
        var pad: CGFloat = 16
        var options = TextRecognizer.ReadOptions(candidates: 5)
    }

    static func lines(in drawing: PKDrawing, customWords: [String], tuning: Tuning = Tuning()) async -> [(text: String, bounds: LineBounds?, legibility: Double)] {
        var out: [(String, LineBounds?, Double)] = []
        for row in rows(of: drawing) {
            let pad = tuning.pad
            let rect = row.rect.insetBy(dx: -pad, dy: -pad)
            // Scale so the written line is about this many pixels tall, where Vision reads handwriting best.
            let scale = min(5, max(1, tuning.rowHeightPx / max(row.rect.height, 1)))
            guard let cg = render(PKDrawing(strokes: row.strokes), in: rect, scale: scale),
                  let read = try? await TextRecognizer.lines(in: cg, customWords: customWords, options: tuning.options) else { continue }
            for r in read where !r.text.trimmingCharacters(in: .whitespaces).isEmpty {
                // Back into page points.
                let b = LineBounds(x: rect.minX + r.bounds.x / scale, y: rect.minY + r.bounds.y / scale,
                                   width: r.bounds.width / scale, height: r.bounds.height / scale)
                out.append((r.text, b, r.confidence))
            }
        }
        return out
    }

    /// Groups strokes into written lines by how much they overlap up and down. Small marks
    /// (dots, crossbars, apostrophes) join the line they sit nearest.
    static func rows(of drawing: PKDrawing) -> [Row] {
        // Highlighter is colour behind words, not writing: leave it out of the reading.
        let strokes = drawing.strokes
            .filter { $0.ink.inkType != .marker }
            .sorted { $0.renderBounds.midY < $1.renderBounds.midY }
        var rows: [Row] = []
        for stroke in strokes {
            let b = stroke.renderBounds
            if let i = rows.firstIndex(where: { row in
                let overlap = min(row.rect.maxY, b.maxY) - max(row.rect.minY, b.minY)
                return overlap > min(b.height, row.rect.height) * 0.4 || (b.height < 12 && abs(row.rect.midY - b.midY) < 30)
            }) {
                rows[i].rect = rows[i].rect.union(b)
                rows[i].strokes.append(stroke)
            } else {
                rows.append(Row(rect: b, strokes: [stroke]))
            }
        }
        return rows.sorted { $0.rect.minY < $1.rect.minY }
    }

    /// The ink on solid white, drawn as in light mode, so no part of it is transparent.
    static func render(_ drawing: PKDrawing, in rect: CGRect, scale: CGFloat) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        var ink = UIImage()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            ink = drawing.image(from: rect, scale: scale)
        }
        let image = UIGraphicsImageRenderer(size: rect.size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: rect.size))
            ink.draw(in: CGRect(origin: .zero, size: rect.size))
        }
        return image.cgImage
    }
}
#endif

// MARK: - Parse

/// Resumes a continuation with whichever answer comes first, and ignores the rest.
final class ResumeOnce<T: Sendable>: @unchecked Sendable {
    private var continuation: CheckedContinuation<T, Never>?
    private let lock = NSLock()
    init(_ c: CheckedContinuation<T, Never>) { continuation = c }
    func resume(_ value: T) {
        lock.lock()
        let c = continuation
        continuation = nil
        lock.unlock()
        c?.resume(returning: value)
    }
}

/// Reads a page (text lines and ink) and files each line, with one Undo for the lot.
@MainActor
enum PageParser {
    static func parse(_ page: Page, day: LocalDay, session: MiraSession) async -> (FileSummary, Undo) {
        let lines = await read(page, day: day, session: session)
        return session.commands.file(lines, on: page, gate: ParsePipeline().gate)
    }

    /// Reads the page's typed lines and ink, and Mira's guess for each, without filing anything.
    static func read(_ page: Page, day: LocalDay, session: MiraSession) async -> [LineToFile] {
        var lines: [(text: String, bounds: LineBounds?, legibility: Double)] = page.typedLines.map { ($0, nil, 1) }
        #if canImport(PencilKit) && os(iOS)
        if let data = page.drawing, let drawing = try? PKDrawing(data: data), !drawing.strokes.isEmpty {
            lines += await InkReader.lines(in: drawing, customWords: customWords(session))
        }
        #endif

        // Lines already filed from this page are skipped: leave them out before reading, so Parse
        // only spends time (and the on-device model) on what's new.
        let filed = Set(page.shownLines.map { $0.text.lowercased() })
        lines = lines.filter { !filed.contains($0.text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) }
        // And ink sitting where a filed line was read, so a line edited in the review (or read
        // differently this time) isn't offered twice.
        let filedAt = page.shownLines.compactMap(\.bounds)
        lines = lines.filter { l in
            guard let b = l.bounds else { return true }
            return !filedAt.contains { f in
                let overlap = min(f.y + f.height, b.y + b.height) - max(f.y, b.y)
                return overlap > min(f.height, b.height) * 0.6 && b.x + b.width / 2 > f.x && b.x + b.width / 2 < f.x + f.width
            }
        }

        // One thought written over two lines is one item: put the lines back together by meaning.
        lines = await grouped(lines, cloud: session.cloud)

        let context = parseContext(day: day, session: session)
        // Her Claude key when it's on (Settings › AI), else the on-device model, else the rules.
        let pipeline = ParsePipeline(refiner: session.refiner)
        // Rules first; the lines they're unsure of go to the on-device model all at once, each
        // time-boxed, so a page reads in seconds whatever its length.
        var parsedLines = lines.map { RuleParser.parse($0.text, context: context) }
        if pipeline.refiner.isAvailable {
            let refiner = pipeline.refiner
            await withTaskGroup(of: (Int, ParsedLine).self) { group in
                for (i, p) in parsedLines.enumerated() where p.needsModel {
                    group.addTask { (i, await refined(p, by: refiner, context: context, timeBox: pipeline.timeBox)) }
                }
                for await (i, p) in group { parsedLines[i] = p }
            }
            // The date a line implies but the rules missed.
            parsedLines = await pipeline.fillDates(parsedLines, context: context, timeBox: pipeline.timeBox)
        }
        let toFile = zip(lines, parsedLines).map { line, parsed in
            LineToFile(parsed: parsed, bounds: line.bounds, legibility: line.legibility)
        }
        return toFile.filter { !filed.contains($0.parsed.source.lowercased()) }
    }

    static func grouped(_ lines: [(text: String, bounds: LineBounds?, legibility: Double)],
                        cloud: (any CloudHelper)? = nil) async -> [(text: String, bounds: LineBounds?, legibility: Double)] {
        var judge: (@Sendable (String, String) async -> Bool)?
        var onDevice: (@Sendable (String, String) async -> Bool)?
        #if canImport(FoundationModels)
        if #available(iOS 26, macOS 26, *), OnDeviceJoinJudge.isAvailable {
            onDevice = { a, b in
                // Time-boxed like the refiner: no answer in 3 seconds means they stay apart.
                await withCheckedContinuation { (done: CheckedContinuation<Bool, Never>) in
                    let once = ResumeOnce(done)
                    Task { once.resume(await OnDeviceJoinJudge.sameThought(a, b)) }
                    Task { try? await Task.sleep(for: .seconds(3)); once.resume(false) }
                }
            }
        }
        #endif
        judge = onDevice
        // Her Claude key when it's on; any problem asks the device instead.
        if let cloud {
            let device = onDevice
            judge = { a, b in
                let answer: Bool? = await withCheckedContinuation { (done: CheckedContinuation<Bool?, Never>) in
                    let once = ResumeOnce(done)
                    Task { once.resume(await cloud.sameThought(a, b)) }
                    Task { try? await Task.sleep(for: .seconds(20)); once.resume(nil) }
                }
                if let answer { return answer }
                return await device?(a, b) ?? false
            }
        }
        let out = await LineGrouper.group(lines.map { LineGrouper.Line(text: $0.text, bounds: $0.bounds, legibility: $0.legibility) },
                                          lineHeight: 52, judge: judge)
        return out.map { ($0.text, $0.bounds, $0.legibility) }
    }

    /// The user's own names, projects and habits, so handwriting reads as their words.
    static func customWords(_ session: MiraSession) -> [String] {
        let q = session.queries
        let people = (try? session.commands.context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil })))?.map(\.name) ?? []
        return people + q.projects().map(\.title) + q.habits().map(\.title)
    }

    /// The model's reading of one line, or the rules' own if it takes longer than a few seconds,
    /// so Parse never hangs on a slow model (an unsure rules guess goes to Inbox, as always).
    private static func refined(_ line: ParsedLine, by refiner: any LineRefiner, context: ParseContext,
                                timeBox: Duration = .seconds(3)) async -> ParsedLine {
        // Not a task group: a group waits for every child, and the model doesn't stop when cancelled.
        await withCheckedContinuation { (done: CheckedContinuation<ParsedLine, Never>) in
            let once = ResumeOnce(done)
            Task { once.resume(await refiner.refine(line, context: context)) }
            Task { try? await Task.sleep(for: timeBox); once.resume(line) }
        }
    }

    static func parseContext(day: LocalDay, session: MiraSession) -> ParseContext {
        let q = session.queries
        let people = (try? session.commands.context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.deletedAt == nil })))?.map(\.name) ?? []
        return ParseContext(pageDay: day, people: people, projects: q.projects().map(\.title), habits: q.habits().map(\.title))
    }
}

// MARK: - Ink

/// The pen in hand: tool, colour and size (`V.tool`, `V.color`, `V.size`).
///
/// Every writing tool sits behind one Pen button (astrid, Dec 18): Fountain, Brush, Pencil and
/// Ballpoint are picked in one row of its pop-over. Sizes are in points, like GoodNotes, and
/// each tool keeps its own size and its own three presets. It's remembered between launches.
struct InkState: Equatable, Codable {
    enum Tool: String, CaseIterable, Codable {
        case pen, highlighter, eraser, lasso, text
        var label: String {
            switch self {
            case .pen: return "Pen"
            case .highlighter: return "Highlighter"
            case .eraser: return "Eraser"
            case .lasso: return "Lasso"
            case .text: return "Text"
            }
        }
        var icon: MiraIcon {
            switch self {
            case .pen: return .fountain
            case .highlighter: return .highlighter
            case .eraser: return .eraser
            case .lasso: return .lasso
            case .text: return .text
            }
        }
    }

    /// The writing tools, all in the Pen's pop-over.
    enum Nib: String, CaseIterable, Codable {
        case fountain, brush, pencil, ballpoint
        var label: String {
            switch self {
            case .fountain: return "Fountain pen"
            case .brush: return "Brush"
            case .pencil: return "Pencil"
            case .ballpoint: return "Ballpoint"
            }
        }
        var short: String { self == .fountain ? "Fountain" : label }
        var icon: MiraIcon {
            switch self {
            case .fountain: return .fountain
            case .brush: return .brush
            case .pencil: return .pencil
            case .ballpoint: return .ballpoint
            }
        }
    }

    static let pens = ["#2E3A5A", "#1F1B18", "#B5452F", "#2F6B4F", "#8A4B22", "#6A4FA0", "#2B6F9E", "#7A7068"]
    static let hilites = ["#F2CF55", "#9BD3A4", "#F2A6BE", "#9CC4EE"]

    var tool: Tool = .pen
    var nib: Nib = .fountain
    var color = "#2E3A5A"
    var hilite = "#F2CF55"
    var customInks: [String] = []
    /// Width in points for each writing tool, the highlighter and the eraser.
    var widths: [String: Double] = [:]
    /// Three sizes for each, kept with a long press.
    var presets: [String: [Double]] = [:]

    var current: String { tool == .highlighter ? hilite : color }
    var isPen: Bool { tool != .eraser && tool != .lasso }
    var writes: Bool { tool == .pen || tool == .text }

    /// What the size belongs to: the nib in hand, the highlighter or the eraser.
    var sizeKey: String {
        switch tool {
        case .pen, .text, .lasso: return nib.rawValue
        case .highlighter: return "highlighter"
        case .eraser: return "eraser"
        }
    }
    var hasSize: Bool { tool == .pen || tool == .highlighter || tool == .eraser }

    /// Sizes that suit each tool, in points.
    static func range(_ key: String) -> ClosedRange<Double> {
        switch key {
        case "brush": return 2...24
        case "highlighter": return 6...40
        case "eraser": return 4...60
        default: return 0.5...12
        }
    }
    static func defaults(_ key: String) -> [Double] {
        switch key {
        case "fountain": return [2, 3.5, 6]
        case "brush": return [5, 9, 15]
        case "pencil": return [1.5, 2.5, 4]
        case "ballpoint": return [1, 2, 3.5]
        case "highlighter": return [10, 16, 26]
        default: return [8, 16, 32]
        }
    }

    var width: Double {
        get { widths[sizeKey] ?? Self.defaults(sizeKey)[1] }
        set { let r = Self.range(sizeKey); widths[sizeKey] = min(max(newValue, r.lowerBound), r.upperBound) }
    }
    var sizePresets: [Double] {
        get { presets[sizeKey] ?? Self.defaults(sizeKey) }
        set { presets[sizeKey] = newValue }
    }

    /// Three quick inks beside the tools: the current one first.
    var quick: [String] {
        if tool == .highlighter { return Array(Self.hilites.prefix(3)) }
        return Array(([color] + ["#2E3A5A", "#1F1B18", "#B5452F"].filter { $0 != color }).prefix(3))
    }

    // MARK: Remembered between launches

    static let key = "mira.ink"

    static func load(_ defaults: UserDefaults = .standard) -> InkState {
        guard let d = defaults.data(forKey: key), let s = try? JSONDecoder().decode(InkState.self, from: d) else { return InkState() }
        return s
    }

    func save(_ defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }
}

#if canImport(PencilKit) && os(iOS)
extension InkState {
    /// The PencilKit tool for what's in hand; `zoom` scales it for the zoom box.
    func pkTool(zoom: CGFloat = 1) -> PKTool {
        let w = CGFloat(width) * zoom
        switch tool {
        case .pen, .text:
            let c = UIColor(Color(miraHex: color))
            switch nib {
            case .fountain: return PKInkingTool(.fountainPen, color: c, width: w)
            case .brush: return PKInkingTool(.watercolor, color: c, width: w)
            case .pencil: return PKInkingTool(.pencil, color: c, width: w)
            case .ballpoint: return PKInkingTool(.monoline, color: c, width: w)
            }
        case .highlighter: return PKInkingTool(.marker, color: UIColor(Color(miraHex: hilite)).withAlphaComponent(0.55), width: w)
        case .eraser: return PKEraserTool(.vector, width: w)
        case .lasso: return PKLassoTool()
        }
    }
}
#endif

/// The amber hand-drawn underline under a page's heading.
struct HeadUnderline: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY + 1))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.midY - 1),
                   control1: CGPoint(x: r.minX + r.width * 0.35, y: r.minY),
                   control2: CGPoint(x: r.minX + r.width * 0.65, y: r.maxY))
        return p
    }
}

/// The binder holes down the left edge.
struct Holes: View {
    var body: some View {
        GeometryReader { g in
            let n = 5
            let top: CGFloat = 40, span = max(0, g.size.height - 80)
            ForEach(0..<n, id: \.self) { i in
                Circle()
                    .fill(MiraTheme.paper)
                    .overlay(Circle().stroke(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.15), lineWidth: 1).blur(radius: 0.6).offset(y: 0.5).clipShape(Circle()))
                    .frame(width: 14, height: 14)
                    .position(x: 7, y: top + span * (CGFloat(i) + 0.5) / CGFloat(n))
            }
        }
        .frame(width: 14)
    }
}

/// Dotted, grid or blank paper behind the rows. Lined paper rules each row itself.
struct PaperPattern: View {
    let paper: String
    let lineHeight: CGFloat
    var body: some View {
        Canvas { ctx, size in
            let step = lineHeight / 2
            switch paper {
            case "dotted", "dot":
                var y: CGFloat = 10
                while y < size.height {
                    var x: CGFloat = step / 2
                    while x < size.width {
                        ctx.fill(Path(ellipseIn: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2)), with: .color(Color(miraHex: "#D3C8B7")))
                        x += step
                    }
                    y += step
                }
            case "grid":
                var y: CGFloat = 10
                while y < size.height {
                    ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(Color(miraHex: "#EFE7DA")))
                    y += step
                }
                var x: CGFloat = 0
                while x < size.width {
                    ctx.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)), with: .color(Color(miraHex: "#EFE7DA")))
                    x += step
                }
            default: break
            }
        }
        .allowsHitTesting(false)
    }
}

/// A margin note for a handwritten line: where it went, then Mira's note.
struct MarginNote: View {
    let text: String
    let inbox: Bool
    var body: some View {
        Text(text)
            .font(MiraTheme.Fonts.hand(inbox ? 18 : 17).weight(inbox ? .semibold : .medium))
            .foregroundStyle(inbox ? MiraTheme.accent : MiraTheme.accentInk)
            .lineSpacing(-3)
            .fixedSize(horizontal: false, vertical: true)
            .writeIn()
    }
}

/// "Filed 6 · 1 in Inbox  Undo", over the page after Parse.
struct FiledChip: View {
    let text: String
    let undo: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            OrbDot(size: 11)
            Text(text)
            Rectangle().fill(MiraTheme.accentInk.opacity(0.25)).frame(width: 1, height: 14)
            Button("Undo", action: undo)
                .font(Font.custom("Inter", size: 12.5, relativeTo: .caption).weight(.semibold))
                .foregroundStyle(MiraTheme.accent)
                .buttonStyle(.plain)
        }
        .font(Font.custom("Inter", size: 13, relativeTo: .callout).weight(.semibold))
        .foregroundStyle(MiraTheme.accentInk)
        .padding(.leading, 12)
        .padding(.trailing, 16)
        .frame(height: 32)
        .background(MiraTheme.accentSoft, in: Capsule())
        .overlay(Capsule().strokeBorder(Color(miraHex: "#F1E2C4")))
        .shadow(color: MiraTheme.accent.opacity(0.35), radius: 10, y: 8)
        // "Filed 5 · 2 in Inbox", then Undo as its own button.
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Undo", undo)
    }
}

/// Tap a mark: what Mira made of the line, and how to change it.
struct MarkPopover: View {
    let line: CaptureLine
    let close: () -> Void
    let open: () -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let entry = line.entry
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text(line.text).font(MiraTheme.Fonts.hand(22)).foregroundStyle(Color.miraNavy).lineLimit(1)
                Spacer(minLength: 4)
                Button(action: close) {
                    LineIcon(.close, size: 14).foregroundStyle(MiraTheme.sub)
                        .frame(width: 26, height: 26).background(MiraTheme.paper2, in: Circle())
                }
                .buttonStyle(PressScale())
                .accessibilityLabel("Close")
            }
            if let entry {
                popRow("As") {
                    ForEach([(EntryKind.task, "Task"), (.event, "Event"), (.note, "Note")], id: \.1) { k, label in
                        ChipButton(label, isOn: entry.kind == k && entry.state != .inbox) {
                            try? session.perform { try $0.refile(line, as: k) }
                        }
                    }
                }
                if entry.kind != .note {
                    popRow("When") {
                        // Anytime or a date, no Today/Tomorrow chips (Dec 19).
                        DayPicker(day: Binding(get: { entry.isAnytime ? nil : entry.day }, set: { d in
                            session.perform { $0.move(entry, to: d.map { .day($0) } ?? .anytime) }
                        }), today: session.today, noneLabel: "Anytime", weekStart: session.weekStart)
                    }
                }
                // Every open project, in a dropdown (it showed the first 4 as chips, Dec 19).
                let projects = session.queries.projects().filter { $0.status != .done }
                if !projects.isEmpty {
                    popRow("Project") {
                        MiraDropdown("Pick a project", options: projects.map { .init(id: $0.id.uuidString, label: $0.title) },
                                     selection: Binding(get: { entry.project?.id.uuidString }, set: { id in
                                         try? session.perform { c in
                                             var d = EntryDraft(entry)
                                             d.project = projects.first { $0.id.uuidString == id }
                                             return try c.save(entry, draft: d)
                                         }
                                     }), noneLabel: "No project")
                            .frame(minWidth: 200)
                    }
                }
            }
            HStack(spacing: 8) {
                if entry != nil {
                    Button("Open", action: open).buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                }
                Button {
                    session.perform { $0.unfile(line) }
                    close()
                } label: {
                    HStack(spacing: 5) { LineIcon(.undo, size: 13); Text("Undo") }
                }
                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                if let entry, entry.kind != .note {
                    Button("Not a task") {
                        if let u = try? session.commands.refile(line, as: .note) {
                            session.show(Undo("Kept as a note", revert: u.revert))
                        }
                        close()
                    }
                        .buttonStyle(MiraButtonStyle(kind: .link, small: true))
                }
            }
        }
        .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
        .frame(width: 400)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.3), radius: 24, y: 16)
    }

    private func popRow<C: View>(_ label: String, @ViewBuilder chips: () -> C) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Text(label.uppercased())
                .font(Font.custom("Inter", size: 10.5, relativeTo: .caption2).weight(.bold))
                .tracking(1.4).foregroundStyle(MiraTheme.faint)
                .frame(width: 58, alignment: .leading)
            FlowLayout(spacing: 6) { chips() }
        }
    }
}

// MARK: - Toolbar

/// The notebook's bar (`.nbt`): the page and its number, the pen case on iPad, undo, marks,
/// Parse and More. On iPhone and Mac a lighter bar: type a line, marks, Parse, More.
struct NotebookBar: View {
    let layout: NotebookView.Layout
    let page: Page?
    let pageNumber: Int?
    let today: LocalDay
    let hasPrev: Bool
    let hasNext: Bool
    @Binding var ink: InkState
    @Binding var toolPop: Bool
    @Binding var showMarks: Bool
    let parsing: Bool
    let parsedTick: Int
    let flip: (Int) -> Void
    let allPages: () -> Void
    let undo: () -> Void
    let redo: () -> Void
    var canUndo = true
    var canRedo = true
    let type: () -> Void
    let parse: () -> Void
    let more: () -> Void
    var speak: () -> Void = {}
    var zoomBox: () -> Void = {}
    var zoomBoxOn = false
    @Environment(MiraSession.self) private var session

    /// Left-handed: the bar mirrors, so undo, Read and More sit by the left hand that holds the
    /// Pencil, and the page's name goes to the right (Settings › Notebook, or the welcome).
    private var leftHanded: Bool { Device.isPad && session.preferences.handedness == .left }

    var body: some View {
        HStack(spacing: layout == .padL || layout == .mac ? 10 : 4) {
            if leftHanded {
                controls
                Spacer(minLength: 0)
                tools
                Spacer(minLength: 0)
                pageTitle
            } else {
                pageTitle
                if Device.isPad {
                    Spacer(minLength: 0)
                    tools
                    Spacer(minLength: 0)
                    controls
                } else {
                    Spacer(minLength: 0)
                    HStack(spacing: 2) {
                        barButton(.type, label: "Type a line", size: 19, action: type)
                        if layout == .phone { barButton(.mic, label: "Speak a line", size: 19, action: speak) }
                        if layout == .mac { marksButton }
                        parseButton
                        barButton(.dots, label: "More", size: 20, action: more)
                    }
                }
            }
        }
        .padding(.horizontal, layout == .padP || layout == .phone ? 10 : 18)
        .frame(height: 46)
        .background(MiraTheme.paper.opacity(0.94))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.08)).frame(height: 1)
        }
        .zIndex(2)
    }

    /// The iPad's zoom box, undo, redo, marks, Read and More.
    private var controls: some View {
                HStack(spacing: 2) {
                    Button(action: zoomBox) {
                        LineIcon(.zoom, size: 19)
                            .foregroundStyle(zoomBoxOn ? MiraTheme.accentInk : Color(miraHex: "#5A5148"))
                            .frame(width: 36, height: 36)
                            .background(zoomBoxOn ? MiraTheme.accentSoft : .clear, in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(zoomBoxOn ? "Close the zoom box" : "Zoom box")
                    barButton(.undo, label: "Undo", size: 19, action: undo).disabled(!canUndo).opacity(canUndo ? 1 : 0.3)
                    barButton(.redo, label: "Redo", size: 19, action: redo).disabled(!canRedo).opacity(canRedo ? 1 : 0.3)
                    divider
                    if layout != .padP { marksButton }
                    parseButton
                    barButton(.dots, label: "More", size: 20, action: more)
                }
    }

    private var pageTitle: some View {
        HStack(spacing: 0) {
            Button { flip(-1) } label: {
                LineIcon(.chevL, size: 16).foregroundStyle(MiraTheme.faint).frame(width: 26, height: 30).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!hasPrev)
            .opacity(hasPrev ? 1 : 0.28)
            .accessibilityLabel("Previous page")
            Button(action: allPages) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(MiraTheme.Fonts.serifItalic(layout == .phone ? 16 : 17))
                        .foregroundStyle(MiraTheme.ink)
                        .lineLimit(1)
                        .fixedSize()
                    Text(pageNumber.map { "page \($0)" } ?? "new page")
                        .font(Font.custom("Inter", size: 10.5, relativeTo: .caption2).weight(.medium))
                        .foregroundStyle(MiraTheme.faint)
                }
                .padding(.horizontal, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title), \(pageNumber.map { "page \($0)" } ?? "new page"). All pages")
            Button { flip(1) } label: {
                LineIcon(.chevR, size: 16).foregroundStyle(MiraTheme.faint).frame(width: 26, height: 30).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!hasNext)
            .opacity(hasNext ? 1 : 0.28)
            .accessibilityLabel("Next page")
        }
    }

    private var title: String {
        let day = page?.day ?? today
        let date = day.date()
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = layout == .phone ? "MMM d" : "EEE, MMM d"
        return f.string(from: date)
    }

    private var tools: some View {
        HStack(spacing: 1) {
            ForEach(InkState.Tool.allCases, id: \.self) { t in
                let on = ink.tool == t
                Button {
                    // Tapping the tool in hand opens its pop-over (lasso has none); tapping
                    // another picks it up straight away, the pen with its last nib.
                    if on && t != .lasso {
                        withAnimation(MiraTheme.Motion.ease) { toolPop.toggle() }
                    } else {
                        ink.tool = t
                        toolPop = false
                    }
                } label: {
                    LineIcon(t == .pen ? ink.nib.icon : t.icon, size: 18)
                        .foregroundStyle(on ? MiraTheme.accentInk : Color(miraHex: "#5A5148"))
                        .overlay(alignment: .bottomTrailing) {
                            // The pen shows the colour it writes in.
                            if t == .pen { Circle().fill(Color(miraHex: ink.color)).frame(width: 7, height: 7).offset(x: 4, y: 3) }
                        }
                        .frame(width: layout == .padP ? 33 : 36, height: 36)
                        .background(on ? MiraTheme.accentSoft : .clear, in: RoundedRectangle(cornerRadius: 10))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(t == .pen ? ink.nib.label : t.label)
                .accessibilityHint(on && t != .lasso ? "Tap again for pens, colours and size" : "")
                .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
            }
            if ink.isPen && ink.tool != .text {
                divider
                ForEach(ink.quick, id: \.self) { c in
                    InkDot(color: c, isOn: ink.current == c) {
                        if ink.tool == .highlighter { ink.hilite = c } else { ink.color = c }
                    }
                }
            }
            if ink.hasSize && layout != .padP {
                Rectangle().fill(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.12)).frame(width: 1, height: 14).padding(.horizontal, 4)
                SizePresets(ink: $ink)
            }
        }
        .sensoryFeedback(.selection, trigger: ink.tool)
        .sensoryFeedback(.selection, trigger: ink.nib)
        // The pen's pop-over hangs under the tools, as in the prototype (`.nbt-c .nbt-pop`).
        .overlay(alignment: .topLeading) {
            if toolPop && Device.isPad {
                ToolPopover(ink: $ink)
                    .offset(x: CGFloat(InkState.Tool.allCases.firstIndex(of: ink.tool) ?? 0) * 34, y: 44)
                    .transition(.offset(y: -6).combined(with: .opacity))
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.12)).frame(width: 1, height: 20).padding(.horizontal, 8)
    }

    private var marksButton: some View {
        Button { showMarks.toggle() } label: {
            LineIcon(.marks, size: 19)
                .foregroundStyle(showMarks ? Color(miraHex: "#5A5148") : MiraTheme.accentInk)
                .overlay {
                    if !showMarks { Rectangle().frame(height: 1.5).rotationEffect(.degrees(-40)).padding(.horizontal, -1) }
                }
                .frame(width: 36, height: 36)
                .background(showMarks ? .clear : MiraTheme.accentSoft, in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(showMarks ? "Hide Mira's marks" : "Show Mira's marks")
    }

    private var parseButton: some View {
        let un = page?.hasUnparsedChanges ?? false
        return Button(action: parse) {
            HStack(spacing: 7) {
                if parsing {
                    ProgressView().controlSize(.mini)
                } else if un {
                    Circle().fill(MiraTheme.accent2).frame(width: 8, height: 8)
                } else {
                    LineIcon(.check, size: 13)
                }
                Text(parsing ? "Parsing" : un ? "Parse" : "Parsed")
            }
            .font(Font.custom("Inter", size: 13, relativeTo: .callout).weight(un ? .semibold : .medium))
            .foregroundStyle(un ? MiraTheme.ink : MiraTheme.faint)
            .padding(.horizontal, un ? 12 : 8)
            .frame(height: 30)
            .background(un ? MiraTheme.card : .clear, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay {
                if un { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.12)) }
            }
            .padding(.horizontal, 4)
        }
        .buttonStyle(PressScale())
        .disabled(!un || parsing)
        .accessibilityLabel(un ? "Parse" : "Parsed")
        .accessibilityHint(un ? "Parse what is new" : "Nothing new to parse")
    }

    private func barButton(_ icon: MiraIcon, label: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LineIcon(icon, size: size)
                .foregroundStyle(Color(miraHex: "#5A5148"))
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct InkDot: View {
    let color: String
    let isOn: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Circle().fill(Color(miraHex: color))
                .overlay(Circle().strokeBorder(.black.opacity(0.08)))
                .frame(width: 18, height: 18)
                .padding(isOn ? 3.5 : 0)
                .overlay { if isOn { Circle().strokeBorder(Color(miraHex: color), lineWidth: 1.5) } }
                .frame(width: 26, height: 26)
                .contentShape(Circle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel("Colour")
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
    }
}

/// Three saved sizes for the tool in hand. Tap one to use it; hold one to keep the size
/// you're writing with there instead, as in GoodNotes.
struct SizePresets: View {
    @Binding var ink: InkState
    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(ink.sizePresets.enumerated()), id: \.offset) { i, w in
                let on = abs(ink.width - w) < 0.05
                let r = InkState.range(ink.sizeKey)
                let dot = 3 + 11 * CGFloat((w - r.lowerBound) / (r.upperBound - r.lowerBound))
                Circle().fill(Color(miraHex: "#5A5148")).opacity(on ? 1 : 0.35)
                    .frame(width: dot, height: dot)
                    .frame(width: 26, height: 26)
                    .background(on ? Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.06) : .clear, in: Circle())
                    .contentShape(Circle())
                    .onTapGesture { ink.width = w }
                    .onLongPressGesture(minimumDuration: 0.45) {
                        var p = ink.sizePresets
                        p[i] = ink.width
                        ink.sizePresets = p
                    }
                    .accessibilityElement()
                    .accessibilityLabel("Size \(i + 1), \(Self.points(w))")
                    .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                    .accessibilityAction { ink.width = w }
                    .accessibilityAction(named: "Keep the current size here") {
                        var p = ink.sizePresets
                        p[i] = ink.width
                        ink.sizePresets = p
                    }
            }
        }
        .sensoryFeedback(.selection, trigger: ink.sizePresets)
    }

    static func points(_ w: Double) -> String {
        w < 10 ? String(format: "%.1f pt", w) : "\(Int(w.rounded())) pt"
    }
}

/// Tap the current pen again: every ink, a custom colour (a wheel with hex), size and a stroke
/// preview; for the text tool, the font. Sized to its content, so there's no empty space.
struct ToolPopover: View {
    @Binding var ink: InkState
    @Environment(MiraSession.self) private var session
    @State private var picking = false
    @State private var custom: UInt32 = 0x2B6F9E

    var body: some View {
        let hl = ink.tool == .highlighter
        let colours = hl ? InkState.hilites : InkState.pens + ink.customInks
        VStack(alignment: .leading, spacing: 12) {
            if ink.tool == .pen {
                // Every writing tool in one row, one tap each (astrid, Dec 18).
                HStack(spacing: 4) {
                    ForEach(InkState.Nib.allCases, id: \.self) { n in
                        kind(n.short, icon: n.icon, on: ink.nib == n) { ink.nib = n }
                            .accessibilityLabel(n.label)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 10)
                .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
            }
            // The prototype's `.nbt-pc`: eight to a row, the custom colour after them.
            if ink.tool != .eraser {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(18), spacing: 8), count: 8), alignment: .leading, spacing: 10) {
                ForEach(colours, id: \.self) { c in
                    InkDot(color: c, isOn: ink.current == c) {
                        if hl { ink.hilite = c } else { ink.color = c }
                    }
                    .frame(width: 18, height: 18)
                }
                if !hl {
                    Button { withAnimation(MiraTheme.Motion.ease) { picking.toggle() } } label: {
                        ZStack {
                            Circle().fill(MiraTheme.chip)
                            LineIcon(.plus, size: 10).foregroundStyle(MiraTheme.sub)
                        }
                        .frame(width: 18, height: 18)
                        .overlay(Circle().strokeBorder(picking ? MiraTheme.ink : .clear, lineWidth: 1.5).padding(-3))
                    }
                    .buttonStyle(PressScale())
                    .accessibilityLabel("Custom colour")
                }
            }
            .fixedSize()
            }
            if picking && !hl {
                VStack(alignment: .leading, spacing: 10) {
                    ColorWheelPicker(hex: $custom, diameter: 150)
                    HStack {
                        Spacer()
                        Button("Add this ink") {
                            let c = "#" + ColorWheelPicker.string(custom)
                            ink.customInks = Array((ink.customInks.filter { $0 != c } + [c]).suffix(6))
                            ink.color = c
                            withAnimation(MiraTheme.Motion.ease) { picking = false }
                        }
                        .buttonStyle(MiraButtonStyle(kind: .dark, small: true))
                    }
                }
                .frame(width: 320)
                .transition(.opacity)
            }
            if ink.tool == .text {
                HStack(spacing: 6) {
                    ForEach([("sans", "Sans"), ("serif", "Serif"), ("hand", "Hand")], id: \.0) { id, label in
                        let on = (session.preferences.typedFont ?? "sans") == id
                        Button { session.preferences.typedFont = id == "sans" ? nil : id } label: {
                            VStack(spacing: 2) {
                                Text("Aa").font(TypedFont.font(id, size: 20)).foregroundStyle(Color.miraNavy)
                                Text(label).font(MiraTheme.Fonts.inter(11)).foregroundStyle(on ? MiraTheme.ink : MiraTheme.sub)
                            }
                            .frame(width: 64, height: 54)
                            .background(on ? MiraTheme.accentSoft : MiraTheme.paper2, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(on ? MiraTheme.accent : .clear, lineWidth: 1.2))
                        }
                        .buttonStyle(PressScale())
                        .accessibilityLabel("\(label) font")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            } else if ink.hasSize {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Text("Size").font(MiraTheme.Fonts.inter(12).weight(.semibold)).foregroundStyle(MiraTheme.sub)
                        Slider(value: Binding(get: { ink.width }, set: { ink.width = ($0 * 10).rounded() / 10 }),
                               in: InkState.range(ink.sizeKey))
                            .tint(MiraTheme.accent)
                            .frame(width: 200)
                            .accessibilityLabel("Size")
                            .accessibilityValue(SizePresets.points(ink.width))
                        Text(SizePresets.points(ink.width))
                            .font(MiraTheme.Fonts.inter(12).monospacedDigit()).foregroundStyle(MiraTheme.ink)
                            .frame(width: 48, alignment: .trailing)
                    }
                    HStack(spacing: 8) {
                        SizePresets(ink: $ink)
                        if ink.tool == .eraser {
                            Circle().strokeBorder(MiraTheme.sub, lineWidth: 1)
                                .frame(width: min(ink.width, 40), height: min(ink.width, 40))
                                .frame(width: 120, height: 40)
                        } else {
                            StrokePreview()
                                .stroke(Color(miraHex: ink.current).opacity(hl ? 0.55 : 1),
                                        style: StrokeStyle(lineWidth: CGFloat(ink.width) * (ink.nib == .fountain && !hl ? 0.8 : 1), lineCap: .round))
                                .frame(width: 120, height: max(20, CGFloat(ink.width)))
                                .padding(.leading, 8)
                        }
                        Spacer(minLength: 0)
                    }
                    Text("Hold a size to keep the one you're using there.")
                        .font(MiraTheme.Fonts.inter(11)).foregroundStyle(MiraTheme.faint)
                }
            }
        }
        .padding(EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14))
        .fixedSize()
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.08)))
        .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.3), radius: 16, y: 12)
        .onAppear { custom = ColorWheelPicker.value(ink.color) ?? custom }
    }
}

extension ToolPopover {
    func kind(_ label: String, icon: MiraIcon, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) { LineIcon(icon, size: 18); Text(label) }
                .font(Font.custom("Inter", size: 12.5, relativeTo: .caption).weight(.medium))
                .foregroundStyle(on ? MiraTheme.accentInk : MiraTheme.sub)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(on ? MiraTheme.accentSoft : .clear, in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The text tool's fonts, from the theme.
enum TypedFont {
    static func font(_ id: String?, size: CGFloat) -> Font {
        switch id {
        case "serif": return MiraTheme.Fonts.serif(size)
        case "hand": return MiraTheme.Fonts.hand(size * 1.6)
        default: return Font.custom("Inter", size: size, relativeTo: .body)
        }
    }
}

/// A small preview of a paper: warm card with its lines, dots or grid and a margin rule.
struct PaperThumb: View {
    let paper: String
    var body: some View {
        ZStack(alignment: .topLeading) {
            MiraTheme.cardWarm
            Canvas { ctx, size in
                let step: CGFloat = 9
                let ink = Color(miraHex: "#D9CDBB")
                switch paper {
                case "lined":
                    var y: CGFloat = 14
                    while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.8)), with: .color(ink)); y += step }
                case "dotted", "dot":
                    var y: CGFloat = 8
                    while y < size.height {
                        var x: CGFloat = 5
                        while x < size.width { ctx.fill(Path(ellipseIn: CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6)), with: .color(ink)); x += step }
                        y += step
                    }
                case "grid":
                    var y: CGFloat = 4
                    while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.6)), with: .color(ink)); y += step }
                    var x: CGFloat = 4
                    while x < size.width { ctx.fill(Path(CGRect(x: x, y: 0, width: 0.6, height: size.height)), with: .color(ink)); x += step }
                default: break
                }
                ctx.fill(Path(CGRect(x: size.width - 14, y: 0, width: 0.8, height: size.height)), with: .color(MiraTheme.margin.opacity(0.8)))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct StrokePreview: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 120, sy = r.height / 20
        var p = Path()
        p.move(to: CGPoint(x: 4 * sx, y: 14 * sy))
        p.addCurve(to: CGPoint(x: 70 * sx, y: 9 * sy), control1: CGPoint(x: 30 * sx, y: 2 * sy), control2: CGPoint(x: 50 * sx, y: 18 * sy))
        p.addCurve(to: CGPoint(x: 116 * sx, y: 11 * sy), control1: CGPoint(x: 90 * sx, y: 0), control2: CGPoint(x: 105 * sx, y: 6 * sy))
        return p
    }
}

// MARK: - Sheets

/// The page's More sheet: written when, paper, a new page, marks, all pages, delete.
struct NotebookMoreSheet: View {
    let page: Page?
    @Binding var showMarks: Bool
    let newPage: () -> Void
    let allPages: () -> Void
    let delete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(MiraSession.self) private var session

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let page {
                Text("Written " + NotebookView.stamp(page.createdAt).capitalized)
                    .font(Font.custom("Inter", size: 12.5, relativeTo: .footnote))
                    .foregroundStyle(MiraTheme.sub)
                    .padding(.trailing, 40)
            }
            VStack(spacing: 0) {
                if let page {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Paper for this page").font(Font.custom("Inter", size: 12, relativeTo: .footnote).weight(.semibold))
                            .foregroundStyle(MiraTheme.sub)
                        HStack(spacing: 10) {
                            ForEach([("blank", "Blank"), ("lined", "Lined"), ("dotted", "Dotted"), ("grid", "Grid")], id: \.0) { id, label in
                                let on = page.paper == id || (id == "dotted" && page.paper == "dot")
                                Button { setPaper(id, on: page) } label: {
                                    VStack(spacing: 6) {
                                        PaperThumb(paper: id)
                                            .frame(width: 64, height: 84)
                                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(on ? MiraTheme.ink : MiraTheme.line, lineWidth: on ? 1.5 : 1))
                                        Text(label).font(MiraTheme.Fonts.inter(12).weight(on ? .semibold : .regular))
                                            .foregroundStyle(on ? MiraTheme.ink : MiraTheme.sub)
                                    }
                                }
                                .buttonStyle(PressScale())
                                .accessibilityLabel("\(label) paper")
                                .accessibilityAddTraits(on ? .isSelected : [])
                            }
                        }
                    }
                    .padding(.vertical, 12)
                    let isDefault = Preferences.Paper(pageID: page.paper) == session.preferences.paper
                    // Call-out 13: a button, not a switch that can't be turned off.
                    if isDefault {
                        Text("New pages use this paper").font(MiraTheme.Fonts.inter(12)).foregroundStyle(MiraTheme.faint)
                            .padding(.bottom, 12)
                    } else {
                        Button("Use for new pages") {
                            let was = session.preferences.paper
                            session.preferences.paper = Preferences.Paper(pageID: page.paper)
                            session.show(Undo("Default paper saved") { [session] in session.preferences.paper = was })
                        }
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                        .padding(.bottom, 12)
                    }
                    Rectangle().fill(MiraTheme.line).frame(height: 1)
                }
                Button { dismiss(); newPage() } label: { menuLabel(.plus, "New page") }.buttonStyle(.plain)
                menuRow(icon: .pencil, "Mira's marks") {
                    Toggle("", isOn: $showMarks).labelsHidden().tint(MiraTheme.accent)
                }
                menuRow(icon: nil, "Pages") {
                    MiraSegment([.init("scroll", "Scroll"), .init("flip", "Flip")],
                                selection: Binding(get: { session.preferences.pageFlow ?? "flip" },
                                                   set: { session.preferences.pageFlow = $0 }), small: true)
                        .fixedSize()
                }
                Button { dismiss(); allPages() } label: { menuLabel(.book, "All pages and search") }.buttonStyle(.plain)
                #if os(iOS)
                if let page, let url = PagePDF.make(page) {
                    ShareLink(item: url) { menuLabel(.text, "Export as PDF") }.buttonStyle(.plain)
                }
                #endif
                if page != nil {
                    Button { dismiss(); delete() } label: {
                        Text("Delete page").font(Font.custom("Inter", size: 14, relativeTo: .body).weight(.semibold))
                            .foregroundStyle(MiraTheme.danger)
                            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 10)
        }
        .overlay(alignment: .topTrailing) { SheetClose() }
        .miraSheet(.small)
    }

    private func setPaper(_ paper: String, on page: Page) {
        session.perform { c in
            let before = page.paper
            page.paper = paper
            try? c.context.save()
            return Undo("Paper changed") { page.paper = before; try? c.context.save() }
        }
    }

    private func menuLabel(_ icon: MiraIcon, _ title: String) -> some View {
        HStack(spacing: 12) {
            LineIcon(icon, size: 17).foregroundStyle(MiraTheme.sub)
            Text(title).font(Font.custom("Inter", size: 14, relativeTo: .body).weight(.medium)).foregroundStyle(MiraTheme.ink)
            Spacer()
        }
        .frame(minHeight: 48)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
        .contentShape(Rectangle())
    }

    private func menuRow<T: View>(icon: MiraIcon?, _ title: String, @ViewBuilder trailing: () -> T) -> some View {
        HStack(spacing: 12) {
            if let icon { LineIcon(icon, size: 17).foregroundStyle(MiraTheme.sub) }
            else { RoundedRectangle(cornerRadius: 3).strokeBorder(MiraTheme.line).frame(width: 17, height: 20) }
            Text(title).font(Font.custom("Inter", size: 14, relativeTo: .body).weight(.medium)).foregroundStyle(MiraTheme.ink)
            Spacer()
            trailing()
        }
        .frame(minHeight: 48)
        .overlay(alignment: .bottom) { Rectangle().fill(MiraTheme.line).frame(height: 1) }
    }
}

/// "Delete this page?" with the choice to keep what came from it.
struct DeletePageSheet: View {
    let page: Page
    let onlyPage: Bool
    let deleted: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(MiraSession.self) private var session

    var body: some View {
        let n = (page.lines ?? []).filter { $0.entry != nil }.count
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader(onlyPage ? "Your only page" : "Delete this page?") {
                if !onlyPage && n > 0 { Text("\(n) item\(n == 1 ? "" : "s") came from this page.") }
            }
            HStack(spacing: 8) {
                if onlyPage {
                    Button("OK") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .dark))
                } else {
                    Button(n > 0 ? "Delete page, keep items" : "Delete page") {
                        session.perform { $0.delete(page, deleteItems: false) }
                        dismiss(); deleted()
                    }
                    .buttonStyle(MiraButtonStyle(kind: .danger))
                    if n > 0 {
                        Button("Delete items too") {
                            session.perform { $0.delete(page, deleteItems: true) }
                            dismiss(); deleted()
                        }
                        .buttonStyle(MiraButtonStyle(kind: .link))
                        .foregroundStyle(MiraTheme.danger)
                    }
                    Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost))
                }
            }
            .padding(.top, 20)
        }
        .miraSheet(.small)
    }
}

#if canImport(PencilKit) && os(iOS)
/// PencilKit's canvas: ink, palm rejection, Pencil only when a Pencil is paired.
struct InkCanvas: UIViewRepresentable {
    let canvas: PKCanvasView
    let ink: InkState
    let drawing: Data?
    /// The notebook follows the system: with a Pencil paired, only the Pencil writes.
    var drawingPolicy: PKCanvasViewDrawingPolicy = .default
    /// -MiraFingerInk YES lets a finger write, for testing in the simulator.
    static var fingerInk: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "MiraFingerInk")
        #else
        false
        #endif
    }
    let onChange: (Data) -> Void
    /// Two fingers pinching the page: the gesture's scale since it began, and whether it ended.
    var onPinch: (CGFloat, Bool) -> Void = { _, _ in }

    func makeUIView(context: Context) -> PKCanvasView {
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinched(_:)))
        pinch.delegate = context.coordinator
        canvas.addGestureRecognizer(pinch)
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = InkCanvas.fingerInk ? .anyInput : drawingPolicy
        // The page scrolls, not the canvas, so a finger drag moves the page.
        canvas.isScrollEnabled = false
        canvas.delegate = context.coordinator
        if let drawing, let d = try? PKDrawing(data: drawing) { canvas.drawing = d }
        return canvas
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        context.coordinator.onChange = onChange
        context.coordinator.onPinch = onPinch
        view.tool = ink.pkTool()
        // A new page: load its ink without echoing a change back.
        let incoming = drawing ?? Data()
        if context.coordinator.lastLoaded != incoming && incoming != view.drawing.dataRepresentation() {
            context.coordinator.lastLoaded = incoming
            context.coordinator.loading = true
            view.drawing = (try? PKDrawing(data: incoming)) ?? PKDrawing()
            context.coordinator.loading = false
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    final class Coordinator: NSObject, PKCanvasViewDelegate, UIGestureRecognizerDelegate {
        var onChange: (Data) -> Void
        var onPinch: (CGFloat, Bool) -> Void = { _, _ in }
        var lastLoaded = Data()

        @objc func pinched(_ g: UIPinchGestureRecognizer) {
            switch g.state {
            case .changed: onPinch(g.scale, false)
            case .ended, .cancelled, .failed: onPinch(g.scale, true)
            default: break
            }
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
        var loading = false
        private var pending: Task<Void, Never>?

        init(onChange: @escaping (Data) -> Void) { self.onChange = onChange }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            guard !loading else { return }
            let data = canvasView.drawing.dataRepresentation()
            lastLoaded = data
            // Save a moment after the pen lifts, not on every point.
            pending?.cancel()
            pending = Task { @MainActor [onChange] in
                try? await Task.sleep(for: .milliseconds(600))
                guard !Task.isCancelled else { return }
                onChange(data)
            }
        }
    }
}
#endif

/// Paper with ruled lines and, when given a margin, the pink rule before it. Used by onboarding.
struct PaperBackground: View {
    var marginWidth: CGFloat = 0
    var lineHeight: CGFloat = 52
    var body: some View {
        Canvas { ctx, size in
            var y: CGFloat = 30 + lineHeight
            while y < size.height {
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(Color(miraHex: "#EBE2D3")))
                y += lineHeight
            }
            if marginWidth > 0 {
                let x = size.width - marginWidth
                ctx.fill(Path(CGRect(x: x, y: 0, width: 1.5, height: size.height)), with: .color(MiraTheme.margin))
            }
        }
        .background(MiraTheme.cardWarm)
        .allowsHitTesting(false)
    }
}


/// The turned-up corner of a page in Flip mode (prototype `.nb-curl`): it grows a little under
/// the pointer or a press, and turns to the next page.
struct PageCurl: View {
    let action: () -> Void
    @State private var hover = false
    @State private var turns = 0
    var body: some View {
        Button { turns += 1; action() } label: {
            let side: CGFloat = hover ? 62 : 44
            UnevenRoundedRectangle(topLeadingRadius: 14)
                .fill(LinearGradient(stops: [
                    .init(color: .clear, location: 0.49),
                    .init(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.08), location: 0.5),
                    .init(color: MiraTheme.paper2, location: 0.56),
                    .init(color: MiraTheme.card, location: 1),
                ], startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: Color(red: 60 / 255, green: 40 / 255, blue: 20 / 255).opacity(0.18), radius: 3, x: -3, y: -3)
                .frame(width: side, height: side)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { h in withAnimation(MiraTheme.Motion.spring) { hover = h } }
        .sensoryFeedback(.impact(weight: .light), trigger: turns)
        .accessibilityLabel("Next page")
    }
}
