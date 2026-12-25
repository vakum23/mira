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
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var scenePhase
    /// The page on show. nil: today's newest page, or a fresh one for today.
    @State private var pageID: UUID?
    @State private var typed = ""
    @FocusState private var typing: Bool
    @State private var parsing = false
    @State private var speaking = false
    @State private var pop: UUID?
    /// Where the line whose mark was tapped ends, in the page's own points, to hang the pop-over from.
    @State private var popAnchor: CGFloat = 0
    @State private var popHeight: CGFloat = 0
    @State private var showMore = false
    @State private var confirmDelete = false
    @State private var editing: EditorTarget?
    @State private var pageWidth: CGFloat = 0
    @State private var ink = InkState.load()
    @State private var toolPop = false
    /// Finger writing on the iPad page, kept on this device only (build 14, 5.68).
    @AppStorage(FingerWriting.key) private var fingerWriting = false
    @AppStorage(FingerWriting.toldKey) private var fingerTold = false
    @State private var fingerTip = false
    @State private var parsedTick = 0
    @State private var review: ReviewBatch?
    /// Pinch zoom on the page (1 to 3) and the zoom box's window, when it's open.
    @State private var zoom: CGFloat = 1
    @State private var pinchFrom: CGFloat?
    @State private var contentHeight: CGFloat = 0
    @State private var zoomTrack: ZoomTrack?
    /// The page's size, and where the rows under the typed lines start, in the page's points.
    @State private var pageWidthInSheet: CGFloat = 0
    @State private var sheetHeight: CGFloat = 0
    @State private var rowBottoms: [UUID: CGFloat] = [:]
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// Each page's own Undo and Redo.
    @State private var undoStacks = PageUndoStacks()
    #if canImport(PencilKit) && os(iOS)
    @State private var canvas = PageCanvasView()
    #endif
    /// Whether the page has a step to undo or redo, read from its undo stack whenever it
    /// changes, so the bar's buttons are off when there's nothing to do.
    @State private var canUndo = false
    @State private var canRedo = false
    @State private var shownPageID: UUID?
    /// The line she tapped with the Text tool, or the one under the line just typed there. nil:
    /// typing goes on after everything on the page.
    @State private var typeSpot: Int?
    /// She tapped "Add a heading": the next line typed is the page's heading.
    @State private var headingMode = false
    /// The last line Return added, so one press reported twice adds it once (UX review N1).
    @State private var lastReturn: TypedReturn.Last?
    /// Where the typed lines sit, kept by the layout for Return, Parse and the zoom box.
    @State private var placed = PlacedRows()


    public init() {}

    public init(pageID: UUID?) {
        _pageID = State(initialValue: pageID)
    }

    private var layout: Layout {
        if Device.isMac { return .mac }
        if sizeClass == .compact { return .phone }
        return pageWidth > 0 && pageWidth < 900 ? .padP : .padL
    }

    private var scrolls: Bool { session.preferences.pageFlow == "scroll" }

    /// "Write with Apple Pencil, or turn on finger writing", said once when a finger drags on
    /// the page with a pen, with the switch right there (build 14, 5.68).
    private var fingerTipCard: some View {
        HStack(spacing: 12) {
            LineIcon(.pencil, size: 16).foregroundStyle(MiraTheme.sub)
            Text(FingerWriting.tip).font(MiraTheme.Fonts.inter(13.5)).foregroundStyle(MiraTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
            MiraSwitch(FingerWriting.switchLabel, isOn: $fingerWriting)
            Button { withAnimation(MiraTheme.Motion.ease) { fingerTip = false } } label: {
                LineIcon(.close, size: 13).foregroundStyle(MiraTheme.faint).hitArea()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(MiraTheme.line))
        .miraCardShadow()
        .padding(.horizontal, 16)
        .onChange(of: fingerWriting) { _, on in if on { withAnimation(MiraTheme.Motion.ease) { fingerTip = false } } }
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
                        allPages: { flushInk(); openPlace(.library) },
                        undo: { undoPage(page) }, redo: { redoPage(page) }, canUndo: canUndo, canRedo: canRedo,
                        type: { typing = true },
                        // A line still being typed is added first, then read with the rest (N9).
                        parse: { Task { await parse(commitTyped(page) ?? page) } },
                        more: { flushInk(); showMore = true },
                        speak: { speaking = true },
                        zoomBox: { toggleZoomBox(page) }, zoomBoxOn: zoomTrack != nil,
                        pendingLine: !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
            // Tapping the page closes the pen menu, as in the prototype. A Pencil stroke closes it
            // too, and still writes (the canvas says when a stroke starts).
            .simultaneousGesture(TapGesture().onEnded {
                if toolPop { withAnimation(MiraTheme.Motion.ease) { toolPop = false } }
            }, including: toolPop ? .all : .subviews)
            .overlay(alignment: .top) {
                if fingerTip { fingerTipCard.padding(.top, 10).transition(.offset(y: -8).combined(with: .opacity)) }
            }
            .overlay(alignment: .bottomLeading) {
                if zoom > 1.01 {
                    Button("\(Int((zoom * 100).rounded()))% · Fit page") { withAnimation(MiraTheme.Motion.ease) { zoom = 1 } }
                        .buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                        .miraCardShadow()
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
        // reading it kept Mira from ever going idle. A step closes a group; undo and redo say so.
        .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerDidCloseUndoGroup)) { _ in readUndo() }
        .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerDidUndoChange)) { _ in readUndo() }
        .onReceive(NotificationCenter.default.publisher(for: .NSUndoManagerDidRedoChange)) { _ in readUndo() }
        .onChange(of: page?.id, initial: true) { _, id in
            shownPageID = id
            typeSpot = nil
            headingMode = false
            readUndo()
        }
        // "Open the page" on a Calendar day opens that day's page.
        .onChange(of: session.opening, initial: true) { _, o in
            if case .page(let id)? = o {
                session.opening = nil
                flushInk()
                pageID = id
            }
        }
        // A turn changes the writing band: the zoom box follows it.
        .onChange(of: layout) { _, _ in refitZoomBox(page) }
        .onChange(of: sheetHeight) { _, _ in refitZoomBox(page) }
        // Ink still waiting for its pause is saved when Mira goes to the background or the
        // notebook closes, so nothing written is lost.
        .onChange(of: scenePhase) { _, phase in if phase != .active { flushInk() } }
        .onDisappear { flushInk() }
        // The Mac's Add and ⌘N make a new page here (build 14, 5.85); iPhone and iPad have no +.
        .offersAdd(Device.isMac ? .notebook : nil) { t in if t == .page { newPage() } }
        .sheet(isPresented: $showMore) {
            NotebookMoreSheet(page: page, showMarks: Binding(get: { session.showMarks }, set: { session.showMarks = $0 }),
                              fingerWriting: Device.isPad ? $fingerWriting : nil,
                              newPage: newPage, delete: { confirmDelete = true })
        }
        .sheet(isPresented: $confirmDelete) {
            if let page { DeletePageSheet(page: page, onlyPage: pages.count < 2) { pageID = nil } }
        }
        .sheet(item: $editing) { EditorSheet(target: $0) }
        .sheet(isPresented: $speaking) {
            VoiceCaptureSheet(ontoPage: { said in addSpoken(said, to: page) })
        }
        .sheet(item: $review) { batch in
            ParseReviewSheet(batch: batch) { lines in
                let (summary, undo) = session.commands.file(lines, on: batch.page)
                finishParse(summary, undo)
            }
        }
        .sensoryFeedback(.success, trigger: parsedTick)
        .onChange(of: ink) { was, now in
            now.save()
            if was.tool != now.tool { typeSpot = nil }
        }
    }

    // MARK: Page

    private func currentPage(_ pages: [Page]) -> Page? {
        if let pageID, let p = pages.first(where: { $0.id == pageID }) { return p }
        return session.queries.page(on: session.today)
    }

    /// Today's page, made now on her paper (the page she saw before writing was this paper too).
    private func makeTodaysPage() -> Page {
        let p = session.commands.page(for: session.today, paper: session.preferences.paper.pageID)
        undoStacks.adopt(p.id)
        if pageID == nil { pageID = p.id }
        return p
    }

    /// Where ink sits on this device's page. iPad and Mac draw it where it was written. iPhone's
    /// rows are shorter and its page narrower, so the ink is scaled to match its lines (or less,
    /// to fit the page) and moved to its gutter.
    private func inkPlacement(_ page: Page?) -> InkPlacement {
        guard layout == .phone else { return .identity }
        let strokes = PageInk.strokeBounds(page)
        let maxX = strokes.map { $0.x + $0.width }.max() ?? 0
        let room = max(100, pageWidthInSheet - layout.gutter - 14)
        let fit = maxX > Layout.inkGutter ? room / (maxX - Layout.inkGutter) : 1
        return InkPlacement(scale: min(layout.lineHeight / Layout.inkLineHeight, fit),
                            from: CGPoint(x: Layout.inkGutter, y: Layout.top), to: CGPoint(x: layout.gutter, y: Layout.top))
    }

    @ViewBuilder
    private func sheet(_ page: Page?) -> some View {
        let lh = layout.lineHeight
        let textLines = page?.textLines ?? []
        let lineRows = page?.textLineRows ?? []
        let placement = inkPlacement(page)
        let inkBottom = PageInk.strokeBounds(page).map { placement.rect($0).maxY }.max() ?? 0
        // Rows for the ink already written (after a turn, or from another device), with room to
        // go on: in Scroll mode the page grows as you write near its foot.
        let inkRows = inkBottom > 0 ? Int(((inkBottom - Layout.top) / lh).rounded(.up)) + (scrolls ? 3 : 1) : 0
        let base = scrolls ? (layout == .phone ? 18 : 22) : (layout == .phone ? 14 : 20)
        let writing = TextBoxes.Ink(PageInk.writing(page).map { placement.stroke($0) }, lineHeight: Double(lh), top: Double(Layout.top))
        let parsed = page?.parsedAt != nil
        ZStack(alignment: .topLeading) {
            if layout != .phone {
                Rectangle().fill(MiraTheme.margin).frame(width: 1.5)
                    .frame(maxHeight: .infinity)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, layout.marginWidth)
                    .allowsHitTesting(false)
                Holes().padding(.leading, 22).allowsHitTesting(false)
            }
            if session.showMarks, let page { inkHighlights(page, placement: placement) }
            inkLayer(page, placement: placement)
            if ink.tool == .text && Device.isPad {
                // The Text tool: tapping the page opens the line to type on, there or on the next
                // clear line below.
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { at in
                        typeSpot = max(0, Int(((at.y - Layout.top) / lh).rounded(.down)))
                        typing = true
                    }
                    .accessibilityHidden(true)
            }
            // The rows sit over the ink: their words don't take touches, so the Pencil writes
            // through them, but Mira's marks do, so they open their pop-over with the pen in hand.
            // Typed lines are boxes that keep clear of the ink, on whole ruled lines.
            TypedRows(step: lh, leading: layout.gutter, trailing: layout.marginWidth, ink: writing,
                      typing: typingPlace(page),
                      minRows: max(base, inkRows), spare: layout == .phone ? 6 : 12, placed: placed) {
                headRow(page).typedPart(.heading(words: page?.heading != nil))
                ForEach(Array(textLines.enumerated()), id: \.offset) { i, line in
                    textRow(line, index: i, page: page, parsed: parsed)
                        .typedPart(.line(minRow: lineRows.indices.contains(i) ? lineRows[i] : 0))
                }
                if showsTypeRow { typeRow(page).typedPart(.field) }
            }
            .padding(.top, Layout.top)
            .padding(.bottom, 34)
            if session.showMarks, let page { inkMarks(page, placement: placement) }
            if let t = zoomTrack {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(MiraTheme.accent, lineWidth: 1.5)
                    .background(MiraTheme.accent.opacity(0.06), in: RoundedRectangle(cornerRadius: 4))
                    .frame(width: t.width, height: t.lineHeight)
                    .offset(x: t.x, y: t.y)
                    .allowsHitTesting(false)
                    .animation(MiraTheme.Motion.ease, value: t)
            }
            if let page, let id = pop, let line = page.shownLines.first(where: { $0.id == id }) {
                let width = layout == .phone ? max(200, pageWidthInSheet - 16) : min(400, max(240, pageWidthInSheet - 24))
                let leading = layout == .phone ? 8 : min(max(8, layout.gutter - 6), max(8, pageWidthInSheet - width - 8))
                // Under the line, or over it when there isn't room below, and always on the page.
                let below = popAnchor + 6
                let top = below + popHeight > sheetHeight - 8 ? max(8, popAnchor - lh - popHeight - 6) : below
                MarkPopover(line: line, width: width, close: { withAnimation(MiraTheme.Motion.ease) { pop = nil } },
                            open: { if let e = line.entry { editing = EditorTarget(mode: .edit(e, day: e.day)) } })
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { popHeight = $0 }
                    .padding(.leading, leading)
                    .padding(.top, top)
                    .transition(.offset(y: 12).combined(with: .opacity))
                    .zIndex(5)
            }
        }
        .coordinateSpace(.named(Self.space))
        // The page is a lit sheet in dark mode too: its ink, words and marks are drawn as on paper.
        .environment(\.colorScheme, .light)
        .overlay(alignment: .topTrailing) {
            if let page {
                Text(Self.stamp(page.createdAt))
                    .font(MiraTheme.Fonts.inter(9.5).weight(.semibold))
                    .tracking(1.2)
                    .foregroundStyle(MiraTheme.faint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(MiraTheme.cardWarm.opacity(0.85), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(MiraTheme.line))
                    .padding(.top, 9)
                    .padding(.trailing, 16)
                    .allowsHitTesting(false)
                    .environment(\.colorScheme, .light)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            // Flip mode (`.nb-curl`): the corner turns to the next page, or a new one at the end.
            if !scrolls { PageCurl(makesNew: isNewest(page), action: turnPage).environment(\.colorScheme, .light) }
        }
        .background(alignment: .topLeading) {
            PaperPattern(paper: page?.paperID ?? session.preferences.paper.pageID, lineHeight: lh, top: Layout.top, bottomInset: 34)
        }
        .background(NotebookPaper.sheet(scheme))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(MiraTheme.line.opacity(0.6)))
        .shadow(color: Color(red: 90 / 255, green: 60 / 255, blue: 20 / 255).opacity(scheme == .dark ? 0.5 : 0.3), radius: 22, y: 20)
        .onGeometryChange(for: CGSize.self) { $0.size } action: {
            pageWidthInSheet = $0.width
            sheetHeight = $0.height
        }
    }

    static let space = "notebook-sheet"

    /// Where the type field sits: the heading's line when she's adding a heading, the line she
    /// tapped, or under everything on the page.
    private func typingPlace(_ page: Page?) -> TextBoxes.Typing {
        if headingMode && page?.heading == nil { return .heading }
        if let typeSpot { return .near(typeSpot) }
        return .end
    }

    private var showsTypeRow: Bool { !Device.isPad || ink.tool == .text }

    private func isNewest(_ page: Page?) -> Bool {
        let pages = session.queries.pages()
        guard let page, let i = pages.firstIndex(where: { $0.id == page.id }) else { return true }
        return i == 0
    }

    /// The ink: PencilKit's canvas on iPad, a picture of it on iPhone and Mac (pages written on
    /// iPad show their handwriting everywhere).
    @ViewBuilder
    private func inkLayer(_ page: Page?, placement: InkPlacement) -> some View {
        #if canImport(PencilKit) && os(iOS)
        if Device.isPad {
            InkCanvas(canvas: canvas, stacks: undoStacks, pageID: page?.id, ink: ink, drawing: page?.drawing,
                      drawingPolicy: InkCanvas.pkPolicy(FingerWriting.policy(isPad: true, on: fingerWriting)), onChange: { data in
                let p = page ?? makeTodaysPage()
                session.commands.setDrawing(data, on: p, strokes: PageInk.strokeBounds(data),
                                            previous: PageInk.strokeBounds(p))
                session.changed()
            }, onPinch: { scale, ended in
                // Pinch to zoom the page, 1× to 3×, like paper under a loupe.
                let from = pinchFrom ?? zoom
                if pinchFrom == nil { pinchFrom = zoom }
                zoom = min(3, max(1, from * scale))
                if ended {
                    pinchFrom = nil
                    if zoom < 1.08 { withAnimation(MiraTheme.Motion.ease) { zoom = 1 } }
                }
            }, onStroke: {
                if toolPop { withAnimation(MiraTheme.Motion.ease) { toolPop = false } }
            }, onFingerDrag: {
                // Said once, with the switch right there (build 14, 5.68).
                if FingerWriting.shouldTell(isPad: Device.isPad, penTool: ink.tool == .pen || ink.tool == .highlighter,
                                            on: fingerWriting, told: fingerTold) {
                    fingerTold = true
                    withAnimation(MiraTheme.Motion.ease) { fingerTip = true }
                }
            })
            .allowsHitTesting(ink.tool != .text && ink.tool != .lasso)
            if ink.tool == .lasso { LassoLayer(canvas: canvas, page: page) }
        } else {
            inkPicture(page, placement: placement)
        }
        #else
        inkPicture(page, placement: placement)
        #endif
    }

    @ViewBuilder
    private func inkPicture(_ page: Page?, placement: InkPlacement) -> some View {
        #if canImport(PencilKit)
        if let page, let pic = PageInk.picture(page) {
            let r = placement.rect(LineBounds(x: pic.rect.minX, y: pic.rect.minY, width: pic.rect.width, height: pic.rect.height))
            pic.image.resizable()
                .frame(width: r.width, height: r.height)
                .offset(x: r.minX, y: r.minY)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        #endif
    }

    private func headRow(_ page: Page?) -> some View {
        let filed = (page?.shownLines ?? []).filter { !$0.filedTo.isEmpty && !$0.isInInbox }.count
        return row {
            if page?.heading == nil && showsTypeRow && !headingMode {
                // A heading only when she asks for one (N3).
                Button("Add a heading") {
                    typeSpot = nil
                    headingMode = true
                    typing = true
                }
                .font(MiraTheme.Fonts.hand(layout.handSize)).wholeLetters()
                .foregroundStyle(MiraTheme.faint)
                .buttonStyle(.plain)
                .padding(.horizontal, 4)
            }
            if let head = page?.heading {
                Text(head)
                    .font(MiraTheme.Fonts.hand(layout.headingSize)).wholeLetters()
                    .typedWords()
                    .foregroundStyle(MiraTheme.accentInk)
                    .padding(.horizontal, 4)
                    .lineLimit(layout == .phone ? nil : 1)
                    .background(alignment: .bottom) {
                        HeadUnderline().stroke(MiraTheme.accentInk, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                            .frame(height: 6).offset(y: 9).padding(.horizontal, -8)
                    }
                    .allowsHitTesting(false)
                    .accessibilityAddTraits(.isHeader)
            }
        } margin: {
            if session.showMarks && filed > 0 && page?.hasUnparsedChanges == false {
                PencilNote("\(filed) filed", size: 16).foregroundStyle(MiraTheme.faint).allowsHitTesting(false)
            }
        }
    }

    private func textRow(_ line: Page.TextLine, index: Int, page: Page?, parsed: Bool) -> some View {
        let capture = page?.capture(forTextLine: index)
        let marks = session.showMarks
        let filed = capture.map { !$0.filedTo.isEmpty } ?? false
        let inbox = capture?.isInInbox ?? false
        let done = capture?.entry?.status == .done
        return row {
            ZStack(alignment: .bottomLeading) {
                if capture == nil {
                    BreathDot().offset(x: -16, y: -8).allowsHitTesting(false)
                }
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .lastTextBaseline, spacing: 12) {
                        Text(line.text)
                            .font(line.inHand ? MiraTheme.Fonts.hand(layout.handSize) : TypedFont.font(session.preferences.typedFont, size: layout.typedSize))
                            .foregroundStyle(Color.miraNavy)
                            .fixedSize(horizontal: false, vertical: true)
                            .typedWords()
                            .padding(.horizontal, 4)
                            .highlighter(marks && filed && !inbox, opacity: 0.58)
                            .layoutPriority(1)
                            .underline(marks && inbox, pattern: .dot, color: MiraTheme.accent)
                            .allowsHitTesting(false)
                            .accessibilityLabel(capture == nil && page?.hasUnparsedChanges == true ? "\(line.text), not parsed yet" : line.text)
                        if marks, let capture, filed {
                            markButton(capture, done: done)
                        }
                    }
                    if layout == .phone, marks, let note = capture?.marginNote, !inbox {
                        PencilNote(note, size: 16).padding(.leading, 4).writeIn().allowsHitTesting(false)
                    }
                }
            }
        } margin: {
            if marks, !inbox, let note = capture?.marginNote {
                PencilNote(note, size: 18).writeIn(delay: 0.9 + Double(index) * 0.15).allowsHitTesting(false)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.space)).maxY } action: { y in
            if let id = capture?.id, rowBottoms[id] != y { rowBottoms[id] = y }
        }
    }

    /// Mira's "→ where" beside a line, typed or written: it opens the line's pop-over.
    private func markButton(_ capture: CaptureLine, done: Bool, anchor: CGFloat? = nil) -> some View {
        let inbox = capture.isInInbox
        return Button {
            popAnchor = anchor ?? rowBottoms[capture.id] ?? popAnchor
            withAnimation(MiraTheme.Motion.pop) { pop = pop == capture.id ? nil : capture.id }
        } label: {
            HStack(spacing: 4) {
                Text(inbox ? "? Inbox" : "→ " + capture.filedTo)
                if done { LineIcon(.check, size: 13).foregroundStyle(MiraTheme.accent) }
            }
            .font(MiraTheme.Fonts.hand(inbox ? 18 : 17).weight(inbox ? .semibold : .medium)).wholeLetters()
            .foregroundStyle(inbox ? MiraTheme.accent : MiraTheme.accentInk)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.bottom, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pop(on: parsedTick > 0)
        .accessibilityLabel(inbox ? "In Inbox" : "Filed: \(capture.filedTo)")
        .accessibilityHint("Change or undo where it went")
    }

    private func typeRow(_ page: Page?) -> some View {
        row {
            TextField(headingMode && page?.heading == nil ? "Type the heading…" : Device.isPad ? "Type a line…" : "Type a line onto the page…",
                      text: $typed, axis: .vertical)
                .font(TypedFont.font(session.preferences.typedFont, size: layout.typedSize))
                .foregroundStyle(Color.miraNavy)
                .textFieldStyle(.plain)
                .focused($typing)
                // Her words as she types them: no "buy" turned into "By" (N5).
                .autocorrectionDisabled()
                .lowercaseInput()
                .submitLabel(.return)
                .onChange(of: typed) { _, now in
                    // Return adds the line (a vertical field takes it as a new line).
                    if now.contains("\n") {
                        typed = now.replacingOccurrences(of: "\n", with: "")
                        commitTyped(page)
                    }
                }
                .onSubmit { commitTyped(page) }
                .padding(.horizontal, 4)
                .padding(.bottom, 2)
                .accessibilityLabel("Type a line")
        } margin: { EmptyView() }
    }

    /// One ruled line: the ink area from the gutter, then Mira's margin on iPad and Mac. A long
    /// line wraps and its row grows by whole lines, so the rules stay where the ink was written.
    private func row<Ink: View, Margin: View>(@ViewBuilder ink: () -> Ink,
                                              @ViewBuilder margin: () -> Margin) -> some View {
        HStack(alignment: .bottom, spacing: 0) {
            ZStack(alignment: .bottomLeading) { Color.clear.frame(height: 1); ink() }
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
        .frame(maxHeight: .infinity, alignment: .bottomLeading)
    }

    // MARK: Marks for ink

    /// The highlighter behind each handwritten line Mira filed, as behind a typed one.
    private func inkHighlights(_ page: Page, placement: InkPlacement) -> some View {
        ForEach(page.shownLines.filter { $0.bounds != nil && !$0.filedTo.isEmpty && !$0.isInInbox && !$0.mark.hasPrefix("heading") }) { line in
            let r = placement.rect(line.bounds!)
            Color.clear.frame(width: r.width, height: r.height)
                .highlighter(true, opacity: 0.5)
                .offset(x: r.minX, y: r.minY)
                .allowsHitTesting(false)
        }
    }

    /// For each handwritten line Mira filed: the "→ where" mark beside the writing (it opens the
    /// pop-over, as on a typed line), and her note alone in the margin, level with the line.
    /// Reads the stored erased mark, so these agree with search and Today.
    @ViewBuilder
    private func inkMarks(_ page: Page, placement: InkPlacement) -> some View {
        let lines = page.shownLines.filter { $0.bounds != nil && !$0.mark.isEmpty }
            .sorted { ($0.bounds?.y ?? 0) < ($1.bounds?.y ?? 0) }
        let writingRight = pageWidthInSheet - layout.marginWidth - 14
        ForEach(lines) { line in
            let r = placement.rect(line.bounds!)
            // Its own size up to the room left before the margin rule, then shortened: a
            // fixed size ran a long line's "→ event · Fri 6 PM" across the rule (UX review F9).
            let x = min(r.maxX + 10, max(layout.gutter, writingRight - 110))
            markButton(line, done: line.entry?.status == .done, anchor: r.maxY)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: max(60, writingRight - x), alignment: .leading)
                .offset(x: x, y: r.maxY - 30)
                .accessibilityLabel("\(line.text). \(line.isInInbox ? "In Inbox" : "Filed: \(line.filedTo)")")
        }
        if layout != .phone {
            let x = max(0, pageWidthInSheet - layout.marginWidth + 18)
            ForEach(marginNotes(lines, placement: placement), id: \.id) { n in
                PencilNote(n.text, size: 18)
                    .frame(width: layout.marginWidth - 34, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .writeIn()
                    .offset(x: x, y: n.y)
                    .allowsHitTesting(false)
            }
        }
    }

    struct InkNote: Identifiable {
        let id: UUID
        let text: String
        let y: CGFloat
    }

    /// Her notes in the margin, each level with its line and never on top of the one above.
    private func marginNotes(_ lines: [CaptureLine], placement: InkPlacement) -> [InkNote] {
        var out: [InkNote] = []
        // Below the heading row, so notes never sit on "3 filed".
        var nextFree: CGFloat = Layout.top + layout.lineHeight + 4
        for line in lines where !line.isInInbox {
            guard let note = line.marginNote, let b = line.bounds else { continue }
            let r = placement.rect(b)
            let y = max(r.maxY - 26, nextFree)
            out.append(InkNote(id: line.id, text: note, y: y))
            nextFree = y + 28 * CGFloat(max(1, note.count / 22 + 1))
        }
        return out
    }

    /// The bounds of each stroke in a drawing (for erasing and launch checks).
    @MainActor static func strokeBounds(_ data: Data?) -> [LineBounds] { PageInk.strokeBounds(data) }

    /// Opens the zoom box on the first free line below what's written, or closes it.
    private func toggleZoomBox(_ page: Page?) {
        toolPop = false
        if zoomTrack != nil { withAnimation(MiraTheme.Motion.ease) { zoomTrack = nil }; return }
        let lh = Double(layout.lineHeight)
        let typedRows = Double(placed.now?.linesEnd ?? 1 + (page?.textLines.count ?? 0))
        let top = Double(Layout.top) + lh * typedRows
        let inkBottom = PageInk.strokeBounds(page).map { $0.y + $0.height }.max() ?? 0
        let rows = max(0, ((max(top, inkBottom) - Double(Layout.top)) / lh).rounded(.up))
        let (left, right) = writingBand
        ink.tool = ink.isPen && ink.tool != .text ? ink.tool : .pen
        withAnimation(MiraTheme.Motion.ease) {
            zoomTrack = ZoomTrack(x: left, y: Double(Layout.top) + rows * lh, width: min(260, (right - left) * 0.45), lineHeight: lh,
                                  left: left, right: right, top: Double(Layout.top) + lh, bottom: Double(sheetHeight) - 34)
        }
    }

    /// Gutter to margin rule, in page points.
    private var writingBand: (Double, Double) {
        (Double(layout.gutter), Double(max(pageWidthInSheet, 400) - layout.marginWidth - 16))
    }

    /// After a turn, or when the page grows: the same place on the page, in the new band.
    private func refitZoomBox(_ page: Page?) {
        guard let t = zoomTrack else { return }
        let (left, right) = writingBand
        var next = ZoomTrack(x: t.x, y: t.y, width: min(260, (right - left) * 0.45), lineHeight: Double(layout.lineHeight),
                             left: left, right: right, top: t.top, bottom: Double(sheetHeight) - 34)
        next.limit(top: t.top, bottom: Double(sheetHeight) - 34)
        if next != t { zoomTrack = next }
    }

    // MARK: Actions

    /// Saves ink still waiting for its pause, before anything reads the page or leaves it.
    private func flushInk() {
        #if canImport(PencilKit) && os(iOS)
        canvas.flushPending()
        #endif
    }

    private func flip(by step: Int, pages: [Page], current: Int?) {
        let i = (current ?? -1) + (step < 0 ? 1 : -1)
        guard i >= 0, i < pages.count else { return }
        flushInk()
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
        flushInk()
        let (p, undo) = session.commands.newPage(on: session.today, paper: session.preferences.paper.pageID)
        session.show(undo)
        withAnimation(MiraTheme.Motion.ease) { pageID = p.id }
    }

    /// Adds what's typed, once per Return: iOS can report one press as both a submit and a new
    /// line, and the same line arriving again at once is that press (N1). Returns the page.
    @discardableResult
    private func commitTyped(_ page: Page?) -> Page? {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard TypedReturn.isNew(text, after: lastReturn, now: Date()) else {
            typed = ""
            return nil
        }
        lastReturn = TypedReturn.Last(text: text, at: Date())
        return addLine(to: page)
    }

    @discardableResult
    private func addLine(to page: Page?) -> Page? {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let p = page ?? makeTodaysPage()
        let commands = session.commands
        if headingMode && p.heading == nil {
            headingMode = false
            let add: @MainActor () -> Undo = { commands.setHeading(text, on: p) }
            PageHistory.record(add(), again: add, on: undoStacks.manager(p.id), session: session, toast: false)
        } else {
            headingMode = false
            // Just where the field shows it. A typed line is always a line (N3).
            let spot = placed.now?.field == nil ? nil : placed.now
            let add: @MainActor () -> Undo = {
                commands.typeLine(text, on: p, before: spot?.fieldIndex, row: spot?.fieldPlace)
            }
            // No toast: the line appearing is the feedback, and the bar's Undo (or ⌘Z) takes it
            // back (UX review F8).
            PageHistory.record(add(), again: add, on: undoStacks.manager(p.id), session: session, toast: false)
            if typeSpot != nil { typeSpot = spot?.fieldEnd }
        }
        typed = ""
        typing = true
        return p
    }

    private func addSpoken(_ said: [String], to page: Page?) {
        let lines = said.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !lines.isEmpty else { return }
        let p = page ?? makeTodaysPage()
        let commands = session.commands
        // Under everything on the page, handwriting included.
        let row = placed.now?.endPlace
        let add: @MainActor () -> Undo = {
            Undo.combined(lines.count == 1 ? "Line added" : "\(lines.count) lines added",
                          lines.enumerated().map { commands.typeLine($1, on: p, row: $0 == 0 ? row : nil) })
        }
        PageHistory.record(add(), again: add, on: undoStacks.manager(p.id), session: session)
    }


    private func parse(_ page: Page?) async {
        guard let page, page.hasUnparsedChanges else { return }
        flushInk()
        parsing = true
        defer { parsing = false }
        // Nothing is filed until she's seen it: everything Mira read, to edit, then "Add to Mira".
        // Always, not a setting (call-out 14, Dec 18).
        let place = inkPlacement(page)
        let tops = (placed.now?.lines ?? []).map { row in
            Double(place.from.y + (Layout.top + CGFloat(row) * layout.lineHeight - place.to.y) / place.scale)
        }
        review = await session.readForReview(page, typedTops: tops.count == page.textLines.count ? tops : nil)
    }

    /// One Undo after "Add to Mira": the shared toast's, which says what was filed (UX review
    /// W17: a second "Filed N · Undo" pill over the page showed at the same time).
    private func finishParse(_ summary: FileSummary, _ undo: Undo) {
        session.show(Undo(summary.label, revert: PageHistory.once(undo).revert))
        parsedTick += 1
    }

    private func undoPage(_ page: Page?) {
        flushInk()
        undoStacks.manager(page?.id).undo()
        session.changed()
        readUndo()
    }

    private func redoPage(_ page: Page?) {
        undoStacks.manager(page?.id).redo()
        session.changed()
        readUndo()
    }

    private func readUndo() {
        let u = undoStacks.manager(shownPageID)
        if canUndo != u.canUndo { canUndo = u.canUndo }
        if canRedo != u.canRedo { canRedo = u.canRedo }
    }

    /// "THU DEC 17 · 1:48 PM" on the page's stamp; "Thu Dec 17 · 1:48 PM" in a sentence.
    static func stamp(_ date: Date, uppercased: Bool = true) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "EEE MMM d"
        let t = date.formatted(date: .omitted, time: .shortened)
        let s = f.string(from: date) + " · " + t
        return uppercased ? s.uppercased() : s
    }
}

