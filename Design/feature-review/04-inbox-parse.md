# Inbox and Parse: designer review (visual consistency)

Code: Packages/MiraKit/Sources/. Inbox = MiraFeatures/Inbox/InboxView.swift; parse review =
MiraFeatures/Notebook/NotebookExtras.swift (ParseReviewSheet); capture sheets =
MiraFeatures/Root/CaptureSheets.swift. Prototype: Design/prototype/js/pages/system.js:108-240
(Inbox), css/pages/system.css:22-107, 567-622; js/pages/library.js:593-616 (parse-review);
js/sheets/edit-capture.js:165-215 (voice, photo). Shots: /mnt/project-files/prototype-audit/shots/
{phone,padP,padL,mac}-mid-_inbox.png.
The parse review's title and button ("Here's what I found", "Add to Mira") come from astrid
(Design/feedback/2026-12-18-ipad/README.md:18), so I haven't flagged them. The "Mira did" card in
Inbox is also agreed (Design/feedback/smarter-mira.md:15).

1. [High] Handwriting in Inbox and the parse review stays fixed navy in dark mode
   Where: MiraFeatures/Inbox/InboxView.swift:276 (not-sure line), :187 (duplicate "New"), :210 (illegible scribble), :496 and :512 (Unsorted lines and note); MiraFeatures/Notebook/NotebookExtras.swift:101 (review TextField); MiraFeatures/Root/CaptureSheets.swift:345 (photo sticky). All use `Color.miraNavy` (MiraDesign/ProtoKit.swift:502, a constant). The dashed "suggested" chip border is a hard-coded #CDBFAA too (MiraDesign/Components.swift:140). Prototype: css/pages/system.css:22-23 and :66-67.
   Now: on a dark theme, `MiraTheme.card` goes dark, but her lines and the scribble stay #2E3A5A, so they almost disappear. This hits every Inbox card that shows handwriting, plus the review sheet.
   Should: in dark mode, handwriting and the scribble use #B9C7EA (prototype `[data-theme="dark"] .sy-ink`, `.sy-scrib path`). Add a MiraTheme hand-ink token with a light and a dark value, and use it wherever the user's writing appears on a card. The notebook page itself is the one exception: it stays a lit sheet (see notebook-designer #1). The suggested-chip border also needs a token. Source: prototype dark CSS; rule "Views use MiraTheme colours and fonts only".
   Tag: FIX
   Done: ✓ e644420 eaae634 (handInk token; Color.miraNavy now reads it, so the parse review follows)

2. [High] On iPhone, Inbox shows every card in a long list instead of the prototype's one-card stack
   Where: InboxView.swift:64-70 (compact: `SectionTabs` then `waitingList`, the same full list as on iPad), :37-51 ("N waiting" subtitle and "Accept every guess" in the header on every device). Prototype: system.js:166-172 `inboxStack`, :193-196; shot phone-mid-_inbox.png.
   Now: Waiting shows every card at full size, one under another. The header keeps the "6 waiting" subtitle and puts "Accept every guess" at the top right, next to the title.
   Should: the top card is shown in full, with a stacked-card edge under it. The others follow as short "next up" rows (kind kicker plus the line, with a ›; tapping a row brings that card to the top). Show 3 rows, then "+N more". "✓ Accept every guess" is a soft button under the list. The phone header is only "‹ Today" and "Inbox", with no "N waiting" (the tab already carries the count). Source: prototype phone layout.
   Tag: FIX
   Done: ✓ eaae634

3. [High] The erased-line card doesn't look or act like the other Inbox cards
   Where: InboxView.swift:526-545 (`ErasedCard` uses the generic `Card`); compare InboxCard :160-170, 240-246. Prototype: system.js:116, 122-124, 140-141; shots padL/mac "ERASED LINE".
   Now: the kicker reads "ERASED FROM YOUR PAGE" in faint grey, while every other card has an accent-ink kicker. There's no "✎ from today's page" source and no × to delete. The copy reads "You rubbed this out, but its task “…” is still here." The buttons are "Delete the task too" (dark, first) and "Keep the task" (ghost). The card padding, radius and shadow come from `Card`, not from the Inbox cards.
   Should: use the same card shell as InboxCard: accent-ink kicker "ERASED LINE", source with the pencil icon, and the × at the top right. Her line is struck through in the pencil colour. The copy is "This was erased from your page. Delete its task too?" Buttons: "Keep the task" (ghost) first, then "Delete the task" (danger; `MiraButtonStyle` already has `.danger`, Toast.swift:193). Source: prototype; rule against styling the same thing two ways.
   Tag: FIX
   Done: ✓ eaae634

4. [Medium] The card's left bar marks position, not type, and the card ignores the shared shadow
   Where: InboxView.swift:242-244 (a 3 pt accent bar only `if first`), :245 (shadow `Color(red: 0.35, green: 0.24, blue: 0.08)`); prototype css/pages/system.css:40-43.
   Now: whichever card happens to be first gets an amber bar, and no other card gets a bar. If an illegible or duplicate card is first, it gets the "unsure" amber. While the change drawer is open, the card isn't marked. The shadow colour is hard-coded instead of `miraCardShadow()` (Components.swift:22).
   Should: every Inbox card has a 3 pt bar inset 14 pt top and bottom. The bar is `MiraTheme.line` by default and `accent2` for "Not sure how to file". A card with its drawer open gets a 1.5 pt `accent2` ring (`.sy-ib.editing`). Use `miraCardShadow()`, so the shadow follows dark mode. Source: prototype system.css:41-43; rule "MiraTheme colours only".
   Tag: FIX
   Done: ✓ eaae634

