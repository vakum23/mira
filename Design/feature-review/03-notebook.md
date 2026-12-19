# Notebook: designer review (visual consistency)

Code: Packages/MiraKit/Sources/MiraFeatures/Notebook/*. Paths below are relative to
Packages/MiraKit/Sources/MiraFeatures/ unless they start with Design/.

1. [High] In dark mode the page turns dark, but the ink, rules and marks keep their light-paper colours
   Where: Notebook/NotebookView.swift:285 (`.background(MiraTheme.cardWarm)` on the sheet), :332 and :373 (typed lines `Color.miraNavy`), :406 (rule `#EBE2D3`), :987 (holes `MiraTheme.paper`), :297 and :244/1034 (heading and margin notes `MiraTheme.accentInk`); also Library/LibraryView.swift:348-364 (`PageThumbnail` on `cardWarm` with navy lines). Prototype: Design/prototype/css/pages/library.css:795-805 ("dark theme: the notebook page stays a warm lit sheet").
   Now: with the Ink, Forest, Plum or Midnight theme, `cardWarm` turns dark (for example 0x242B26). Navy typed lines (#2E3A5A) are then nearly invisible on it. The ruled lines stay bright beige, and the heading and marks switch to the dark-theme accentInk (light amber). PencilKit also flips navy ink to a light colour in dark mode, so ink and typed lines on the same page end up in different colours. The Library page thumbnails have the same problem.
   Should: in dark mode the page, PageThumbnail and paper previews stay a lit sheet (#F3EBDD). Typed text and ink stay navy (#2E3A5A). The heading and pencil marks use #9A6420. Rules use #E2D7C4. The stamp uses #8A8070 on rgba(243,235,221,.9). Only the toolbar chrome goes dark. The canvas needs `overrideUserInterfaceStyle = .light` so PencilKit doesn't flip the ink. Source: prototype library.css:795-805.
   Tag: FIX
   Done: ✓ 004e903

2. [High] Toolbar and pop-over use fixed light-mode colours, so they don't follow dark mode or the themes
   Where: Notebook/NotebookView.swift:1316, 1339, 1356, 1393, 1406, 1445, 1448 (`Color(miraHex: "#5A5148")` for every bar icon, size dot and tool); :1010, 1018, 1023, 1067, 1241, 1595-1596, 1635, 1930, 1956-1960 (`Color(red: 60/255, green: 40/255, blue: 20/255)` dividers, borders and shadows); :1152 (popover shadow).
   Now: in dark mode the bar background (`MiraTheme.paper`) is dark, but the icons stay dark brown #5A5148, so the pen case, undo, redo and More are hard to see. The dividers and pop-over borders are brown at low opacity on dark too.
   Should: icons use a MiraTheme token that has a dark value. The prototype's dark `.nbt-b` and `.nbt-size i` are #CFC6B8 (library.css:797, 799), and `.nbt-dot` gets a white inset ring (library.css:817-818). Dividers and borders should use `MiraTheme.line`. Source: rule "Views use MiraTheme colours and fonts only"; prototype dark CSS.
   Tag: FIX
   Done: ✓ 004e903

3. [High] On iPhone, ruled rows have a fixed height, so long lines are cut off and Mira's notes overlap the next line
   Where: Notebook/NotebookView.swift:404 (`.frame(height: lh)` on every row), :333 (`.lineLimit(1)` on the line), :358-360 (iPhone `PencilNote` stacked under the line inside the same 44 pt row). Prototype: library.css:114-116 (`.nb-phone .nb-row { height: auto; min-height: var(--lh) }`, `.nb-phone .nb-hand { white-space: normal }`), library.js lineHTML (`nb-mk-in` rides under the line).
   Now: on iPhone a long line ends in "…". When a line has a note, the 26 pt hand plus the 16 pt note don't fit in 44 pt, so the note spills over the next ruled line.
   Should: on iPhone, rows grow (min height = line height), the writing wraps, and the note sits under its line inside the row, as in the prototype's phone layout.
   Tag: FIX
   Done: ✓ 004e903

4. [Medium] Handwritten lines and typed lines show Mira's marks in two different ways
   Where: Notebook/NotebookView.swift:419-438 (`inkMarks` puts "→ filed to" plus the note together in the margin), :1034-1045 (`MarginNote`, plain Text that can't be tapped), compared with :334-357 (typed lines: highlighter band, a tappable "→ where" mark beside the words, and the note on its own in the margin).
   Now: for ink, the "→ task · today" mark moves into the margin and merges with the note into one Caveat block. There is no highlighter behind the line and nothing opens the mark pop-over. For typed lines, the mark sits beside the words, has a highlighter, and opens the pop-over.
   Should: one treatment for both. The "→ where" mark goes beside the writing (at the end of the line's ink bounds) and opens the same MarkPopover. The margin holds only Mira's note, in the same `PencilNote` style. Source: prototype lineHTML (`nb-mk` beside the line plus `nb-mnote` in the margin) and the rule against styling the same thing two ways.
   Tag: FIX
   Done: ✓ 004e903

5. [Medium] "Written …" in the More sheet reads "1:48 Pm"
   Where: Notebook/NotebookView.swift:1687 (`NotebookView.stamp(page.createdAt).capitalized`)
   Now: `stamp()` returns "THU DEC 17 · 1:48 PM". `.capitalized` lowercases everything after each word's first letter, so the sheet shows "Written Thu Dec 17 · 1:48 Pm".
   Should: "Written Thu Dec 17 · 1:48 PM", which is the prototype's `stampOf` output (library.js nb-more). Format the date without uppercasing it, and uppercase only for the page stamp.
   Tag: FIX
   Done: ✓ 004e903

6. [Medium] Picking a colour for the Text tool does nothing visible
   Where: Notebook/NotebookView.swift:1500-1527 (the pop-over shows every ink for any tool but the eraser, Text included), :332 and :373 (typed lines are always `Color.miraNavy`); MiraDomain/Filing.swift:542 (`TextLine` has no colour). The bar hides the quick inks for Text (:1330), so the bar and the pop-over disagree.
   Now: with Text in hand, tapping the tool again offers 8 inks plus a custom colour. Picking one changes the pen's colour, but typed lines stay navy.
   Should: the bar and the pop-over agree, and no control does nothing. The simplest fix: the Text pop-over shows only the fonts (Sans, Serif, Hand), with no ink grid. If coloured text is wanted, as in the prototype, where text strokes carry `k.c`, that needs a stored colour per line. Source: rule "No button does nothing"; NotebookBar :1330.
   Tag: FIX (hide the inks); ASK-ASTRID if she wants coloured text
   Done: ✓ 004e903
   Held for astrid: coloured typed text (needs a stored colour per line)

7. [Medium] Text size per device doesn't follow the prototype for iPad portrait and iPhone
   Where: Notebook/NotebookView.swift:331 (hand `layout == .phone ? 26 : 31`), :331 and :372 (typed lines always 17.5 pt). Prototype library.css:60, 64, 116, 120, 123: hand 31 (padL and Mac), 29 (padP), 25 (phone); typed lines 17.5, but 15.5 on the phone.
   Now: iPad portrait uses the landscape 31 pt hand on its narrower 52 pt lines and 180 pt margin. iPhone uses 26 pt hand and 17.5 pt typed lines, so its typed lines and "Type a line onto the page…" are bigger than the prototype's.
   Should: put the sizes on `Layout`, next to lineHeight, gutter and margin: hand 31/29/25, typed 17.5/17.5/15.5, heading 36/36/29 (heading already matches).
   Tag: FIX
   Done: ✓ 004e903

8. [Medium] The mark pop-over is a fixed 400 pt wide, wider than an iPhone
   Where: Notebook/NotebookView.swift:1150 (`.frame(width: 400)`), placed with a 10 pt leading pad at :262. Prototype library.css:121 (`.nb-phone .nb-pop { left: 8px; right: 8px; width: auto }`).
   Now: on a 390 pt iPhone the pop-over runs off the right edge, cutting off the close button, the project dropdown and "Not a task".
   Should: on iPhone, inset 8 pt from each edge with flexible width. Keep 400 pt on iPad and Mac.
   Tag: FIX
   Done: ✓ 004e903

9. [Medium] The paper colours for the same papers are hard-coded five different ways
   Where: Notebook/NotebookView.swift:406 (rule #EBE2D3), :999-1018 (dots #D3C8B7, grid #EFE7DA), :1595 (PaperThumb #D9CDBB), :1930 (PaperBackground #EBE2D3); Notebook/ZoomBox.swift:25 (#D9CDBB); Library/LibraryView.swift:354 (PageThumbnail rule #E6DCCB); NotebookExtras.swift:188-196 (PDF paper #FBF8F2 and its own UIColors). MiraTheme already has `rule` and `ruleDot` tokens (MiraDesign/Theme.swift:22-23), but they aren't used here.
   Now: the ruled line in the More sheet preview, the zoom box, the Library thumbnail and the page are four different beiges. None of them is a theme token, so none follows dark mode (see 1).
   Should: one set of notebook paper tokens: page rule, dot, grid, and the lit-sheet colours from finding 1. The page, PaperThumb, PageThumbnail, ZoomBox, PaperBackground (onboarding) and the PDF all draw from them. Source: rule "Views use MiraTheme colours and fonts only".
   Tag: FIX
   Done: ✓ 853283d, 004e903

10. [Low] The exported PDF draws typed lines in Caveat, but the page shows them in the chosen typed font, and the PDF has no paper
    Where: Notebook/NotebookExtras.swift:193-197 (`UIFont(name: "Caveat", size: 20)` for every typed line), :188-190 (plain background); the doc comment at :170 says "its paper". The page uses `TypedFont.font(session.preferences.typedFont, …)` (NotebookView.swift:331).
    Now: a page of typed Inter lines exports as handwriting, on unruled paper.
    Should: the PDF looks like the page. That means the same typed font (Sans, Serif or Hand), the page's paper (lined, dotted or grid), and the heading in amber.
    Tag: FIX
    Done: ✓ 004e903

11. [Low] Notebook views set fonts with `Font.custom("Inter", …)` instead of the theme's font helpers
    Where: Notebook/NotebookView.swift:261, 1057, 1061, 1158, 1274, 1387, 1605, 1622, 1688, 1695, 1750, 1776, 1788.
    Now: the same Inter sizes are built by hand, while nearby lines of the same sheets use `MiraTheme.Fonts.inter(…)`. In the More sheet, "Paper for this page" is hand-built but the paper labels use the theme. Some calls pass `relativeTo: .body` and others `.footnote`, so they grow differently with large text.
    Should: use `MiraTheme.Fonts.inter`, `.meta` and `.callout` (Theme.swift:86-101) so text scales the same way across the app. Source: CLAUDE.md "Views use MiraTheme colours and fonts only".
    Tag: FIX
    Done: ✓ 004e903

12. [Low] The size dots disappear from the bar in iPad portrait
    Where: Notebook/NotebookView.swift:1338 (`if ink.hasSize && layout != .padP`). Prototype library.js nbBar: in portrait only the marks toggle is dropped (`ctx.isPadP ? '' : marksB`); the size dots stay (Design/prototype-shots padP-mid-_notebook.png).
    Now: in portrait, changing size takes two taps (tap the tool, then use the pop-over).
    Should: keep the three size presets in the portrait bar, as in the prototype. If space is tight, shrink the tool tiles (33 pt is already used for padP).
    Tag: FIX
    Done: ✓ 004e903

13. [Low] The "% · Fit page" zoom pill is styled on its own
    Where: Notebook/NotebookView.swift:118-129 (hand-built capsule with `.shadow(color: .black.opacity(0.08))`).
    Now: a pure black shadow and a one-off capsule. Every other floating control on this screen (FiledChip, ToolPopover, MarkPopover) uses the warm brown shadow, and the app has `MiraButtonStyle(kind: .soft, small: true)` and `miraCardShadow()`.
    Should: use the shared small button style and card shadow so it matches the other floating controls.
    Tag: FIX
    Done: ✓ 004e903

Checked and consistent (not reported): line height, gutter and margin per device (54/52/44, 74/58/16, 250/180/270/0); holes on iPad and Mac, none on iPhone; stamp; heading with amber underline; breathing dot on unread lines; Parse pill → "Parsed"; filed chip with Undo; page curl in Flip mode; one Pen button with Fountain, Brush, Pencil and Ballpoint in a row, point sizes and presets (astrid, Dec 18); colour wheel plus hex; paper previews in More.
Side note: Design/feedback/2026-12-18-ipad/README.md says "no separate Fountain/Brush category", but the brief and code comments say "one Pen button with the nibs in a row". The code follows the brief. Worth confirming that this is what astrid meant.
# Notebook: UI expert review (interaction and states)

Lens: Pencil vs finger, keyboard, undo/redo, erasing, the parse review, empty, long and many pages, rotation,
Dynamic Type, VoiceOver, and buttons that do nothing. Code paths are under `Packages/MiraKit/Sources/`, and
`NotebookView.swift` means `MiraFeatures/Notebook/NotebookView.swift`. Prototype paths are under
`Design/prototype/`. Every finding was checked in the source. Items already ticked in `Design/audit/*` are not
repeated. Erasing a parsed line is consistent everywhere: `setDrawing` marks the line erased and every reader
uses `shownLines`, so that part is not a finding.

1. [High] Ink Undo/Redo carries over from one page to the next
   Where: NotebookView.swift:41 (one `PKCanvasView` for every page), :152 (`.onChange(of: pageID) { readUndo() }` only re-reads the state), :547-566 (`canvas.undoManager?.undo()`), :1876-1881 (a new page's ink is swapped into the same canvas, and the undo stack is never cleared). Prototype: js/pages/library.js:195, :440-441 (`V.strokes[V.page]` and `V.redo[V.page]`, one undo stack per page).
   Now: write on page 14, flip to page 13, and Undo is still on. Tapping it runs page 14's stroke actions against page 13's drawing. A page you have just opened shows Undo as available, which undoes the qa-log fix ("off until there's ink to undo").
   Should: each page has its own ink undo. At minimum, clear the canvas's undo actions when the page changes and when a drawing is loaded, so Undo and Redo start off on every page you open. Source: prototype (per-page stacks), qa-log.md:67.
   Tag: FIX
   Done: ✓ 004e903

2. [High] Typed lines, spoken lines, zoom-box writing and lasso deletes can't be undone from the bar
   Where: NotebookView.swift:501 (`_ = session.commands.appendLine(...)` throws the Undo away), :165 (the same for spoken lines), ZoomBox.swift:67 (`canvas.drawing.append`, set from code, so nothing is registered on the page canvas), NotebookExtras.swift:282-285 (lasso delete: Undo only on the toast). The zoom box's own `PKCanvasView` (ZoomBox.swift:16) registers its strokes on the same window undo manager, and the box is then cleared (:68). After writing in the box, the bar's Undo acts on the box's cleared strokes, not on the page.
   Now: a typed or spoken line has no undo of any kind, and typed lines have no edit or delete anywhere in the notebook either. Words written in the zoom box can't be taken back with Undo. Lasso Delete can only be undone during the toast's few seconds.
   Should: every change returns an Undo that is offered (CLAUDE.md, README "One write path"). In the prototype, typed text is a stroke on the page's stack (library.js:370), so the bar's Undo and Redo remove it like ink. Route all four through the page's undo, or at least show the toast Undo for typed and spoken lines.
   Tag: FIX
   Done: ✓ 853283d, 004e903

3. [High] Turning the iPad moves the ink off its lines
   Where: NotebookView.swift:586-607 (line height 54 in landscape and 52 in portrait, gutter 74 vs 58, margin 250 vs 180). InkCanvas loads the stored `PKDrawing` as it is, with no transform (:1867, :1880). The zoom box takes its line, gutter and right edge from the layout when it opens (:461-469) and keeps them after a turn. Reading uses a third value: `lineHeight: 52` (:788).
   Now: ink is stored in page points, but the rules move 2 pt per row when the iPad turns. Writing on row 15 in landscape sits about 30 pt (more than half a line) off its rule in portrait. Ink near the right edge in landscape ends up under the portrait margin rule and its notes. With the zoom box open, a turn keeps writing into the landscape coordinates.
   Should: ink stays on its line in both orientations (the brief's lens for this review). Use one line height and gutter for iPad pages in both orientations, or store ink in a page space and scale it to the current layout. Then use that same value in `PageParser.grouped` and recompute the zoom box on a turn. The prototype uses 54/52 (library.js:143), but it never keeps real ink across a turn, so astrid's rule wins here.
   Tag: FIX
   Done: ✓ 004e903

4. [High] On iPad, Mira's marks can't be tapped while writing, and handwritten lines have no mark to tap
   Where: NotebookView.swift:213-229 (`InkCanvas` sits above the rows in the ZStack and takes hits unless the Text or Lasso tool is in hand). The typed-line mark buttons at :338-355 sit under it. NotebookExtras.swift:226 (the lasso layer also covers the page). Handwritten lines get only `MarginNote` text, not a button (:242-247, :1034-1045). The pop-over is placed by typed-line index (:253).
   Now: with the pen in hand (the normal state on iPad), tapping "→ Task" beside a typed line hits the canvas and does nothing. For lines written in ink, which are most lines on iPad, the margin shows "→ Task" but nothing opens the As / When / Project / Undo / Not a task pop-over. A handwritten line's filing can't be changed or undone from the page. VoiceOver reads the margin notes ("→ Task") with no line text, and nothing on the page says what was written.
   Should: every filed line's mark opens the pop-over (prototype library.js:220 `nb-mk` with `data-action="nb.pop"` on every line, and ipad-gaps 2.5). Put the marks and margin notes above the canvas and make them hit-testable, and make an ink line's margin note the same button as a typed line's mark. Give each ink line an accessibility element: what Mira read, then where it went.
   Tag: FIX
   Done: ✓ 004e903

5. [High] Today's first page starts on dotted paper after showing lined paper
   Where: MiraDomain/Filing.swift:376-381 (`page(for:)` makes `Page(day:)` and never sets the paper), MiraModel/Library.swift:270 (`paper = "dot"` by default). Callers: NotebookView.swift:216 (first stroke), :499 (first typed line), :163 (first spoken line). By contrast, `newPage` uses the preference (:491), and the empty state draws `page?.paper ?? "lined"` (:200, :204).
   Now: on a day with no page you see lined paper and start writing. About 600 ms after the first stroke, the page is saved and the paper switches to dots under your writing. "Use for new pages" and Settings › Notebook paper (default Lined, Preferences.swift:39) never apply to the page Mira makes for you each day.
   Should: every new page uses `session.preferences.paper`, matching what the empty page showed. Source: ipad-gaps 2.3 (lined by default) and the More sheet's own "New pages use this paper".
   Tag: FIX
   Done: ✓ 853283d

6. [Medium] The Text tool types at the top of the page, not where you tap
   Where: NotebookView.swift:229 (the canvas ignores taps with the Text tool), :294 and :199 (a "Type a line…" row is inserted after the typed lines, at a fixed spot), :369-382. Prototype: library.js:332 and :366-373 (`textAt`: an input opens where you tap, in the current colour and size, and the text becomes a stroke on the page).
   Now: choose Text and tap anywhere. Nothing happens where you tapped, and a field appears near the top of the page. That is often on top of handwriting already in those rows, because typed rows don't know where the ink is. The colour dots and sizes stay in the bar but don't apply to typed text (it is always navy, :332).
   Should: text goes where you tap, in the current ink, and can be undone, as in the prototype. If Mira keeps text as page lines rather than strokes, that changes the prototype's flow, so it would go to astrid.
   Tag: FIX
   Partly: with the Text tool, tapping the page now opens the line to type on (004e903). Not done: text where you tap needs a stored place for each typed line, a change to how pages are stored; held for astrid

7. [Medium] The parse review can't set the day or the project
   Where: NotebookExtras.swift:104-115 (only kind chips are editable; the day and project show as passive `Chip(..., kind: .suggested)`). Prototype: library.js:599 (each row has When and Project you can change) and :605-606.
   Now: if Mira read the wrong day or project, the only way to change it is to retype the words and hope the re-read (:126-135) picks them up. You can't clear a day, choose Anytime or pick a project.
   Should: each row gets a When field (the shared `DayPicker` with "Anytime" as None, per the dates rule) and a Project dropdown, as `MarkPopover` already has (NotebookView.swift:1104-1124). Source: prototype and astrid's Dec 18 "editable review of everything Mira read".
   Tag: FIX
   Done: ✓ 004e903

8. [Medium] The line pop-over and the parse review offer different choices for the same line
   Where: NotebookView.swift:1097 (pop-over "As": Task, Event, Note) vs NotebookExtras.swift:42-44 (review: Task, Event, Note, Habit, Inbox). Prototype pop-over: library.js:229 (Task, Event, Note, Inbox).
   Now: a line can be sent to Inbox before filing, but once it is filed, it can't be sent back to Inbox from the page. And Habit exists in one place but not the other.
   Should: one set of choices for the line in both places. The prototype pop-over has Inbox at least.
   Tag: FIX
   Done: ✓ 853283d, 004e903

9. [Medium] Long lines are cut off, and large text spills off the ruled rows
   Where: NotebookView.swift:333 (`.lineLimit(1)` on every text line), :304 (heading), :404 (`.frame(height: lh)` on every row). Fonts scale with Dynamic Type (`relativeTo: .body`, Theme.swift:106, NotebookView.swift:1622). Bar and chip heights are fixed (:1228 bar 46, :1065 chip 32, :1390 Parse 30). Prototype: css/pages/library.css:621-627 ("handwriting always wraps inside the paper": `.nb-row { min-height }`, `.nb-hand { white-space: normal }`).
   Now: a long typed or read line ends in "…", which matters most on iPhone where all lines are typed. With large text, the 31 pt Caveat and 17.5 pt Inter grow past the 44 to 54 pt rows and run into the row above. The bar's title and the Parse pill overflow their fixed heights.
   Should: rows grow and lines wrap, as in the prototype, and the bar and chip grow with the text. On iPad, wrapping has to stay clear of the ink grid (finding 3). Typed rows above the ink could grow by whole rows.
   Tag: FIX
   Done: ✓ 004e903

10. [Medium] The line pop-over is cut off on iPhone
    Where: NotebookView.swift:1150 (`.frame(width: 400)`), placed inside the page's ZStack (:249-256), which is clipped by `.clipShape` (:286). Prototype: css/pages/library.css:99 (`.nb-pop { width: 400px; max-width: calc(100% - 24px) }`).
    Now: on a phone, the page is about 343 pt wide, so the right side of the pop-over (Close ✕, project dropdown, Not a task) is clipped off. On a line near the bottom of the page, its lower rows are clipped too.
    Should: cap the width at the page width minus 24, as the prototype does, and keep it inside the page vertically.
    Tag: FIX
    Done: ✓ 004e903

11. [Medium] A page you type never gets a heading
    Where: MiraDomain/Filing.swift:552-554 (the heading is a line starting with "# "), :504-514 (`appendLine` never writes one). Only the sample world sets one (MiraPreviewData/PreviewWorld.swift:370). Prototype: library.js:460 (the first line typed on an empty page becomes `pg.head`).
    Now: the heading row with the amber underline is always empty on your own pages, and the first typed line becomes an ordinary line.
    Should: the first line on an empty page becomes the heading, as in the prototype.
    Tag: FIX
    Done: ✓ 853283d

12. [Medium] "Scroll" changes nothing but the corner, and a page can't hold more than about 20 lines of ink
    Where: NotebookView.swift:191 (the blank-row count is the same in both modes), :283 (Scroll only hides the curl), :1737-1739, Settings/SettingsView.swift:771. Canvas: :1865 (`isScrollEnabled = false`), so the ink area is exactly the drawn rows. Prototype: library.js:246 (`mode === 'scroll' ? 22 : …`).
    Now: switching Pages to Scroll gives the same page with the curl gone. On iPad you can't write below the last row; the page never grows, so a long page of handwriting has to be split across pages by hand.
    Should: Scroll gives the longer page the prototype has, and ideally grows as you write near the bottom. Otherwise the setting does next to nothing.
    Tag: FIX
    Done: ✓ 004e903

13. [Medium] The zoom box can write off the page
    Where: MiraCore/ZoomTrack.swift:46-49 (`newLine` only adds a line height) and :33-39 (`back` subtracts one), with no top or bottom limit. ZoomBox.swift:64-67 (it appends ink at `track.y` wherever that is).
    Now: keep writing past the last row, or tap Back on the first line, and the window moves below the page or up into the heading and stamp. Ink lands where the clipped page doesn't show it.
    Should: the window stops at the first writing row and the last row (or the page grows, finding 12).
    Tag: FIX
    Done: ✓ 853283d

14. [Medium] "Open the page" from Calendar opens today's page instead of that day's page
    Where: Calendar/CalendarPages.swift:337 ("Open the page") and :389 ("Page →") call `openPlace(.notebook)` with no page. NotebookView.swift:54 (`init(startDay:)` has an empty body and ignores its argument).
    Now: on Dec 10's day view, you read that page's lines, tap "Open the page" and land on today's page.
    Should: open the page for that day (call-out 9: "Mira opens the Notebook"; the button's own words say "the page"). Pass the page id or the day through to `NotebookView`.
    Tag: FIX
    Done: ✓ 004e903

15. [Low] Smaller interaction and VoiceOver gaps
    Where and now:
    - NotebookView.swift:110-116: while the pen pop-over is open, a clear layer covers the page. The first Pencil stroke only closes the pop-over and leaves no ink. The prototype closes the pop-over and keeps the stroke (library.js:336).
    - NotebookExtras.swift:226: with Lasso in hand, a finger drag draws a lasso, so a finger can't scroll the page. With the pen, a finger scrolls (:1864-1865).
    - NotebookView.swift:1430: every ink dot is read as "Colour", so VoiceOver users can't tell them apart.
    - ProtoKit.swift:520: the "not parsed" dot is hidden from VoiceOver, and nothing else says a line isn't parsed (the prototype's dot has the title "Not parsed yet").
    - NotebookView.swift:1967 and :487: the page curl says "Next page" but makes a new page on the newest page.
    Should: start the stroke as the pop-over closes; let a finger scroll in Lasso mode (Pencil only, as for ink); name the colours; label unparsed lines; label the curl "New page" when it will make one.
    Tag: FIX
    Done: ✓ 004e903
# Notebook: software architect review (Dec 19)

Lens: structure. Covers how ink and pages are stored, the write path and Undo, the link between strokes and parsed lines, autosave, main-thread work, CloudKit, layering and tests.
Paths are under Packages/MiraKit/Sources unless they say otherwise.

1. [High] Ink written over an erased line brings back the old words and the new writing is never parsed
   Where: MiraDomain/Filing.swift:426-433 (markErased), MiraCore/InkCoverage.swift:8-22, MiraFeatures/Notebook/NotebookView.swift:737-748 (PageParser.read filters)
   Now: an erased line is only marked as erased (`bounds.erasedAt`). The link to its ink is a rectangle, not stroke identity. Say she erases "call mom" and writes "buy milk" in the same place. markErased sees strokes covering that rectangle again and clears `erasedAt`, so "call mom" is back in shownLines, search, From your page and the margin mark. On Parse, read() drops any ink whose bounds overlap a shown line (`filedAt`), so "buy milk" is never offered. resolveErased(keep:) (MiraDomain/InboxErased.swift:24) leaves the same line behind with no item.
   Should: new ink in an erased line's place must not bring that line back. Keep a line erased for good once erased, unless canvas Undo restores the same strokes (match on stroke identity or a hash of the strokes, not on area). Parse should then read the new ink. Rule: "erased writing is left out everywhere" (Filing.swift:573 doc). Add a domain test: erase, write different words in the same place, run markErased, then Parse.
   Tag: FIX
   Done: ✓ 853283d

2. [High] Canvas undo and lasso undo carry across pages and overwrite the page now on show
   Where: NotebookView.swift:41 (one shared PKCanvasView), :152 (only reads undo state on page change), :1877-1881 (a new page is loaded into the same canvas); NotebookExtras.swift:279-285 (the lasso Undo captures `canvas` and the old drawing)
   Now: one PKCanvasView is reused for every page, and its undoManager is never cleared on a page turn (nothing calls `removeAllActions`). After a turn, the bar's Undo is still on. Tapping it replays the previous page's strokes onto this page's canvas, and the 600 ms autosave writes them into this page (`setDrawing`). The lasso's toast Undo does the same thing: `canvas.drawing = before` puts the old page's whole drawing on whichever page is open.
   Should: clear the canvas undo stack when the page changes, or give each page its own canvas. Scope the lasso Undo to its page: go through a Command (`replaceDrawing(_:on:)` already returns an Undo) instead of writing to the view. Rule: every data change goes through Commands with an Undo.
   Tag: FIX
   Done: ✓ 004e903

3. [High] Pages written on iPad show no handwriting on iPhone or Mac
   Where: NotebookView.swift:213-216 (`InkCanvas` only `if Device.isPad`), :449-456 (strokeBounds returns [] when PencilKit/iOS is missing), :424-429 (inkMarks then drops every handwritten mark); compare MiraFeatures/Library/LibraryView.swift PageThumbnail (it shows the handwritten lines' words)
   Now: `page.drawing` syncs to every device but is only drawn on iPad. On iPhone, a page written by hand opens blank apart from typed lines, while its Library thumbnail shows the words. On Mac the margin marks for ink lines are dropped too, because stroke bounds are always empty there. Two screens show the same page two different ways.
   Should: draw the ink read-only on iPhone and Mac. PKDrawing and `image(from:scale:)` exist on macOS, so this is possible. Compute stroke bounds on every platform. Prototype: the same page, with her handwriting, on every device (`library.js` paperHTML; all-gaps D.2 "Page: same as iPad").
   Tag: FIX
   Done: ✓ 004e903

4. [High] Parse can run before the last stroke is saved
   Where: NotebookView.swift:1905-1916 (600 ms debounce, never flushed), :509-525 (parse reads `page.drawing`)
   Now: ink is saved 600 ms after the pen lifts. If she taps Parse sooner, PageParser reads the drawing without the last stroke. When the pending save lands, `updatedAt` moves past `parsedAt` and Parse's dot comes back. The same window loses the last stroke from a page turn's thumbnail and from the PDF export. Nothing flushes the pending save on Parse, page turn, leaving the Notebook or the app going to the background.
   Should: flush the pending save straight away before Parse, flip, More (PDF) and onDisappear or scene background. For example, the coordinator exposes `flush()`, and parse() reads from the canvas when one is live.
   Tag: FIX
   Done: ✓ 004e903

5. [Medium] A page changes paper from a view, bypassing Commands
   Where: NotebookView.swift:1764-1770 (NotebookMoreSheet.setPaper)
   Now: the view sets `page.paper` and calls `c.context.save()` inside a closure it writes itself, and builds its own Undo there. That is a model change made from a view.
   Should: add `Commands.setPaper(_:on:) -> Undo` and call `session.perform { $0.setPaper(id, on: page) }`. Rule: CLAUDE.md "All data changes go through MiraDomain/Commands.swift… Never mutate models from a view."
   Tag: FIX
   Done: ✓ 853283d

6. [Medium] Pages made by writing or typing ignore the default paper, and paper has two spellings
   Where: MiraDomain/Filing.swift:376-382 (`page(for:)` → `Page(day:)`), MiraModel/Library.swift:270 (`paper = "dot"`), NotebookView.swift:491 (newPage passes the preference), :194/:342 (view falls back to "lined"), MiraDesign/Preferences.swift:15/39 (default `.lined`, id "dotted"), NotebookView.swift:1005/1640/1699 (matches both "dot" and "dotted")
   Now: today's page shows as lined before it exists (the fallback is "lined"). The first stroke, typed line or spoken line then creates it through `page(for:)`, which takes the model default "dot". So the paper changes under her pen, whatever her setting. Only "+ New page" uses the preference. The stored value is "dot" in one place and "dotted" in another, and three views each check for both.
   Should: `page(for:)` takes the paper the same way `newPage` does, and the feature passes `preferences.paper.pageID`. Settle on one id ("dotted") with a migration, or one shared mapping, and drop the ad-hoc checks for both spellings.
   Tag: FIX
   Done: ✓ 853283d

7. [Medium] Lines added by typing or speaking get no Undo, and Notebook and Library undo a parse in different ways
   Where: NotebookView.swift:165 and :501 (`_ = session.commands.appendLine`), :526-545 (the parse Undo lives only in the chip, as `lastParse`); compare LibraryView.swift:256-258 (`session.show(undo)`)
   Now: appendLine returns an Undo and both callers throw it away, so a typed or spoken line can't be taken back (and there is no command to remove a typed line at all). In the Notebook, a parse's Undo is held in view state behind the "Filed 6" chip and is gone after 5.2 s. It never reaches the toast or `tracked()`. The same Parse started from the Library puts its Undo on the toast.
   Should: send both through `session.perform` or `session.show`, so the toast and the action history offer them the same way. Keep the chip as a second way in if the prototype wants it. Rule: "every command returns an Undo that the toast offers" (README).
   Tag: FIX
   Done: ✓ 004e903

8. [Medium] Parse logic lives in the UI layer and is written out twice
   Where: NotebookView.swift:719-815 (PageParser, InkReader in MiraFeatures); NotebookView.swift:509-525 against LibraryView.swift:316-329 (the read, review and markRead flow written out twice); NotebookView.swift:793-815 (customWords and parseContext each fetch Person straight from `session.commands.context`); MiraParse/Refiner.swift:41 (`ParsePipeline.parse`, a third version of rules then model, without the time limit)
   Now: the ordering, filtering of already-filed lines, grouping, refining and time limits are in a SwiftUI feature file. Nothing in the Linux test target can reach them, so none of it has a test. Person is fetched by hand three times (twice here, once in Filing.swift:50) instead of through a Query.
   Should: move PageParser (minus PencilKit rendering) into MiraParse or MiraDomain behind a protocol for the ink reader. Add `Queries.people()`. Give both screens one `session.parse(page)` entry point. README layering: "Features → Design / Services → Domain".
   Tag: FIX
   Done: ✓ 853283d, 004e903

9. [Medium] Heavy ink work runs on the main thread, some of it on every redraw
   Where: NotebookView.swift:624 (`@MainActor enum InkReader`, rendering each row at up to 5×), :424/:463 (strokeBounds decodes the PKDrawing inside `body`, cached by comparing the whole Data), :1877 (`view.drawing.dataRepresentation()` in updateUIView), :1908 (the full drawing is serialised on every change, before the debounce), :1744 (`PagePDF.make(page)` builds and writes a PDF file inside the More sheet's `body`), MiraDomain/Filing.swift:390 (`page.drawing != data` reads the external-storage blob back to compare)
   Now: long pages cost whole-blob encode, decode and compare on the main actor several times per stroke and per SwiftUI pass, including every frame of a pinch while a save is pending. Opening More renders a PDF on every body pass.
   Should: render and recognise rows off the main actor, since PKDrawing and the images are Sendable value types. Cache stroke bounds per page id and drawing revision, not by comparing bytes. Make the PDF on tap, as a ShareLink with a preview or a lazy `Transferable`. Source: the architect brief (main-thread heavy work). Keep any work moved off the main actor away from SwiftData models (qa-log.md:96: a crash from measuring off the main thread).
   Tag: FIX
   Done: ✓ 004e903

10. [Medium] Ink coordinates are tied to the layout, so writing slips off the rules when the iPad turns
   Where: NotebookView.swift:586-607 (lineHeight 54 landscape and 52 portrait; gutter 74 and 58), :215 (canvas in page points, never scaled), :788 (LineGrouper is fixed at `lineHeight: 52`)
   Now: PKDrawing is stored in absolute points. Ink written on line 10 in landscape (y ≈ 570) sits about 20 pt off line 10 in portrait (y ≈ 550), and the gutter shifts 16 pt. Margin marks follow the stroke bounds, so they drift too. The line grouper uses 52 on every layout.
   Should: store ink in a page coordinate space that doesn't change: one line height and width for the page, scaled with a transform when drawn and when ink comes in. Or keep the iPad line height the same in both orientations. Pass the layout's line height to LineGrouper. Prototype: ruled lines `--lh` differ per device, so scale the ink rather than change the rules.
   Tag: FIX
   Done: ✓ 004e903

11. [Medium] Unfiling a line orphans its CaptureLine instead of deleting it
   Where: MiraDomain/Filing.swift:461-480 (`line.page = nil`, the entry is soft-deleted)
   Now: the line's row stays in the store (and in CloudKit) with no page, still linked to the deleted entry. The ink stays, so the next Parse reads the line again and makes a new entry. Restoring the old entry from Trash then gives two items for one line. The restored one's `sourceLine` points at a line with no page, so links back to the page break.
   Should: delete the CaptureLine (Undo inserts it again) or keep it on the page with an "unfiled" state. Trash restore should not make a duplicate of a line that was parsed again. Add a domain test, since unfile has none.
   Tag: FIX
   Done: ✓ 853283d

12. [Medium] The view re-works out erasing that the Command already stored
   Where: NotebookView.swift:419-438 (inkMarks calls `InkCoverage.stillWritten` again), against Filing.swift:426-433 (markErased stores `erasedAt`)
   Now: the margin marks decide again from the live strokes whether each line is still written. Shown lines, search and From your page read the stored `isErased`. The two can disagree, for example on Mac (strokes are empty there) or before the 600 ms save. Then the margin shows nothing while Today still quotes the line.
   Should: inkMarks reads `page.shownLines` and `isErased` only. One source of truth.
   Tag: FIX
   Done: ✓ 004e903

13. [Low] The erased mark is stored inside a JSON blob, so the Inbox decodes every line to find it
   Where: MiraModel/Library.swift:288/305-308 (`boundsData` blob holds `erasedAt`), MiraDomain/InboxErased.swift:9-14 (fetches every CaptureLine that has bounds and decodes each)
   Now: `erasedAt` can't be used in a predicate. erasedButOpen loads and decodes every handwritten line ever parsed, each time the Inbox asks.
   Should: promote `erasedAt: Date?` to its own stored property, optional for CloudKit, in a new VersionedSchema (V6) with a stage that copies it out of the blob. Then use a predicate. Rule: schema changes need a new VersionedSchema.
   Tag: FIX
   Not done: needs a new VersionedSchema (V6) and migration stage; held for the owner, per the brief (no schema changes in this pass)

14. [Low] Typed lines are matched to their parse by text, so repeated or matching words merge
   Where: Filing.swift:567-569 (`capture(for:)` matches the first line with the same text and no bounds), Filing.swift:46/57 and NotebookView.swift:737-739 (filed lines are skipped by lowercased text)
   Now: two typed "call mom" lines share one capture. Mark, highlight and pop-over all show the first one, and the second is counted as skipped and never filed. A typed line with the same words as a handwritten line already filed is skipped too.
   Should: give typed lines a stable identity (their index or an id stored per line) and match on that. Use the text only to skip a line that is unchanged in the same place.
   Tag: FIX
   Done: ✓ 853283d

15. [Low] Three ink paths, three kinds of undo
   Where: ZoomBox.swift:67 (`canvas.drawing.append`), NotebookExtras.swift:282 (lasso sets `canvas.drawing`), the pen strokes (canvas undoManager); NotebookView.swift:1139-1143 ("Not a task" calls `session.commands.refile` directly while the rows above it use `session.perform`)
   Now: ink from the zoom box goes onto the page in code, so the bar's Undo can't take it back (PKCanvasView keeps no undo step for a drawing set in code). Lasso delete is undone only from the toast. Pen strokes use the bar. In the pop-over, one button skips `perform` and builds its own toast Undo.
   Should: one undo route for ink. Register zoom-box commits and lasso deletes with the canvas undoManager (or route all three through a Command), and use `session.perform` for "Not a task".
   Tag: FIX
   Done: ✓ 004e903

Missing tests (MiraDomainTests): unfile and its Undo, writing over erased ink (item 1), `page(for:)` paper default (item 6), typed lines that repeat (item 14), and the PageParser filters once they move out of MiraFeatures (item 8).