// MARK: - Layout

extension NotebookView {
    /// The prototype's sizes per device: line height, gutter and margin (`--lh`, `--gl`, `--mw`).
    ///
    /// iPad keeps one line height and gutter in both orientations: ink is stored in page points,
    /// so lines that moved on a turn left the writing off its rules (feature review, Dec 19).
    enum Layout: Equatable {
        case padL, padP, phone, mac

        /// Where ink is written: iPad (either way up) and Mac.
        static let inkLineHeight: CGFloat = 54
        static let inkGutter: CGFloat = 74
        /// The first row's top, under the stamp.
        static let top: CGFloat = 30

        var lineHeight: CGFloat {
            switch self {
            case .padL, .padP, .mac: return Self.inkLineHeight
            case .phone: return 44
            }
        }
        var gutter: CGFloat {
            switch self {
            case .padL, .padP, .mac: return Self.inkGutter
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
        /// Lines kept in her handwriting, typed lines and the heading (prototype library.css).
        var handSize: CGFloat {
            switch self {
            case .padL, .mac: return 31
            case .padP: return 29
            case .phone: return 25
            }
        }
        var typedSize: CGFloat { self == .phone ? 15.5 : 17.5 }
        var headingSize: CGFloat { self == .phone ? 29 : 36 }
    }
}

/// Where a page's ink is drawn on this device: scaled about the first row's gutter corner.
struct InkPlacement: Equatable {
    var scale: CGFloat
    var from: CGPoint
    var to: CGPoint