5. [Medium] Mira's guess and the item type look different in Inbox, the parse review and the capture sheets
   Where: InboxView.swift:280-292 (hand-drawn guess chip: 26 pt, Inter 12.5 ink, faint dashed border, its own 6 pt dot or 10 pt square, so a note or habit guess shows the task square), :356-366 (hand-built 26 pt choice chips, ink fill); NotebookExtras.swift:105-117 (`ChipButton` 21 pt Inter 11 semibold for the type; the guess split into separate `Chip(.suggested)` day and project chips in `sub` colour with no type glyph); CaptureSheets.swift:21 (`glyph` is only event or task), :76 (voice: the guess as Caveat accentInk text), :222-225 (photo: the guess as an Inter `sub` line). Prototype: system.js:111 `guessTag` (glyph per type: event, habit, routine for note, task), edit-capture.js:176 (voice: glyph, title, then chips).
   Now: the same "task · Fri · social club" guess is drawn four ways across Inbox, the review, voice and photo. The type choice is drawn two ways, at two sizes, in Inbox and the review. `KindGlyph` already has habit and routine (ProtoKit.swift:175-204), but Inbox and the capture sheets don't use it.
   Should: one shared `GuessChip` in MiraDesign (dashed, `KindGlyph` by type, "type · when · project") for Inbox, the review, voice and photo. Use `ChipButton` for the type choice in both Inbox and the review. `CapturedThing.glyph` should map note to routine and habit to habit, as the prototype's `U.glyph` does. Source: prototype `guessTag` and `U.glyph`; README "one editor, one set of pickers".
   Tag: FIX
   Done (part): ✓ eaae634 aabbf24 GuessChip in Inbox and the voice and photo sheets; the notebook parse review still draws its own

6. [Medium] The change drawer uses chips for dates and for a growing project list
   Where: InboxView.swift:332-337 (When: Today, Tomorrow, Weekend, Next week, Anytime chips plus a "Pick a day…" link), :325 and :339-344 (the first 5 projects as chips; any others can't be picked).
   Now: the drawer is a row of day chips plus a separate link, and a project chip row cut at 5.
   Should: When is None, Anytime or a date picker (the shared MiraTheme date picker, inline in the drawer or via Move to). Project is a dropdown of every project. Chips stay for As, which is a small fixed set. Source: astrid's rules "Dates are None or a date picker, never rows of Today/Tomorrow/weekday chips" and "a list that can grow uses a dropdown" (both beat the prototype's chip drawer, system.js:114).
   Tag: FIX
   Done: ✓ eaae634

7. [Medium] The parse review and the Inbox let you change different things about the same line
   Where: NotebookExtras.swift:105-117 (review: Task, Event, Note, Habit, Inbox; day and project are read-only suggested chips) compared with InboxView.swift:328 (Inbox As: Task, Event, Note, with no Habit) and :332-344 (When and Project can be changed). Prototype: library.js:598-600 (review has when and project choices); system.js:114 (`OPT.kind` includes habit).
   Now: a line can be made a Habit in the review but not in Inbox. Its day and project can be changed in Inbox but not in the review, unless you retype the words.
   Should: the same choices in both places. Type (Task, Event, Note, Habit; the review also has Inbox), When, and Project, with When and Project as the pickers from #6. Source: prototype review and Inbox drawer.
   Tag: FIX
   Done (part): ✓ eaae634 the Inbox drawer offers Task, Event, Note and Habit; the parse review was not changed