    static let identity = InkPlacement(scale: 1, from: .zero, to: .zero)

    func stroke(_ s: InkStroke) -> InkStroke {
        if self == .identity { return s }
        func box(_ b: LineBounds) -> LineBounds {
            let r = rect(b)
            return LineBounds(x: r.minX, y: r.minY, width: r.width, height: r.height)
        }
        return InkStroke(bounds: box(s.bounds), parts: s.parts.map(box), isMark: s.isMark)
    }

    func rect(_ b: LineBounds) -> CGRect {
        CGRect(x: to.x + (b.x - from.x) * scale, y: to.y + (b.y - from.y) * scale, width: b.width * scale, height: b.height * scale)
    }
}

/// The page itself: in light mode the theme's warm card, in dark mode a lit sheet.
enum NotebookPaper {
    static func sheet(_ scheme: ColorScheme) -> Color { scheme == .dark ? MiraTheme.Notebook.litSheet : MiraTheme.cardWarm }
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
                    .overlay(Circle().stroke(MiraTheme.line, lineWidth: 1).blur(radius: 0.6).offset(y: 0.5).clipShape(Circle()))
                    .frame(width: 14, height: 14)
                    .position(x: 7, y: top + span * (CGFloat(i) + 0.5) / CGFloat(n))
            }
        }
        .frame(width: 14)
    }
}