8. [Medium] Typed captures look handwritten, page lines look typed, and captures have no source
   Where: InboxView.swift:177-178 (the not-sure card always uses Caveat 23, even for a typed or voice capture), :226 (the couldn't-file card always uses serif, even when the line came from a page), :495-496 (Unsorted picks Caveat when the title ends in "?"), :262-268 (`source` exists only for page lines; the icon is always the pencil). Prototype: system.js:117 (`it.hand ? sy-ink : sy-typed`), :140 (pencil for a page, mic for Watch or voice, tray for typed; "from Watch", "from iPhone").
   Now: whether a line is shown as handwriting depends on the card type or a trailing "?", not on where the line came from. A voice or typed capture shows no source at all.
   Should: Caveat in the hand-ink colour only when `sourceLine` exists (the line came from her page); typed or voice captures use serif. The source row always shows, with the matching icon: "from Wednesday's page" with the pencil, "from Watch" with the mic, "from iPhone" or "from Mac" with the tray. The capture origin isn't stored on `Entry` today (MiraModel/Entry.swift:14-59), so the architect should place it (optional field plus a schema stage). Source: prototype.
   Tag: FIX
   Done (part): ✓ eaae634 her hand only for lines from her page, typed lines in type
   Not done: a source for voice, Watch and typed captures needs a stored capture origin, a schema change, so it is left for the architect

9. [Medium] The Filed today ring is a fixed 85 %, and the card is smaller and cut off differently
   Where: InboxView.swift:411 (`trim(to: filed.isEmpty ? 0 : 0.85)`), :417 (56 pt ring), :422 (`prefix(8)` with no "+N more"). Prototype: system.js:143-151 (`p = filed / (filed + waiting)`, 84 pt ring, 6 rows then "+N more").
   Now: the ring always draws 85 % whatever the counts, so the picture says nothing and breaks "never cache or fake a derived number". The ring is 56 pt and the list silently stops at 8.
   Should: the ring is filed ÷ (filed + waiting), taken from Queries. The ring is 84 pt, with a 5 pt stroke on `line`/`ink`. Show 6 rows, then "+N more" in meta. Source: prototype; CLAUDE.md derived-number rule.
   Tag: FIX
   Done: ✓ eaae634

10. [Medium] The empty Inbox reads "All sorted" instead of the prototype's "Inbox clear"
    Where: InboxView.swift:41 (header "All sorted"), :105-111 (a 44 pt Orb plus "All sorted." in Caveat pencil). Prototype: system.js:157-158, system.css:104-107; header copy system.js:191 ("Nothing waiting").
    Now: a breathing orb and a handwritten "All sorted." with nothing behind them. The subtitle says "All sorted".
    Should: a warm card (`cardWarm`, card shadow, 60 pt padding) with a 96 pt circle that draws itself, then a tick, and "Inbox clear" in the serif title style. The subtitle reads "Nothing waiting". With Reduce Motion, show both strokes already drawn. Source: prototype.
    Tag: FIX
    Done: ✓ eaae634

11. [Medium] "Couldn't read this" offers different buttons and copy
    Where: InboxView.swift:209-223. Prototype: system.js:125-126, 131-133, css :68, :71.
    Now: buttons "Type it" (dark) and "Let it go" (ghost). Typing shows a boxed `PlainField` "Type it out" with a "File" button. There is never a guess, and the scribble is drawn static.
    Should: when Mira has a guess, show "MIRA'S GUESS" with "Yes, that" (dark) and "Type it" (ghost). Without a guess, "Type it" alone. The field is an underline-only Caveat input with placeholder "type what it says" and a "File it" button. The scribble draws in once (1.6 s), still under Reduce Motion. "Let it go" isn't in the prototype; the × already deletes. Source: prototype.
    Tag: FIX (copy, field and motion). A guess for illegible ink needs the parser to keep one; if it can't, ASK-ASTRID whether "Let it go" stays.
    Done: ✓ eaae634 (copy, underline field, File it, scribble draw-in)
    Held for astrid: whether "Let it go" stays

12. [Medium] A big iPad in portrait gets the landscape two-column Inbox
    Where: InboxView.swift:32 (`wide = width >= 900`), :53-58; compare TodayView.swift:36-40, which also checks `width > height`.
    Now: on a 13-inch iPad in portrait (about 1032 pt), Inbox puts the list beside Filed today and Unsorted, while Today on the same iPad uses the portrait layout. Turn it and the two places disagree.
    Should: use the same layout test as Today (wider than tall and ≥ 880 for landscape). In portrait, follow padP-mid-_inbox.png: Filed today in two columns on top, the cards, then Unsorted. Source: prototype padP; Today's rule.
    Tag: FIX
    Done: ✓ eaae634

13. [Medium] Unsorted's "File these" files the lines, where the prototype folds them into the note; the note looks and acts differently
    Where: InboxView.swift:502-506 (`fileAll(entries)`, a hand-made capsule button), :508-522 (note shows every line, not tappable, no ruled lines). Prototype: system.js:153-155, :232-237 (`ib.fold`: rows fold away one by one, lines write into the Unsorted note, toast "Folded 2 into Unsorted"); system.css:99-102.
    Now: "File these" files old lines wherever their stale guess points, with a "Filed 2" toast. The button is a custom chip-coloured capsule, not a `MiraButtonStyle`. The note lists all its lines, has no ruled lines, and does nothing when tapped.
    Should: fold the older lines into the Unsorted note, through a Command with an Undo, using the prototype's fold-then-write motion and the toast "Folded N into Unsorted". Use `MiraButtonStyle(kind: .soft, small: true)`. The note shows its last 4 lines on `rule` lines (26 pt) with the margin rule, and opens the note when tapped. Source: prototype.
    Tag: FIX
    Done: ✓ eaae634

14. [Low] "Mira did" looks different in Inbox and in Ask
    Where: InboxView.swift:449-470 (an orb dot, serif 15 "what", Inter "why", "Take back" as plain grey text, "this week"); MiraFeatures/Ask/AskView.swift:337-372 (time column, Inter 13.5, a ghost "↶ Take back" button, last 24 hours).
    Now: the same list of Mira's actions has two row designs, two button styles and two time windows.
    Should: one shared row (time or orb, what, why, and a ghost button with the undo icon) used in both places. The button reads "Undo", as smarter-mira.md:15 says ("an Undo on each"), or "Take back" in both. Both list the same window. Source: rule against styling the same thing two ways.
    Tag: FIX
    Done: ✓ eaae634 (shared row with a ghost "Take back", as Ask draws it)

15. [Low] Cards move differently from the prototype, and "Waiting" uses a different cut-off
    Where: InboxView.swift:118 (every removal slides out to the leading edge with a fade), :30 (Waiting = the last 7 days). Prototype: system.css:44-45 (filed: slides right 60 pt and shrinks to .97; deleted: lifts 10 pt, shrinks to .9 and tilts -1.5°; the height collapses over .42 s), system.js:141 (cards rise in, staggered .06 s), :57 (guess chip pops after a change), :161 (`age < 14`).
    Now: accept, merge, delete and "let it go" all leave the same way, the opposite direction from the prototype's file-away. Lines move to Unsorted after 7 days, not 14.
    Should: filing slides right and shrinks, and deleting tosses up. Cards rise in, staggered, when the page opens, and the guess chip pops when the drawer changes it. Waiting covers 14 days. Use MiraTheme.Motion, honouring Reduce Motion. Source: prototype.
    Tag: FIX
    Done: ✓ eaae634
# Inbox and Parse: UI expert review (interaction and states)

Lens: editing a parsed item before adding, changing its type, dates, undo after adding, empty and full Inbox,
long text, rotation, Dynamic Type, VoiceOver, buttons that do nothing, and places where the Inbox and the parse
review handle the same action differently. Paths are under `Packages/MiraKit/Sources/` unless they start with
`Design/`. Prototype: `Design/prototype/js/pages/system.js` (Inbox), `js/pages/library.js:590-608` (parse
review), `js/sheets/edit-capture.js` and `core-sheets.js` (capture and Add). Every finding was checked in the source.

Not repeated here: the "File these" / "Hide these" wording (waiting on astrid); the parse review missing When and
Project, and the pop-over vs review choice sets (notebook-ui.md 7 and 8); the parse Undo living only in the chip
(notebook-architect.md 7); sheets closing on rotation at the root (today-ui.md 1). Swipe actions are not a
finding: neither the prototype nor any app screen uses them.

1. [High] "Edit…" on an Inbox card saves the item but leaves it in the Inbox with the old guess
   Where: MiraFeatures/Inbox/InboxView.swift:117 (`EditorTarget(mode: .edit(entry…), direct: true)`); MiraDesign/ItemEditor.swift:333 (`$0.save(entry, draft:…)`); MiraDomain/Commands.swift:43 (`EntryDraft(e)` keeps `state = .inbox`, `suggestion` is never cleared). Prototype: edit-capture.js:84-96 (`place()` takes the item out of the Inbox and files it where the editor says), :144 toast "Saved · <where>".
   Now: you fix the title, day and project in the editor and tap Save. The toast says "Saved", but the card stays under "NOT SURE HOW TO FILE" with the old "MIRA'S GUESS" chip. Accept then files it again. In the parse review, editing a row and tapping Add files it in one go.
   Should: saving from the Inbox editor files the item (set `state = .filed`, clear `suggestion`), as the prototype does, and the toast says where it went ("Saved · Fri"). One Undo puts it back in the Inbox.
   Tag: FIX
   Done: ✓ e644420 eaae634

2. [High] Accept on a spoken or photographed line files something different from the guess it shows
   Where: MiraDomain/Filing.swift:622-633 (`fileCaptured`: an unsure line is stored with `title: p.source`, `day: nil`, `startMinute: nil`, no project, and only the label `suggestion = "event · Sat 2 PM"`); compared with Filing.swift:187-199 (notebook lines keep the day, time and project when unsure). InboxView.swift:300 (Accept = `file(entry)`, which files the entry as stored).
   Now: say "call mom friday at 6". If Mira isn't sure, the Inbox card reads "MIRA'S GUESS event · Fri 6 PM". Accept files an event called "call mom friday at 6" with no day and no time (Commands.swift:223-233). The same words written on a notebook page and accepted land on Friday at 6. The Change drawer also opens with no When set (InboxView.swift:319-320), because the entry has no day.
   Should: Accept files exactly what the guess chip says, whatever the source. `fileCaptured` should keep the parsed title, day, time and project on unsure lines, as the notebook path does. Source: prototype ib.accept (system.js:211-214 files `to` = the guess); the rule "no button does nothing" (here, does the wrong thing).
   Tag: FIX
   Done: ✓ e644420

3. [High] The Inbox change drawer uses Today / Tomorrow / Weekend / Next week chips, and only the first five projects
   Where: InboxView.swift:332-337 (`InboxWhen.allCases` chips), :325 (`projects().prefix(5)`), MiraDomain/InboxErased.swift:44-55. Prototype: system.js:111 (When and Project chips). Rule (BRIEF): "Dates are None or a date picker, never rows of Today/Tomorrow/weekday chips"; "a list that can grow uses a dropdown".
   Now: When is a row of relative-day chips, plus a separate "Pick a day…" that opens a second sheet. Project shows chips for the first five projects only, so a sixth project can't be chosen here at all.
   Should: When is the shared `DayPicker` with "Anytime" as None, inline in the drawer (as `MoveToSheet.swift:41` already does), and Project is the shared `Dropdown` over all open projects. Use the same two controls in the parse review row (notebook-ui.md 7) so both places that file a line look and work the same.
   Tag: FIX
   Done: ✓ e644420 eaae634

4. [Medium] "Pick a day…" from the Inbox reads as a move and can file an event on today after you chose Anytime
   Where: InboxView.swift:82-94 (opens `MoveToSheet`, toast `Undo.combined("Moved", …)`), MiraDesign/MoveToSheet.swift:36 and :60 ("Move to", "Move"); MiraDomain/InboxErased.swift:85 (`if kind == .event && d.day == nil { d.day = today() }`).
   Now: (a) the sheet says "Move to" and "Move", and the toast says "Moved", though the line is being filed. Accept from the same card says "Filed · event · Fri" (Commands.swift:228). (b) With As = Event in the drawer, picking Anytime in the sheet runs `move(.anytime)` and then `fileAs`, which puts the event on today. The entry ends with `isAnytime = true` and `day = today` together.
   Should: the toast is "Filed · …", like Accept. An event can't be Anytime: hide Anytime (None) in the day picker when As is Event, or switch As to Task. Folding the day picker into the drawer (finding 3) removes the second sheet.
   Tag: FIX
   Done: ✓ e644420 eaae634

5. [Medium] Three different "waiting" counts for the same Inbox
   Where: InboxView.swift:40 (header: last 7 days + erased lines), :65 (iPhone tab "Waiting · N": last 7 days only, erased lines left out but shown in that tab at :100-104), MiraFeatures/Root/RootView.swift:278-280 (the badge on the tools pill, rail and Mac title bar: every Inbox entry, older ones included, erased lines left out). Prototype: phone-mid-_inbox.png (badge 6 = "Waiting · 6"); system.js:161 (waiting = under 14 days old).
   Now: with two erased lines and three older lines, the badge says 3, the header "2 waiting" and the tab "Waiting". The badge can show a number while the page says "All sorted". The app also cuts "waiting" at 7 days (InboxView.swift:29-31), where the prototype uses 14.
   Should: one Query for "waiting" (under 14 days, plus erased lines still to settle), used by the badge, the header and the tab. CLAUDE.md: derived numbers come from a Query, not worked out per screen.
   Tag: FIX
   Done: ✓ e644420 eaae634

6. [Medium] "Accept every guess" also accepts possible duplicates
   Where: InboxView.swift:44-46 (`readable` = has a suggestion and is not illegible). A duplicate is detected by title in the card (:146, :151-160), not by its suggestion, so a duplicate that has a guess is in `readable`. Prototype: system.js:178 and :227 (`x.kind !== 'erased' && x.kind !== 'dupe'`).
   Now: one tap files "venue shortlist, 3 max" next to the "venue shortlist" it duplicates, skipping the Merge / Keep both question.
   Should: leave duplicates (and erased lines) out of Accept every guess, as the prototype does. Use one shared "is a duplicate" test for the card and the bulk action.
   Tag: FIX
   Done: ✓ e644420 eaae634

7. [Medium] The same line offers different types in the Inbox, the parse review and Add anything
   Where: InboxView.swift:328 (As: Task, Event, Note); Notebook/NotebookExtras.swift:42-44 (Task, Event, Note, Habit, Inbox); Root/AddSheet.swift:22-23 (Task, Event, Habit, Note, Project, in that order); the voice and photo sheets offer no type change (CaptureSheets.swift:71-87, :363-381). Prototype Inbox drawer: system.js:111 (`kind: ['task', 'event', 'note', 'habit']`).
   Now: a line Mira wasn't sure of can become a habit in the review, but not once it is in the Inbox. Habit and Note swap places between the sheets.
   Should: the Inbox drawer offers Habit, as the prototype does. All three use one order (Task, Event, Note, Habit, then Inbox or Project where they apply). Also, when a drawer chip changes, the "MIRA'S GUESS" chip should update to the new choice and Accept should read "File it", as the prototype does (system.js:132-133). Today the guess chip keeps the old guess while the drawer says something else (InboxView.swift:179-182).
   Tag: FIX
   Done (part): ✓ eaae634 Inbox now offers Habit too; the parse review and Add anything were not changed

8. [Medium] On iPhone the Waiting tab lists every card in full, not one card and a "next up" list
   Where: InboxView.swift:64-67 and :113-121 (every item as a full `InboxCard`). Prototype: system.js:166-171 (`inboxStack`: top card, then up to 3 short "next up" rows that bring an item to the top, "+N more", then "Accept every guess" under the list); phone-mid-_inbox.png.
   Now: with many items, the phone tab is a long scroll of full cards, each with its own buttons. "Accept every guess" sits in the header (:44-50), not under the list.
   Should: the iPhone stack as in the prototype. iPad and Mac keep the full list (system.js:160-164). Also "Filed today" silently stops at 8 lines (:422). The prototype shows 6 and then "+N more" (system.js:150).
   Tag: FIX
   Done: ✓ e644420 eaae634

9. [Medium] Turning the iPad, resizing the Mac window or switching tabs on iPhone wipes an open drawer or half-typed text
   Where: InboxView.swift:52-71 (the `waitingList` sits in a different `if` branch for wide, iPad portrait and iPhone, chosen by `width >= 900`), :134-138 (`typed`, `typing`, `drawer` are @State on each card).
   Now: open Change and pick chips, or start typing out an illegible line, then rotate the iPad (or drag the Mac window across 900 pt). The card is rebuilt in the other branch and the drawer closes, or the typed words are lost. The same happens on iPhone when you go to Filed and come back to Waiting.
   Should: keep the cards' state across layouts. Build the waiting list once, outside the branch, or hold drawer and typed text per entry id in InboxView. Source: brief ("check iPad portrait AND landscape").
   Tag: FIX
   Done: ✓ e644420 eaae634

10. [Medium] From Add anything, filing a voice note or photo leaves Add open, and spoken lines ignore the day Add was opened on
    Where: Root/AddSheet.swift:70-75 (voice and photo open as a sheet on top of Add); CaptureSheets.swift:126-133 and :411-417 (`dismiss()` closes only the capture sheet); AddSheet.swift:13 and :174 (Add uses `day` for lines with no day) compared with Filing.swift:620 (`fileCaptured` always uses today). Prototype: core-sheets.js:27 (`data-sheet="capture-voice"` replaces the Add sheet).
    Now: after "File 2 items" you land back on Add anything, with its text still in the box and Add still live. Saying "call the vet" from Add on Tuesday's page files it on today, while typing the same words files it on Tuesday.
    Should: the capture sheet replaces Add (or closes both when it files), as in the prototype. Pass Add's day on to `fileCaptured`.
    Tag: FIX
    Done: ✓ aabbf24

11. [Medium] Voice and photo capture are not editable before adding, unlike the parse review
    Where: CaptureSheets.swift:71-87 (voice: read-only rows, no ticks), :363-381 (photo: ticks only); compared with Notebook/NotebookExtras.swift:89-122 (each row: tick, editable words that Mira reads again, type chips). Prototype voice and photo sheets match the app (edit-capture.js:155-215). The parse review follows astrid's Dec 18 call ("editable review of everything Mira read", notebook-ui.md 7).
    Now: Mira's reading of a page can be corrected before anything is added, but her reading of a voice note or a photo can't. In voice you can't even drop one item, because there are no ticks. The only fix afterwards is the Inbox, or finding each filed item.
    Should: astrid to decide whether voice and photo get the same row as the parse review (tick, words, type), or at least ticks in voice to match photo. This changes the prototype's capture sheets.
    Tag: ASK-ASTRID
    Held for astrid

12. [Medium] Large text: fixed-height chips and one-line button rows clip or run off the card
    Where: InboxView.swift:289 (guess chip `.frame(height: 26)`), :362 (drawer chips `height: 26`), :353 (drawer labels `width: 54`, so "Project" truncates), :505 (File these `height: 26`); :182, :204, :218, :229-235 and :538 (action rows in plain `HStack`s that don't wrap); :184-203 (duplicate "New ≈ Already have" boxes side by side, even on iPhone). Fonts scale with Dynamic Type (MiraDesign/Theme.swift:83, :86, :106).
    Now: at the larger accessibility sizes the chip text is cut off top and bottom. "Accept · Change · Edit…" and "Delete the task too · Keep the task" run past the card on iPhone. The two duplicate boxes squeeze their titles into a narrow column.
    Should: chips use a minimum height, not a fixed one. Action rows use `FlowLayout` (already used for the chips) or `ViewThatFits`. The duplicate pair stacks vertically when narrow (the `Fits` helper the photo sheet uses, CaptureSheets.swift:286-290). Brief: "Check … large text".
    Tag: FIX
    Done (part): ✓ eaae634 buttons and chips wrap (FlowLayout); not checked at the largest sizes on a device

13. [Low] Deleting from an Inbox card says two different things, and "Delete the task too" is the primary button
    Where: InboxView.swift:170-174 (the ✕: "Deleted from Inbox") and :221 ("Let it go" on an illegible line: Commands.swift:290, "Deleted <garbled text> · in Trash"); :539-542 (ErasedCard: "Delete the … too" is the dark primary, "Keep the …" ghost). Prototype: system.js:221 ("Deleted from Inbox"), :123 (Keep the task ghost first, then `dangerBtn` Delete the task). `MiraButtonStyle` has a `.danger` kind (MiraDesign/Toast.swift:193).
    Now: two ways to throw away the same card give different toasts, one quoting the text Mira couldn't read. The destructive choice on an erased line is styled as the default.
    Should: "Let it go" uses the same quiet delete and "Deleted from Inbox" toast as the ✕. On the erased card, "Keep the task" comes first and "Delete the task" uses `.danger`, as in the prototype.
    Tag: FIX
    Done: ✓ e644420 eaae634

14. [Low] VoiceOver and touch targets on Inbox cards
    Where: InboxView.swift:170-174 (the ✕ is a 12 pt icon with no padding or contentShape, far under 44 pt); :304 (Accept is labelled just "Accept", while the ✕ says "Delete <title>" and Take back says "Take back: <what>", :465); Change, Edit…, Merge, Keep both, Type it and Let it go carry no item name either; :210-211 (the illegible scribble has no label; prototype system.js:106 gives it "Handwriting Mira could not read"); :336 and :371 ("Pick a day…" and "Edit…" are bare text buttons).
    Now: in the VoiceOver rotor the Inbox reads "Accept, Accept, Accept, Change…", with no way to tell the cards apart. The illegible card reads only its label and buttons. The ✕ is hard to hit with a finger.
    Should: name the item in each action's label ("Accept dj class saturday") as the ✕ already does, label the scribble, and give the ✕ a 44 pt hit area.
    Tag: FIX
    Done: ✓ e644420 eaae634

15. [Low] Voice: once Speech is turned off, "Start listening" does nothing
    Where: CaptureSheets.swift:107 (the button just calls `listener.start()` again), :197-202 (with authorisation denied, it sets the same `problem` text and returns).
    Now: the sheet says "Mira needs Speech Recognition on in Settings to hear you." Tapping "Start listening" shows the same text again. Nothing opens Settings, and the button looks live. The same goes for "Voice isn't available here." on a device with no Speech.
    Should: when the problem is permission, the button reads "Open Settings" and opens the app's settings page. When voice can't work at all, hide the button and leave only the close. Brief: "No button does nothing".
    Tag: FIX
    Done: ✓ aabbf24
# Inbox and Parse: software architect review

Lens: is there one way that text is read and filed, and do the writes, Undo, "Mira did" and learned rules agree with each other.
Short answer: no. There are seven ways in (notebook Parse, the Parse review sheet, voice, photo, Add anything, Siri/Ask, Watch) plus Inbox retype. They share `RuleParser` but nothing after it, so the same words give different results depending on where you write them.

Paths, for reference:
- Notebook / Library Parse: `PageParser.read` (rules + model + LineGrouper + 3 s time-box) → `Commands.file(_:on:)` (filing rules, headings, habit/mood/started/finished, Mira did)
- Review sheet re-read: `RuleParser` only → `Commands.file`
- Voice / photo: `RuleParser` only → `Commands.fileCaptured` (filing rules, task/event/note only)
- Add anything: `RuleParser` only → `add` / `addHabit` / `addNote` (no filing rules, no Mira did)
- Siri "Add to Mira" and Ask: `RuleParser` only → `AskEngine.apply(.add)` → `add` (always filed, never Inbox)
- Watch and "Keep in Inbox": raw text → Inbox with no guess
- Inbox "Type it": `RuleParser` only → `retype`

1. [High] The Dec 19 "AI date guess" never runs in the app
   Where: Packages/MiraKit/Sources/MiraParse/Refiner.swift:41-58 (`ParsePipeline.parse`, the only caller of `guessWhen` / `fillWhen`); Packages/MiraKit/Sources/MiraFeatures/Notebook/NotebookView.swift:752-768 (`PageParser.read`)
   Now: `PageParser.read` builds a `ParsePipeline()` only to borrow its `refiner` and `gate`. It then runs its own loop: `RuleParser.parse`, then `refine` for lines that need the model. It never calls `pipeline.parse`, so the `DateCues` → `guessWhen` → `fillWhen` step that was added for astrid's "are these not AI parsed?" (Dec 19) is never reached. No code outside Tests calls `ParsePipeline.parse`. DateGuessTests.swift:23-60 tests that unused path and passes, which makes it look as if the feature is done. Voice, photo, Add and Siri don't use the model at all.
   Should: one pipeline. Make `ParsePipeline.parse` the only entry point. Move the 3 s time-box and the parallel model calls from NotebookView.swift:795-803 into it, and have `PageParser`, the review re-read and capture call it. Source: astrid on Dec 19 (comment at Refiner.swift:49), and the README's "one write path" design.
   Tag: FIX
   Not done: needs the parse pipeline reworked (AI date guess, derived marks, one take-back, model vs checkbox); out of time this pass

2. [High] "Every …" with no time makes a different thing on every path. The notebook always makes a daily habit.
   Where: Packages/MiraKit/Sources/MiraDomain/Filing.swift:176-183; compare Packages/MiraKit/Sources/MiraFeatures/Root/AddSheet.swift:125,162, Packages/MiraKit/Sources/MiraDomain/Filing.swift:620-627 (fileCaptured) and Packages/MiraKit/Sources/MiraDomain/Ask.swift:236-245
   Now: take "call mom every sunday". The notebook makes `Habit(rhythm: .daily)` with the mark "habit · every day\nnew habit", even though the parsed `repeatRule` is weekly on Sunday. Add anything makes a weekly habit (`HabitRhythm(repeat: p.repeatRule, start:)`). Voice, photo and Siri make a repeating task. The notebook also builds the `Habit` itself instead of calling `addHabit` (Vision.swift:75), so `startedOn` and `sortOrder` are never set. That puts the new habit first in the list and starts its stats from its first log.
   Should: one rule for "repeat with no time". It should call `addHabit(title:rhythm: HabitRhythm(repeat:start:))`, and the mark should come from the rhythm. Source: Add anything is the reference, and the README says "one editor… Add could have made it".
   Tag: FIX
   Done: ✓ e644420

3. [High] Voice, photo and Siri file habit, mood and "finished/started" lines as junk tasks. Accepting a captured Inbox guess files something other than what the guess says.
   Where: Packages/MiraKit/Sources/MiraDomain/Filing.swift:617-633 (fileCaptured); Packages/MiraKit/Sources/MiraDomain/Ask.swift:240 (Siri/Ask); Packages/MiraKit/Sources/MiraFeatures/Inbox/InboxView.swift:300 (Accept → `file(entry)`)
   Now: `fileCaptured` only knows task, event and note. If you say "spanish ✓" or "feeling calm", it goes to Inbox as a task titled with the raw words and the guess chip "habit · Today" or "mood · Today". Siri's `.add` files the same line as a filed task. In the notebook the same words log the habit or mood (Filing.swift:115-138). For anything below the gate, `fileCaptured` throws away the parsed day, time, duration, project and people and keeps the raw source as the title (lines 621-623). The Inbox chip still shows "event · Sat 2 PM", but Accept (`file(entry)`) files an undated task titled "dentist sat 2pm". Notebook Inbox entries keep the parsed fields (Filing.swift:188-199), so Accept there does what the chip says.
   Should: every capture should file through the same command as the notebook. That means `Commands.file` without a page, or a shared core that both `file` and `fileCaptured` call, so habit, mood and collection lines are handled the same way. Unsure lines should keep their parsed fields, as the notebook does. Source: AddItemIntent's own description, "Mira reads the words the same way as the notebook" (App/Shared/MiraIntents.swift:12), and the Inbox's "Accept" meaning "Mira's guess".
   Tag: FIX
   Done: ✓ e644420

4. [High] Mira's mark beside a line is a stored copy of where the line went, and it goes stale
   Where: Packages/MiraKit/Sources/MiraDomain/Filing.swift:76,202 (written once), :585-597 (`filedTo`, `isInInbox` read from it); Packages/MiraKit/Sources/MiraDomain/Commands.swift:221-231 (`file(entry)`), Packages/MiraKit/Sources/MiraDomain/InboxErased.swift:76-90 (`fileAs`); Packages/MiraKit/Sources/MiraFeatures/Notebook/NotebookView.swift:297,320-354,433; Packages/MiraKit/Sources/MiraFeatures/Inbox/InboxView.swift:406
   Now: `CaptureLine.mark` is set at parse time, and only `refile` and `unfile` ever update it. If you Accept, change, Merge, delete or "Let it go" in Inbox, the page still shows "? Inbox" and the line doesn't count as filed in the notebook's count. Moving a filed task to another day (or editing it) leaves "→ task · Fri" on the page. After taking back a habit, log, added thing or tag from "Mira did" (Learning.swift:138-174), the page still says "habit · day 17" or "books · added". Inbox's "Filed today" (`recentFilings`) reads the same stale strings.
   Should: work out the kind, the day and whether it's in Inbox from `line.entry` (state, kind, day, deletedAt) when the line is shown. Store only the margin note. Source: CLAUDE.md, "Never cache a derived number… add a query". The same rule applies to a derived label.
   Tag: FIX
   Not done: needs the parse pipeline reworked (AI date guess, derived marks, one take-back, model vs checkbox); out of time this pass

5. [Medium] The two ways to take back a parsed line disagree
   Where: Packages/MiraKit/Sources/MiraDomain/Filing.swift:461-479 (`unfile`) vs Packages/MiraKit/Sources/MiraDomain/Learning.swift:129-136 (`takeBack` .filed)
   Now: `unfile` (the notebook) detaches the line (`line.page = nil`), so the next Parse reads it again. `takeBack` (from "Mira did") clears the mark but leaves the line on the page. `Commands.file` then skips it forever (Filing.swift:46,59), because its text is still in `existing`. `PageParser.read` filters it out too (NotebookView.swift:735-736). So the words stay on the page and Parse never reads them again. The test at LearningTests.swift:124-135 checks for `mark == ""` and so locks this in.
   Should: one take-back command used by both, with the same result: the item goes and the line can be read again. Source: unfile's own Undo text, "Undone. Your ink stays.", and behaviours.md.
   Tag: FIX
   Not done: needs the parse pipeline reworked (AI date guess, derived marks, one take-back, model vs checkbox); out of time this pass

6. [Medium] Parse writes its own habit logs and habits instead of using the existing commands, and it counts writes that never happen
   Where: Packages/MiraKit/Sources/MiraDomain/Filing.swift:115-138; compare Packages/MiraKit/Sources/MiraDomain/Commands.swift:404-420 (`log(_ habit:)`), App/Shared/MiraIntents.swift:123
   Now: "spanish ✓" inserts a `HabitLog` even if the habit is already logged that day. `Commands.log` and `LogHabitIntent` both guard against this, so parsing twice on two pages, or after a widget tap, gives a double log (and +1 on an amount habit). If there's no mood tracker, a mood line writes nothing and records nothing in "Mira did", but it still counts as "Filed 1" and gets the mark "mood · calm". A habit line that matches no habit does the same with the mark "habit".
   Should: compose `log(habit)`, `log(tracker)` and `addHabit`. If nothing is written, send the line to Inbox instead of counting it as filed. That keeps "Mira did" and the summary in step with the actual writes. Source: README, "One write path".
   Tag: FIX
   Done (part): ✓ e644420 habit logs are guarded against double logging and "every" lines use addHabit; mood and log writes still go through Filing

7. [Medium] Learned filing rules are applied on some paths and not others
   Where: `applyRule` is called only at Packages/MiraKit/Sources/MiraDomain/Filing.swift:110 and :614. It is not called in AddSheet.swift:155-183, Ask.swift:234-245 (Siri), Commands.swift:237-264 (`retype`) or NotebookExtras.swift:126-135,143 (the review sheet's re-read and finish)
   Now: if you correct "call the vet" to a note in project X once, the notebook and voice follow the correction. Add anything, Siri and typing out an illegible line don't. In the review sheet, the kind chip is guessed from the rules alone (`Self.guess(l)`), so it can disagree with what Parse files afterwards.
   Should: apply learned rules inside the one pipeline from finding 1, so every path gets them. Source: Learning.swift:51, "next time, lines with the same words file the same way".
   Tag: FIX
   Done (part): ✓ e644420 rules now apply to voice and photo lines with their count undone; Add anything still does not read them

8. [Medium] The model can overrule an explicit checkbox
   Where: Packages/MiraKit/Sources/MiraParse/OnDeviceRefiner.swift:61-68; Packages/MiraKit/Sources/MiraParse/RuleParser.swift:242-243,267
   Now: "[ ] maybe call the venue" is an explicit task, but if it names no project and projects exist, `needsModel` is true. `merge` then replaces the kind with whatever the model says, so it can become a note. A filing rule's kind is protected (`applyRule` runs later), but the user's own checkbox isn't.
   Should: the model fills only what the rules left open. Keep `explicitTask` on `ParsedLine` and skip the kind in `merge` when it's set. Source: Refiner.swift:61, "The rules always win".
   Tag: FIX
   Not done: needs the parse pipeline reworked (AI date guess, derived marks, one take-back, model vs checkbox); out of time this pass

9. [Medium] Lines with no day land in different places depending on where they were written
   Where: Notebook: RuleParser.swift:258 → Anytime. Add: AddSheet.swift:171-172 → today, unless "anytime/someday". Voice/photo: Filing.swift:620 → always today, even for "someday". Siri/Ask: Ask.swift:240 → `p.day ?? (p.isAnytime ? nil : today)`, which is always Anytime because the rules set `isAnytime = day == nil`.
   Now: "buy seeds" is today from Add and voice but Anytime from Siri and the notebook. "buy seeds someday" said aloud is today.
   Should: one helper for "where an undated line goes", per source, in the domain rather than in a view. Voice should honour "anytime/someday" as Add does (fileCaptured says it follows Add, at Filing.swift:605). Whether Siri should follow Add or the notebook is a product call.
   Tag: ASK-ASTRID (which default Siri uses); FIX (voice ignoring "anytime")
   Done: ✓ e644420 (voice keeps "anytime" and "someday")
   Held for astrid: which default Siri uses

10. [Medium] An event filed from the Inbox gets no time. Everywhere else an event gets 12 PM.
   Where: Packages/MiraKit/Sources/MiraDomain/InboxErased.swift:84 (`fileAs`); compare Filing.swift:487 (`refile`), AddSheet.swift:174, Learning.swift:88
   Now: choosing As: Event in the Inbox drawer sets a day if there's none, but `startMinute` stays nil. The result is an event with no time, which the schedule blocks can't draw. `refile` and Add both give an untimed event 12:00 for 60 minutes, and `applyRule` refuses to make an event without a time.
   Should: share the "event needs a time" default in one place and use it in `fileAs`. Source: the other three paths.
   Tag: FIX
   Done: ✓ e644420

11. [Low] Photo capture skips the legibility gate and line grouping, and its toast miscounts
   Where: Packages/MiraKit/Sources/MiraFeatures/Root/CaptureSheets.swift:387-391,411-415 and :126-131
   Now: `TextRecognizer` returns a `confidence` for each line, but the photo sheet drops it. A badly read line is filed instead of going to Inbox as "Couldn't read this", which the notebook does below `Legibility.threshold` (Filing.swift:70). Split lines aren't joined (no `LineGrouper`). The toast "Filed N items from your photo" counts the lines that went to Inbox as filed. Voice builds its own label by hand, even though `FileSummary.label` exists.
   Should: same gate and grouping as the notebook, and use `summary.label` for both toasts.
   Tag: FIX
   Done (part): ✓ aabbf24 legibility gate and toast; photo lines are not grouped yet

12. [Low] Watch capture and "Keep in Inbox" always show as "Couldn't file"
   Where: App/MiraWatch/MiraWatchApp.swift:328; Packages/MiraKit/Sources/MiraFeatures/Root/AddSheet.swift:148; card kind at Packages/MiraKit/Sources/MiraFeatures/Inbox/InboxView.swift:147
   Now: these create Inbox entries with no `suggestion`, so even plain text like "dentist friday 3pm" gets the "COULDN'T FILE / a task, an event or a note?" card with no guess. Also, JotItDownIntent says "It lands in your Inbox" (App/Shared/MiraIntents.swift:241), but `capture/write` opens Add anything (RootView.swift:254), which files straight away.
   Should: run the same parse to fill a guess (still in Inbox), and make the Jot it down text match what happens.
   Tag: FIX
   Done: ✓ aabbf24

13. [Low] The list of the user's names for the parser is built in six places, and they already differ
   Where: NotebookView.swift:810, CaptureSheets.swift:28, AddSheet.swift:112, Commands.swift:240-245, Ask.swift:235-237, DataTransfer.swift:124 (this one leaves out people)
   Now: every caller fetches people, projects and habits itself. Import leaves out people, so imported lines never pick up names.
   Should: one `Queries.parseContext(day:)`.
   Tag: FIX
   Done: ✓ e644420 aabbf24 (Queries.parseContext, used by Add and the capture sheets)

14. [Low] Parse does a lot of work on the main thread, and its Undo leaves a learned rule's count changed
   Where: Packages/MiraKit/Sources/MiraDomain/Filing.swift:140,158 (`finishedItem` fetches every CollectionItem, twice per line), :110 → Learning.swift:84 (every FilingRule fetched for each line), :116,127 (trackers and habits fetched for each line); Learning.swift:96
   Now: `PageParser` is `@MainActor`, and `file` does all of these fetches synchronously for every line, which grows with the size of the library. `applyRule` adds to `rule.uses` even for lines that end up in Inbox, and the parse's Undo doesn't put it back.
   Should: fetch each list once at the start of `file`, and include `uses` in the Undo.
   Tag: FIX
   Done (part): ✓ e644420 Undo puts a rule’s count back; parsing still runs on the main thread

15. [Low] Tests miss the paths that actually ship
   Where: Packages/MiraKit/Tests/MiraParseTests/DateGuessTests.swift (tests only the unused `ParsePipeline.parse`); Packages/MiraKit/Tests/MiraDomainTests/FilingTests.swift, LearningTests.swift
   Now: nothing tests `PageParser.read`, Add, Siri `.add`, `fileAs` with an event, taking back a habit or log and its mark, habit check-offs that are already logged, or "every sunday". No test feeds one line through every path and compares the results.
   Should: once finding 1 is fixed, add a table test that runs the same lines through notebook, capture and Siri and expects the same kind, day, time, habit and rhythm.
   Tag: FIX
   Done (part): ✓ e644420 aabbf24 tests for voice, photo, Keep in Inbox, the drawer and the fold

Checked and fine: FilingRule and MiraAction give every stored property a default or make it optional, and have no unique constraints (Learning.swift in MiraModel). Two devices can make duplicate rules with the same words, but `rule(for:)` breaks the tie by updatedAt, so that's harmless. Date words have a single parser: RuleParser, Search, Pickers and Ask all call `WhenParser.day`. `DateCues` keeps its own word list, but it's only a hint. When Foundation Models is missing, `bestRefiner` falls back to `RulesOnlyRefiner` and the notebook skips the model step. The notebook's model calls are time-boxed.