/// The page's paper behind the rows: ruled lines one row apart (rows grow by whole lines, so
/// the rules never move), or dots, a grid or nothing. Drawn in the page's paper colours, which
/// stay light on the lit sheet in dark mode.
struct PaperPattern: View {
    let paper: String
    let lineHeight: CGFloat
    var top: CGFloat = 30
    var bottomInset: CGFloat = 34
    var body: some View {
        Canvas { ctx, size in
            let step = lineHeight / 2
            switch Page.paperID(paper) {
            case "lined":
                var y = top + lineHeight
                while y <= size.height - bottomInset + 0.5 {
                    ctx.fill(Path(CGRect(x: 0, y: y - 1, width: size.width, height: 1)), with: .color(MiraTheme.Notebook.rule))
                    y += lineHeight
                }
            case "dotted":
                var y: CGFloat = 10
                while y < size.height {
                    var x: CGFloat = step / 2
                    while x < size.width {
                        ctx.fill(Path(ellipseIn: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2)), with: .color(MiraTheme.Notebook.dot))
                        x += step
                    }
                    y += step
                }
            case "grid":
                var y: CGFloat = 10
                while y < size.height {
                    ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(MiraTheme.Notebook.grid))
                    y += step
                }
                var x: CGFloat = 0
                while x < size.width {
                    ctx.fill(Path(CGRect(x: x, y: 0, width: 1, height: size.height)), with: .color(MiraTheme.Notebook.grid))
                    x += step
                }
            default: break
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Tap a mark: what Mira made of the line, and how to change it. The same four choices as the
/// review before filing (Task, Event, Note, Inbox), so a line can go back to the Inbox from here.
struct MarkPopover: View {
    let line: CaptureLine
    var width: CGFloat = 400
    let close: () -> Void
    let open: () -> Void
    @Environment(MiraSession.self) private var session

    var body: some View {
        let entry = line.entry
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text(line.text).font(MiraTheme.Fonts.hand(22)).wholeLetters().foregroundStyle(Color.miraNavy).lineLimit(2)
                Spacer(minLength: 4)
                Button(action: close) {
                    LineIcon(.close, size: 14).foregroundStyle(MiraTheme.sub)
                        .frame(width: 26, height: 26).background(MiraTheme.paper2, in: Circle())
                }
                .buttonStyle(PressScale())
                .accessibilityLabel("Close")
            }
            if let entry {
                let inbox = entry.state == .inbox
                popRow("As") {
                    ForEach([(EntryKind.task, "Task"), (.event, "Event"), (.note, "Note")], id: \.1) { k, label in
                        ChipButton(label, isOn: entry.kind == k && !inbox) {
                            try? session.perform { try $0.refile(line, as: k) }
                        }
                    }
                    ChipButton("Inbox", isOn: inbox) {
                        guard !inbox else { return }
                        try? session.perform { try $0.sendToInbox(line) }
                    }
                }
                if entry.kind != .note && !inbox {
                    // The date button has a row of its own under its label, so it shows the whole
                    // date and never "…" (build 14, 5.45).
                    VStack(alignment: .leading, spacing: 6) {
                        popLabel("When")
                        // Anytime or a date, no Today/Tomorrow chips (Dec 19).
                        DayPicker(day: Binding(get: { entry.isAnytime ? nil : entry.day }, set: { d in
                            session.perform { $0.move(entry, to: d.map { .day($0) } ?? .anytime) }
                        }), today: session.today, noneLabel: "Anytime", weekStart: session.weekStart)
                            .frame(maxWidth: .infinity, alignment: .leading)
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
                            .frame(minWidth: 160)
                    }
                }
            }
            FlowLayout(spacing: 8) {
                if entry != nil {
                    Button("Open", action: open).buttonStyle(MiraButtonStyle(kind: .soft, small: true))
                }
                // Takes it off your lists and leaves the line as writing on the page; "Undo"
                // read as undoing the last step (build 14, 5.45).
                Button {
                    session.perform { $0.unfile(line) }
                    close()
                } label: {
                    Text(Self.leaveAsWriting)
                }
                .buttonStyle(MiraButtonStyle(kind: .ghost, small: true))
                // No separate not-a-task button: it did what the Note chip above does (build 13, 3.15).
            }
        }
        .padding(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
        .frame(width: width)
        .background(MiraTheme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(MiraTheme.line))
        .miraCardShadow()
    }

    static let leaveAsWriting = "Leave as writing"

    /// A label beside its choices, at the top of the row so it stays by the first line of chips
    /// when they wrap (build 14, 5.45: it floated at mid height).
    private func popRow<C: View>(_ label: String, @ViewBuilder chips: () -> C) -> some View {
        HStack(alignment: .top, spacing: 10) {
            popLabel(label)
                .frame(width: 58, alignment: .leading)
                .frame(minHeight: MiraTheme.Metrics.chipHeight)
            FlowLayout(spacing: 6) { chips() }
        }
    }

    private func popLabel(_ label: String) -> some View {
        Text(label.uppercased())
            .font(MiraTheme.Fonts.inter(10.5).weight(.bold))
            .tracking(1.4).foregroundStyle(MiraTheme.faint)
    }
}

// MARK: - Toolbar

/// The notebook's bar (`.nbt`): the page and its number, the pen case on iPad, undo, marks,
/// Parse and More. On iPhone and Mac a lighter bar: type a line, marks, Parse, More.
struct NotebookBar: View {
    /// The keyboard button puts the cursor on the page's typing line. A Mac's page already says
    /// "Type a line onto the page…" and has a keyboard, so it has none (build 14, 5.87).
    static func showsTypeButton(_ layout: NotebookView.Layout, mac: Bool = Device.isMac) -> Bool { !mac && layout != .mac }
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
    /// A line is being typed: Parse adds it, then reads (N9).
    var pendingLine = false
    @Environment(MiraSession.self) private var session

    /// Left-handed: the bar mirrors, so undo, Read and More sit by the left hand that holds the
    /// Pencil, and the page's name goes to the right (Settings › Notebook, or the welcome).
    private var leftHanded: Bool { Device.isPad && session.preferences.handedness == .left }

    var body: some View {
        Group {
            if Device.isPad {
                // One row; beside another app in Split View, the pens take a second row, so Parse
                // and More are never pushed off the edge.
                Fits {
                    HStack(spacing: layout == .padL ? 10 : 4) {
                        if leftHanded { controls } else { pageTitle }
                        Spacer(minLength: 0)
                        tools
                        Spacer(minLength: 0)
                        if leftHanded { pageTitle } else { controls }
                    }
                } narrow: {
                    VStack(alignment: leftHanded ? .trailing : .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            if leftHanded { controls } else { pageTitle }
                            Spacer(minLength: 0)
                            if leftHanded { pageTitle } else { controls }
                        }
                        tools
                    }
                    .padding(.vertical, 4)
                }
            } else {
                HStack(spacing: layout == .mac ? 10 : 4) {
                    pageTitle
                    Spacer(minLength: 0)
                    HStack(spacing: 2) {
                        if Self.showsTypeButton(layout) { barButton(.type, label: "Type a line", size: 19, action: type) }
                        if layout == .phone { barButton(.mic, label: "Speak a line", size: 19, action: speak) }
                        parseButton
                        barButton(.dots, label: "More", size: 20, action: more)
                    }
                }
            }
        }
        .padding(.horizontal, layout == .padP || layout == .phone ? 10 : 18)
        .frame(minHeight: 46)
        .background(MiraTheme.paper.opacity(0.94))
        .overlay(alignment: .bottom) {
            Rectangle().fill(MiraTheme.line).frame(height: 1)
        }
        .zIndex(2)
    }

    /// The iPad's zoom box, undo, redo, marks, Read and More.
    private var controls: some View {
                HStack(spacing: 2) {
                    Button(action: zoomBox) {
                        LineIcon(.zoom, size: 19)
                            .foregroundStyle(zoomBoxOn ? MiraTheme.accentInk : MiraTheme.Notebook.icon)
                            .frame(width: 36, height: 36)
                            .background(zoomBoxOn ? MiraTheme.accentSoft : .clear, in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(zoomBoxOn ? "Close the zoom box" : "Zoom box")
                    barButton(.undo, label: "Undo", size: 19, action: undo).disabled(!canUndo).opacity(canUndo ? 1 : 0.3)
                    barButton(.redo, label: "Redo", size: 19, action: redo).disabled(!canRedo).opacity(canRedo ? 1 : 0.3)
                    divider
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
                    // Sentence case, as every other subtitle (UI review 13).
                    Text(pageNumber.map { "Page \($0)" } ?? "New page")
                        .font(MiraTheme.Fonts.inter(10.5).weight(.medium))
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
                        .foregroundStyle(on ? MiraTheme.accentInk : MiraTheme.Notebook.icon)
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
            // The size presets stay in portrait too (prototype nbBar drops only the marks toggle).
            if ink.hasSize {
                Rectangle().fill(MiraTheme.line).frame(width: 1, height: 14).padding(.horizontal, layout == .padP ? 2 : 4)
                SizePresets(ink: $ink, compact: layout == .padP)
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
        Rectangle().fill(MiraTheme.line).frame(width: 1, height: 20).padding(.horizontal, layout == .padP ? 4 : 8)
    }

    private var parseButton: some View {
        let state: ParseState = pendingLine ? .new : page?.parseState ?? .blank
        let un = state == .new
        return Button(action: parse) {
            HStack(spacing: 7) {
                if parsing {
                    ProgressView().controlSize(.mini)
                } else if un {
                    Circle().fill(MiraTheme.accent2).frame(width: 8, height: 8)
                } else if state == .parsed {
                    LineIcon(.check, size: 13)
                }
                // A blank page has nothing to parse and nothing parsed: a quiet Parse, not "Parsed".
                Text(parsing ? "Parsing" : state == .parsed ? "Parsed" : "Parse").lineLimit(1).fixedSize()
            }
            .font(un ? MiraTheme.Fonts.calloutStrong : MiraTheme.Fonts.callout.weight(.medium))
            .foregroundStyle(un ? MiraTheme.ink : MiraTheme.faint)
            .padding(.horizontal, un ? 12 : 8)
            .padding(.vertical, 4)
            .frame(minHeight: 30)
            .background(un ? MiraTheme.card : .clear, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay {
                if un { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(MiraTheme.line) }
            }
            .padding(.horizontal, 4)
            .hitArea()
        }
        .buttonStyle(PressScale())
        .disabled(!un || parsing)
        .accessibilityLabel(state == .parsed ? "Parsed" : "Parse")
        .accessibilityHint(un ? "Parse what is new" : state == .blank ? "Nothing written yet" : "Nothing new to parse")
    }

    private func barButton(_ icon: MiraIcon, label: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LineIcon(icon, size: size)
                .foregroundStyle(MiraTheme.Notebook.icon)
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
                .overlay(Circle().strokeBorder(MiraTheme.Notebook.dotRing))
                .frame(width: 18, height: 18)
                .padding(isOn ? 3.5 : 0)
                .overlay { if isOn { Circle().strokeBorder(Color(miraHex: color), lineWidth: 1.5) } }
                .frame(width: 26, height: 26)
                .contentShape(Circle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(Self.name(color))
        .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
    }

    /// The ink's name, so VoiceOver can tell the colours apart.
    static func name(_ hex: String) -> String {
        switch hex.uppercased() {
        case "#2E3A5A": return "Navy ink"
        case "#1F1B18": return "Black ink"
        case "#B5452F": return "Red ink"
        case "#2F6B4F": return "Green ink"
        case "#8A4B22": return "Brown ink"
        case "#6A4FA0": return "Purple ink"
        case "#2B6F9E": return "Blue ink"
        case "#7A7068": return "Grey ink"
        case "#F2CF55": return "Yellow highlighter"
        case "#9BD3A4": return "Green highlighter"
        case "#F2A6BE": return "Pink highlighter"
        case "#9CC4EE": return "Blue highlighter"
        default: return "Your ink \(hex.dropFirst())"
        }
    }
}

/// Three saved sizes for the tool in hand. Tap one to use it; hold one to keep the size
/// you're writing with there instead, as in GoodNotes.
struct SizePresets: View {
    @Binding var ink: InkState
    var compact = false
    var body: some View {
        HStack(spacing: compact ? 0 : 2) {
            ForEach(Array(ink.sizePresets.enumerated()), id: \.offset) { i, w in
                let on = abs(ink.width - w) < 0.05
                let r = InkState.range(ink.sizeKey)
                let dot = 3 + 11 * CGFloat((w - r.lowerBound) / (r.upperBound - r.lowerBound))
                Circle().fill(MiraTheme.Notebook.icon).opacity(on ? 1 : 0.35)
                    .frame(width: dot, height: dot)
                    .frame(width: compact ? 22 : 26, height: 26)
                    .background(on ? MiraTheme.line.opacity(0.6) : .clear, in: Circle())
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
            // The prototype's `.nbt-pc`: eight to a row, the custom colour after them. Not for the
            // Text tool: typed lines are always in ink navy, so a colour there would do nothing.
            if ink.tool != .eraser && ink.tool != .text {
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
            if picking && !hl && ink.tool != .text {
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
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(MiraTheme.line))
        .miraCardShadow()
        .onAppear { custom = ColorWheelPicker.value(ink.color) ?? custom }
    }
}

extension ToolPopover {
    func kind(_ label: String, icon: MiraIcon, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) { LineIcon(icon, size: 18); Text(label) }
                .font(MiraTheme.Fonts.meta.weight(.medium))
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
        default: return MiraTheme.Fonts.inter(size)
        }
    }
}

/// A small preview of a paper: warm card with its lines, dots or grid and a margin rule.
struct PaperThumb: View {
    let paper: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack(alignment: .topLeading) {
            NotebookPaper.sheet(scheme)
            Canvas { ctx, size in
                let step: CGFloat = 9
                let ink = MiraTheme.Notebook.dot
                switch Page.paperID(paper) {
                case "lined":
                    var y: CGFloat = 14
                    while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.8)), with: .color(ink)); y += step }
                case "dotted":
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
            .environment(\.colorScheme, .light)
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

/// The page's More sheet: written when, paper, a new page, marks, how pages turn, export, delete.
/// No "All pages and search": the back link above the page goes there (build 14, 5.46).
struct NotebookMoreSheet: View {
    let page: Page?
    @Binding var showMarks: Bool
    /// iPad: finger writing, kept on this device (build 14, 5.68). Nil elsewhere.
    var fingerWriting: Binding<Bool>? = nil
    let newPage: () -> Void
    let delete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(MiraSession.self) private var session
    /// The paper new pages used when the sheet opened, so turning the switch off goes back to it.
    @State private var paperBefore: Preferences.Paper?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let page {
                Text("Written " + NotebookView.stamp(page.createdAt, uppercased: false))
                    .font(MiraTheme.Fonts.meta)
                    .foregroundStyle(MiraTheme.sub)
                    .padding(.trailing, 40)
            }
            VStack(spacing: 0) {
                if let page {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Paper for this page").font(MiraTheme.Fonts.inter(12).weight(.semibold))
                            .foregroundStyle(MiraTheme.sub)
                        HStack(spacing: 10) {
                            ForEach([("blank", "Blank"), ("lined", "Lined"), ("dotted", "Dotted"), ("grid", "Grid")], id: \.0) { id, label in
                                let on = page.paperID == id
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
                    // One switch under the page's paper (build 14, 5.46: a line saying "New pages use
                    // this paper" read as contradicting "Paper for this page"). The same stored
                    // setting as before; turning it off goes back to the paper new pages had.
                    HStack(spacing: 12) {
                        Text(Self.useForNewPages).font(MiraTheme.Fonts.inter(14).weight(.medium)).foregroundStyle(MiraTheme.ink)
                        Spacer()
                        MiraSwitch(Self.useForNewPages, isOn: Binding(
                            get: { Preferences.Paper(pageID: page.paper) == session.preferences.paper },
                            set: { on in setNewPagesPaper(on: on, page: page) }))
                    }
                    .frame(minHeight: HitSize.full)
                    .padding(.bottom, 6)
                    .onAppear { if paperBefore == nil { paperBefore = session.preferences.paper } }
                    Rectangle().fill(MiraTheme.line).frame(height: 1)
                }
                Button { dismiss(); newPage() } label: { menuLabel(.plus, "New page") }.buttonStyle(.plain)
                // The one place to show or hide Mira's notes: no toolbar icon (build 14, 5.69).
                menuRow(icon: .marks, NotebookMoreSheet.marksLabel) {
                    // The shared switch, not the system one (build 13, 3.16).
                    MiraSwitch(NotebookMoreSheet.marksLabel, isOn: $showMarks)
                }
                if let fingerWriting {
                    menuRow(icon: .pencil, FingerWriting.switchLabel) {
                        MiraSwitch(FingerWriting.switchLabel, isOn: fingerWriting)
                    }
                }
                menuRow(icon: nil, Self.turnPagesBy) {
                    MiraSegment([.init("scroll", "Scroll"), .init("flip", "Flip")],
                                selection: Binding(get: { session.preferences.pageFlow ?? "flip" },
                                                   set: { session.preferences.pageFlow = $0 }), small: true)
                        .fixedSize()
                }
                if let page {
                    // Made when she shares it, not on every redraw of this sheet. On every device.
                    ShareLink(item: PagePDFExport(pageID: page.id, session: session),
                              preview: SharePreview(PagePDF.title(page))) { menuLabel(.share, "Export as PDF") }
                        .buttonStyle(.plain)
                }
                if page != nil {
                    Button { dismiss(); delete() } label: {
                        Text("Delete page").font(MiraTheme.Fonts.inter(14).weight(.semibold))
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

    static let marksLabel = "Show Mira's notes"

    private func setPaper(_ paper: String, on page: Page) {
        session.perform { $0.setPaper(paper, on: page) }
    }

    static let useForNewPages = "Use for new pages too"
    static let turnPagesBy = "Turn pages by"

    /// The paper new pages get when the switch is turned off: the one they had before, else
    /// Mira's lined paper, else (this page is lined) blank.
    static func paperWhenOff(page: Preferences.Paper, before: Preferences.Paper?) -> Preferences.Paper {
        if let before, before != page { return before }
        return page == .lined ? .plain : .lined
    }

    private func setNewPagesPaper(on: Bool, page: Page) {
        let was = session.preferences.paper
        let mine = Preferences.Paper(pageID: page.paper)
        let next = on ? mine : Self.paperWhenOff(page: mine, before: paperBefore)
        guard next != was else { return }
        session.preferences.paper = next
        session.show(Undo(on ? "New pages use this paper" : "New pages use \(next.pageID) paper") { [session] in
            session.preferences.paper = was
        })
    }

    private func menuLabel(_ icon: MiraIcon, _ title: String) -> some View {
        HStack(spacing: 12) {
            LineIcon(icon, size: 17).foregroundStyle(MiraTheme.sub)
            Text(title).font(MiraTheme.Fonts.inter(14).weight(.medium)).foregroundStyle(MiraTheme.ink)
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
            Text(title).font(MiraTheme.Fonts.inter(14).weight(.medium)).foregroundStyle(MiraTheme.ink)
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
        // The only page can be deleted too: a blank page takes its place, and Undo brings it back
        // (build 14, 5.46: the old only-page notice with a lone OK was a dead end).
        let blank: String? = onlyPage ? session.preferences.paper.pageID : nil
        let sub = Self.subtitle(items: n, onlyPage: onlyPage)
        VStack(alignment: .leading, spacing: 0) {
            SheetHeader("Delete this page?") {
                if !sub.isEmpty { Text(sub) }
            }
            FlowLayout(spacing: 8) {
                Button(n > 0 ? "Delete page, keep items" : "Delete page") {
                    session.perform { $0.delete(page, deleteItems: false, blankPaper: blank) }
                    dismiss(); deleted()
                }
                .buttonStyle(MiraButtonStyle(kind: .danger))
                if n > 0 {
                    Button("Delete items too") {
                        session.perform { $0.delete(page, deleteItems: true, blankPaper: blank) }
                        dismiss(); deleted()
                    }
                    .buttonStyle(MiraButtonStyle(kind: .link))
                    .foregroundStyle(MiraTheme.danger)
                }
                Button("Cancel") { dismiss() }.buttonStyle(MiraButtonStyle(kind: .ghost))
            }
            .padding(.top, 20)
        }
        .miraSheet(.small)
    }

    /// What deleting it does: how many things came from it, and on the only page, that a blank
    /// page takes its place.
    static func subtitle(items n: Int, onlyPage: Bool) -> String {
        let came = n > 0 ? "\(n) item\(n == 1 ? "" : "s") came from this page." : nil
        let blank = onlyPage ? "It's your only page, so a blank one takes its place." : nil
        return [came, blank].compactMap { $0 }.joined(separator: " ")
    }
}

#if canImport(PencilKit) && os(iOS)
/// PencilKit's canvas: ink, palm rejection, Pencil only when a Pencil is paired. One canvas shows
/// every page; each page brings its own undo stack with it.
struct InkCanvas: UIViewRepresentable {
    let canvas: PageCanvasView
    /// The page's own undo stacks (the welcome's writing space has one page and its own stacks).
    var stacks = PageUndoStacks()
    var pageID: UUID? = nil
    let ink: InkState
    let drawing: Data?
    /// The notebook follows the system: with a Pencil paired, only the Pencil writes.
    var drawingPolicy: PKCanvasViewDrawingPolicy = .default
    /// PencilKit's policy for who may write (`FingerWriting`).
    static func pkPolicy(_ p: FingerWriting.Policy) -> PKCanvasViewDrawingPolicy {
        switch p {
        case .anyInput: return .anyInput
        case .pencilOnly: return .pencilOnly
        case .system: return .default
        }
    }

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
    /// A stroke began (the pen menu closes, and the stroke still writes).
    var onStroke: () -> Void = {}
    /// A finger dragged on a page only Apple Pencil writes on (build 14, 5.68).
    var onFingerDrag: () -> Void = {}

    func makeUIView(context: Context) -> PageCanvasView {
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinched(_:)))
        pinch.delegate = context.coordinator
        canvas.addGestureRecognizer(pinch)
        // A finger's drag, heard beside the page's own scrolling, so the page can say once that
        // only Apple Pencil writes here, with the switch for finger writing.
        let finger = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.fingerPanned(_:)))
        finger.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
        finger.cancelsTouchesInView = false
        finger.delegate = context.coordinator
        canvas.addGestureRecognizer(finger)
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        // The page is a lit sheet in dark mode too: ink keeps the colour it was written in.
        canvas.overrideUserInterfaceStyle = .light
        canvas.drawingPolicy = InkCanvas.fingerInk ? .anyInput : drawingPolicy
        // The page scrolls, not the canvas, so a finger drag moves the page.
        canvas.isScrollEnabled = false
        canvas.delegate = context.coordinator
        canvas.flushPending = { [weak coordinator = context.coordinator] in coordinator?.flush() }
        load(canvas, page: pageID, data: drawing ?? Data(), coordinator: context.coordinator)
        return canvas
    }

    func updateUIView(_ view: PageCanvasView, context: Context) {
        let c = context.coordinator
        c.onChange = onChange
        c.onPinch = onPinch
        c.onStroke = onStroke
        c.onFingerDrag = onFingerDrag
        // Finger writing can be switched on and off while the page is open.
        let policy = InkCanvas.fingerInk ? .anyInput : drawingPolicy
        if view.drawingPolicy != policy { view.drawingPolicy = policy }
        view.tool = ink.pkTool()
        let incoming = drawing ?? Data()
        if c.pageID != pageID {
            // Another page: what this one had is kept with its stack, and the new page's ink and
            // stack come in. Today's page being made by its first stroke is the same ink.
            let wasUnsaved = c.pageID == nil
            stacks.remember(c.pageID, ink: view.drawing.dataRepresentation())
            if wasUnsaved, pageID != nil, c.pending != nil || incoming == view.drawing.dataRepresentation() {
                c.pageID = pageID
                c.lastIncoming = incoming
                view.pageUndo = stacks.manager(pageID)
                return
            }
            load(view, page: pageID, data: incoming, coordinator: c)
        } else if incoming != c.lastIncoming {
            // The store's ink changed while this page was on show. Our own save is what the
            // canvas already has; anything else (a toast's Undo, another device) comes in, and
            // the stack starts again, since its steps were for the ink that was here.
            c.lastIncoming = incoming
            guard c.pending == nil, incoming != view.drawing.dataRepresentation() else { return }
            c.loading = true
            view.drawing = (try? PKDrawing(data: incoming)) ?? PKDrawing()
            c.loading = false
            stacks.clear(pageID)
        }
    }

    private func load(_ view: PageCanvasView, page: UUID?, data: Data, coordinator c: Coordinator) {
        c.pageID = page
        c.lastIncoming = data
        view.pageUndo = stacks.manager(page)
        c.loading = true
        view.drawing = (try? PKDrawing(data: data)) ?? PKDrawing()
        c.loading = false
        stacks.check(page, ink: data)
    }

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    final class Coordinator: NSObject, PKCanvasViewDelegate, UIGestureRecognizerDelegate {
        var onChange: (Data) -> Void
        var onPinch: (CGFloat, Bool) -> Void = { _, _ in }
        var onStroke: () -> Void = {}
        var onFingerDrag: () -> Void = {}
        var pageID: UUID?
        /// The page's ink as the store last handed it over.
        var lastIncoming = Data()
        var loading = false
        /// The save waiting for the pen to pause, and the canvas it reads.
        private(set) var pending: Task<Void, Never>?
        private weak var pendingCanvas: PKCanvasView?
        private var pendingSave: ((Data) -> Void)?

        init(onChange: @escaping (Data) -> Void) { self.onChange = onChange }

        @objc func pinched(_ g: UIPinchGestureRecognizer) {
            switch g.state {
            case .changed: onPinch(g.scale, false)
            case .ended, .cancelled, .failed: onPinch(g.scale, true)
            default: break
            }
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        /// A finger's drag on a page where only the Pencil writes.
        @objc func fingerPanned(_ g: UIPanGestureRecognizer) {
            guard g.state == .began, let canvas = g.view as? PKCanvasView, canvas.drawingPolicy == .pencilOnly else { return }
            onFingerDrag()
        }

        /// The pen is down. Its save waits, so a typed line never moves out of the way, and the
        /// page never grows, in the middle of a stroke.
        private var penDown = false

        func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) {
            penDown = true
            onStroke()
        }

        func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) { penDown = false }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            guard !loading else { return }
            // Save a moment after the pen lifts, not on every point; the drawing is turned into
            // data then, once, not on every change.
            pending?.cancel()
            pendingCanvas = canvasView
            pendingSave = onChange
            pending = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(600))
                // A few seconds at most, in case the end of a stroke is never reported.
                for _ in 0..<50 where self?.penDown == true && !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(100))
                }
                guard !Task.isCancelled else { return }
                self?.flush()
            }
        }

        /// Saves the waiting ink now (before Parse, a page turn, More, or leaving).
        func flush() {
            pending?.cancel()
            pending = nil
            guard let canvas = pendingCanvas, let save = pendingSave else { return }
            pendingCanvas = nil
            pendingSave = nil
            let data = canvas.drawing.dataRepresentation()
            lastIncoming = data
            save(data)
        }
    }
}
#endif

/// Paper with ruled lines and, when given a margin, the pink rule before it. Used by onboarding.
struct PaperBackground: View {
    var marginWidth: CGFloat = 0
    var lineHeight: CGFloat = 52
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Canvas { ctx, size in
            var y: CGFloat = 30 + lineHeight
            while y < size.height {
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(MiraTheme.Notebook.rule))
                y += lineHeight
            }
            if marginWidth > 0 {
                let x = size.width - marginWidth
                ctx.fill(Path(CGRect(x: x, y: 0, width: 1.5, height: size.height)), with: .color(MiraTheme.margin))
            }
        }
        .background(NotebookPaper.sheet(scheme))
        .allowsHitTesting(false)
    }
}


/// The turned-up corner of a page in Flip mode (prototype `.nb-curl`): it grows a little under
/// the pointer or a press, and turns to the next page, or makes a new one on the newest page.
struct PageCurl: View {
    var makesNew = false
    let action: () -> Void
    @State private var hover = false
    @State private var turns = 0
    var body: some View {
        Button { turns += 1; action() } label: {
            let side: CGFloat = hover ? 62 : 44
            UnevenRoundedRectangle(topLeadingRadius: 14)
                .fill(LinearGradient(stops: [
                    .init(color: .clear, location: 0.49),
                    .init(color: MiraTheme.line, location: 0.5),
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
        .accessibilityLabel(makesNew ? "New page" : "Next page")
    }
}
