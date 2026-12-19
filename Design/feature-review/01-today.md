# Today and trackers: designer review (visual consistency)

Paths are under `Packages/MiraKit/Sources/` unless they start with `Design/`.
Prototype CSS is under `Design/prototype/css/`, and its JS is under `Design/prototype/js/`.

1. [High] Dark mode: Today draws with light-only hex colours where the prototype has dark values
   Where: MiraFeatures/Today/TodayView.swift:282, 290, 300-305 (sky chip); MiraFeatures/Today/TodayCards.swift:53, 66-68 (intention strip), 88 (hand field placeholder #C7BBA8), 148-149 and 203-204 (Start the day shell and white cells), 219-220 (Close out), 673-685 (habit ring #ECE5DA / #5A5148 / #3A332C), 722 and 752 (From your page ink #2E3A5A and rules #EDE5D6); MiraFeatures/Today/TrackersGrid.swift:415 (glass fill), 537-538 (sleep score #2E2A4A / #6B6488); MiraFeatures/Today/StationerySchedule.swift:470 (#9C8A72 "in 1h 40m"), 613 (bracket #CFC7BB). `Color(miraHex:)` is a fixed colour (MiraDesign/ProtoKit.swift:495-502, including `Color.miraNavy`). Prototype: components.css:313-350 (dark `.sky`, `.intent`, `.ritual-start`, `.rit-cell`, `.rit-in::placeholder`, `.hr-track/.hr-fill/.hr-disc/.hr-tick`, `.fp-t` #C9D4F2, `.frompage` rules, `.sleep-c .num` #EDE8FF, `.tr-glass`, `.br-v`).
   Now: In dark mode (RootView.swift:131 supports it), these pieces show light colours on dark cards. The sky chip and the intention strip are pale panels. The habit "done" disc is near-black on the dark card. The page handwriting and the sleep score are dark navy, which is hard to read.
   Should: Each of these should be a MiraTheme token with the prototype's dark value (add them to `scripts/make_colors.py`). Source: the rule that views use MiraTheme colours only, and the prototype's dark theme.
   Tag: FIX
   Done: ✓ cc60746

2. [High] One Today screen shows three different "tasks" counts and two different "events" counts
   Where: MiraFeatures/Today/TodayCards.swift:333-338 (Schedule header), 144-145 (Start the day "The day"), 444-453 (Today card), 330 (`taskCount` is computed and never used); prototype js/model.js:184-185.
   Now: The Schedule header counts timed tasks plus repeating sessions on the page. Start the day counts every task, plus every event, plus every calendar event. That includes the 4h+ work band and calendar events already linked to an entry, both of which the Schedule leaves out. The Today card counts untimed tasks. So "4 events · 5 tasks" on Start the day can sit next to a different number on the Schedule.
   Should: Add one query, like the prototype's `counts.today()` ("the one count for Today and Day(today) headers"): events are schedule events without bands, and tasks are the to-do list. Every Today header should read it. Source: prototype; CLAUDE.md ("never cache a derived number… add a query").
   Tag: FIX
   Done: ✓ 618f297

3. [High] Habits card: tapping an amount habit or a Health habit does nothing, and the amount line drops its unit
   Where: MiraFeatures/Today/TodayCards.swift:625-628 (`guard h.source == .manual, !h.rhythm.isAmount else { return }`), 661-662; prototype today.js `habit.log` (auto habits open the habit sheet); laptop shot mac-pm-_today.png ("20 pages today", "5,760 to go").
   Now: The row still animates the press (PressScale) but nothing happens. Amount habits read "10 of 20", with no unit.
   Should: A tap on an amount habit should log it (as Vision's "+N" pill does). A tap on a Health or automatic habit should open its HabitPage. The sub line should say "10 of 20 pages" or "5,760 to go". Source: prototype; rule "No button does nothing"; Vision (Vision/HabitsAndAnytime.swift).
   Tag: FIX
   Done: ✓ 618f297, cc60746

4. [Medium] Close out is a lavender card and is missing two rows
   Where: MiraFeatures/Today/TodayCards.swift:219-220, 241-264; prototype components.css:476-478 (the final `.ritual-close { background: var(--card-warm); box-shadow: var(--shadow-card) }`, moon hidden), components.js:347-348, mac-pm-_today.png.
   Now: Close out has a #F1EEFA gradient with a #E3DDF3 ring and a purple glow. It has no "✎ 1 new page · File it" row and no "› Tomorrow starts with … · Plan tomorrow" row.
   Should: Use a plain warm card with the card shadow, and add both rows between "Moves to tomorrow" and the handwritten field. Source: prototype.
   Tag: FIX
   Done: ✓ cc60746

5. [Medium] Day closed card: the note is in the wrong font, and the "moved" line is missing
   Where: MiraFeatures/Today/TodayCards.swift:283-285; prototype components.css:467-468 (`.ritual-closed .rit-s { color: var(--acc-ink); font: 500 20px var(--hand) }`), components.js:343.
   Now: The note, or "Sleep well.", is Inter 12.5 in `sub`. The card never shows what moved.
   Should: Show the note in Caveat 20 in `accentInk`. Add the pencil line "3 moved to Fri: dress, template, draft ch 7" when something was carried. Source: prototype.
   Tag: FIX
   Done: ✓ cc60746

6. [Medium] There are two different reading and watching tiles
   Where: MiraFeatures/Today/TrackersGrid.swift:232, 252-318 (`mediaTile`, used for `.reading`/`.watching` trackers that aren't `mode == .thing`, e.g. MiraPreviewData/PreviewWorld.swift:289, 291); MiraFeatures/Today/TrackerFlow.swift:702-835 (`ThingTile`); Design/tracker-flow/index.html steps 6-7; prototype components.js:170-173.
   Now: `mediaTile` reads "142 of 320 pages". Its "+10 pages" button adds a sum, "More…" opens "How much", and its kicker is always "Reading" or "Watching". `ThingTile` reads "p. 40 of 256 · about 5h left". Its "Log pages" button opens "Where did you stop?", it shows "20 pages yesterday", and its kicker is the tracker's name. Which one you get depends on how the tracker was made.
   Should: Every book or show tracker should draw as the approved `ThingTile` ("p. N of M · about Xh left", where-did-you-stop, not a sum). Retire `mediaTile`. Source: approved tracker flow; prototype TR.reading copy.
   Tag: FIX
   Done: ✓ cc60746

7. [Medium] The show tile lost "Watched it", "Up next" and the episode pips
   Where: MiraFeatures/Today/TrackerFlow.swift:824 ("Log episodes"), 886-888 (+10 / +20 / +50 for episodes too), 1140 ("ep. 4 of 8"); prototype components.js:174-177 (Watching tile), mac-pm-_today.png.
   Now: A show tile reads "ep. 4 of 8" with "Log episodes". That opens the "Where did you stop?" sheet, whose quick buttons are +10 / +20 / +50.
   Should: The prototype has a one-tap "Watched it" button (then "Finished"). It reads "Up next · ep. 5, The Lantern Keeper · 48 min" and shows episode pips in #C2577A / #F1D3DD. The approved flow only redesigned books, so it is astrid's call whether shows keep the prototype tile.
   Tag: ASK-ASTRID
   Held for astrid.

8. [Medium] Mood is styled two ways, and tile titles should be italic
   Where: MiraFeatures/Today/TrackersGrid.swift:145-150 (built-in mood: face 58, `serif(22)` upright, "How are you?"); MiraFeatures/Today/TrackerTiles.swift:43-48 (a faces check you made yourself: face 52, `serif(21)`, "How is it?"); TrackersGrid.swift:270 and TrackerFlow.swift:739 (book and show titles `serif(16)` upright); prototype components.js:158 and 171 (`ttl tr-big`, `ttl tr-title`), components.css:8 (`.ttl` is Fraunces italic), 401.
   Now: Two "how do you feel" tiles that should match differ in face size, type size and prompt wording. Prototype labels such as "Calm" and "The Salt Orchard" are italic, but Mira's are upright.
   Should: Use one face tile: face 58, Fraunces italic 22, and one prompt. Book and show titles should be Fraunces italic 16. Source: prototype; the two tiles in this app.
   Tag: FIX
   Done: ✓ cc60746

9. [Medium] Tracker colours are hex values while the MiraTheme tracker tokens go unused
   Where: MiraFeatures/Today/TrackersGrid.swift:149, 163, 165, 173, 184, 198, 219, 259, 494-503, 526-531; MiraFeatures/Today/TrackerFlow.swift:715; MiraDesign/Theme.swift:50-58 (`MiraTheme.Tracker.water/steps/sleep/mindful/mood` exist, and `grep MiraTheme.Tracker.` finds no use).
   Now: Each tile repeats #5E97E0, #E06A9B and the rest by hand. Reading (#4FA87E), game (#5E7FD0) and watching (#C2577A) have no tokens. The same green/blue/pink rule is copied in two files.
   Should: Read the tracker colours from `MiraTheme.Tracker`, and add reading, game and watching tokens. Source: the rule that views use MiraTheme colours only (tracker colours may be colourful, but they are still tokens).
   Tag: FIX
   Done: ✓ cc60746

10. [Medium] The schedule draws "N min left" and entry titles two ways
    Where: MiraFeatures/Today/StationerySchedule.swift:347-355 (block: Caveat 16, no hairline, padding 5) and 434-442 (line: Caveat 18, amber hairline at 0.18, padding 6/1/2); 334 (block title `serif(15)`, compact 14.5) and 394 (line title 15.5 / 15); 316 and 387 (block time `.medium` and line time `.semibold`); prototype schedule.css:41, 47 (`.sch-title` 15.5, compact 15; one `.now-left` with a 1 px amber ring).
    Now: The now-tag and the title look different depending on whether the entry is a block or a line.
    Should: Use one `.now-left` pencil chip (Caveat 18 with the amber hairline), title sizes of 15.5 (15 on phone), and semibold times for both. Source: prototype; the two styles in this same file.
    Tag: FIX
   Done: ✓ dba85d9

11. [Low] Ticking the same task gives different haptics on the schedule and in the list
    Where: MiraDesign/Components.swift:230 (Today list `Check`: `.success` on done only); MiraFeatures/Today/StationerySchedule.swift:456, 463 (schedule task box and loop: light impact on both done and undone); MiraFeatures/Today/TodayCards.swift:655 (habits: light impact).
    Now: The same task gives a success tap in the Today card and a light tap on the Schedule. Unticking buzzes on the Schedule but not in the list.
    Should: Ticks should give one feedback everywhere, matching call-out 2's "one rule for ticks" (Design/audit/prototype-callouts.md). For example, `.success` on done and nothing on undo, for tasks, loops and habits.
    Tag: FIX
   Done: ✓ dba85d9

12. [Low] Plan my day and Mira noticed don't use the shared card header or kicker
    Where: MiraFeatures/Today/PlanMyDayCard.swift:25-27 (meta in Inter 12, pushed right by a Spacer), 30 and 36 (hand-typed "DO THESE FIRST" / "COULD MOVE" in Inter 10, tracking 1.3, faint); MiraFeatures/Today/NoticedLine.swift:22-23 ("Mira noticed" in Inter 11, accentInk, tracking 0.6); compare `Kicker` (MiraDesign/ProtoKit.swift:239-245), used by "Top three" and "Moves to tomorrow" (TodayCards.swift:169, 242), and components.css:60-62 (`.card-h`: title, then `.meta` 12.5 right beside it, links at the right).
    Now: There are three kicker styles and two header layouts on one screen.
    Should: Use `Kicker("Do these first")` and `Kicker("Could move")`, put the meta in `Fonts.meta` beside the title, and give "Mira noticed" the same `Kicker` (in accentInk if wanted). Source: the other Today cards and the prototype header.
    Tag: FIX
   Done: ✓ dba85d9

13. [Low] Start the day leaves out the "from yesterday" line on iPad and Mac
    Where: MiraFeatures/Today/TodayCards.swift:167-178; prototype components.js:333 (`rit-carried`: a "from yesterday" chip with the undo icon plus the carried titles, iPad and Mac only), components.css:178.
    Now: Only "Top three" shows.
    Should: Under "Top three", show the chip and the carried titles. `Queries.carriedFrom`, already used by TodayTaskRow at TodayCards.swift:557, has the data. Source: prototype.
    Tag: FIX
   Done: ✓ cc60746

14. [Low] The tracker sheets word the same choice differently
    Where: MiraFeatures/Today/TrackerFlow.swift:296 and 301 (new tracker: "20 pages a day" with "pages a day" next to the field) and 1037 and 1041 (edit: "So many a day" with a bare field); MiraFeatures/Today/TrackerBuilder.swift:232 and TrackerFlow.swift:262 (`DayPicker` "No day"), but other sheets pass "None" (rule: "Dates are None or a date picker").
    Now: The same goal choice has two labels, and the no-date option is "No day" here and "None" elsewhere.
    Should: Use "N pages a day" with its unit in both sheets, and "None" for the empty date. Source: rules in BRIEF and CLAUDE.md; the other sheets.
    Tag: FIX
   Done: ✓ cc60746

15. [Low] The "+ Add a tracker" tile uses the system font
    Where: MiraFeatures/Today/TrackersGrid.swift:321 (`Text("+").font(.system(size: 22))`); prototype components.css:156.
    Now: The "+" is set in SF.
    Should: Use `LineIcon(.plus, size: 18)` in accent, as the Schedule's + does (TodayCards.swift:342), or a MiraTheme font. Source: the rule that views use MiraTheme fonts only.
    Tag: FIX
   Done: ✓ cc60746
# Today and trackers: UI expert review (interaction and states)

Reviewer lens: buttons, tap targets, sheet flows, shared pickers, states (empty, done, connected or not), undo,
rotation, Dynamic Type, VoiceOver. Code paths are under `Packages/MiraKit/Sources/`. All findings were checked
in the source. Items already ticked in `Design/audit/*` are not repeated here.

1. [High] Rotating the iPad, or resizing the Mac window past 900 pt, closes open sheets and loses typed text
   Where: MiraFeatures/Today/TodayView.swift:53-58 (`switch layout` builds mac / padL / padP / phone as separate branches, so every card below gets a new identity when the layout changes). Sheets owned by those cards: TodayCards.swift:366-367 (routine, calendar event), TodayCards.swift:822 + TrackerBuilder.swift:564-588 (tracker list → new-tracker flow / editor), TrackersGrid.swift:45-47 (mood, amount), TrackerFlow.swift:777-781 (Where did you stop?, find the next thing). Lost state: HandForm `text` TodayCards.swift:83 (Start the day / Close out line), Anytime fold `anytimeOpen` TodayCards.swift:440.
   Now: if someone is halfway through the new-tracker flow, the mood sheet, or Where did you stop? and they turn the iPad, the sheet closes and everything entered is gone. A half-typed intention is cleared and the Anytime fold closes. Only the item editor and Move to (held in TodayView.swift:67-73) survive a turn.
   Should: sheets and half-typed input survive a turn between portrait and landscape. Either hold the sheet state at TodayView level, as `editing` and `moving` already are, or keep the cards' identity stable across layouts. Source: BRIEF ("check iPad portrait AND landscape"); behaviours.md ("Opened from each device shell").
   Tag: FIX
   Done: ✓ dba85d9

2. [High] Buttons on Today that do nothing
   Where: TodayCards.swift:625-628 (habit row: `guard h.source == .manual, !h.rhythm.isAmount else { return }`); TrackersGrid.swift:279-281 (reading/watching tile "Done today" runs only `if todayValue == 0`); TrackerFlow.swift:757-761 (GoalTile for a film or game in the ring or number style: the tap closure does nothing when `unit.isYes`).
   Now: tapping a Health habit or an amount habit in the Habits card animates the press and does nothing. VoiceOver also reads it as a button. The built-in reading/watching tile keeps a solid "Done today" button that does nothing once logged. A film or game tracker in the ring or number style is a tappable tile that does nothing.
   Should: no button does nothing (BRIEF). Prototype today.js:159-163: an auto habit opens its habit sheet. The amount habit should open its log or habit page. ThingTile already shows "Done today ✓" as text, not a button (TrackerFlow.swift:806-821); the older tile should do the same.
   Tag: FIX
   Done: ✓ 618f297, cc60746

3. [High] New tracker and Edit tracker are two different forms with different words and date controls
   Where: TrackerBuilder.swift:584-586 (`.new` → TrackerFlowSheet, `.edit` → TrackerBuilderSheet). Words: TrackerFlow.swift:372-374 "I add it / Apple Health / Count in my calendar" vs TrackerBuilder.swift:270-272 "I type it in / Apple Health / My calendar". Apple Health is a "Where it comes from" option of a number in the flow (TrackerFlow.swift:373) but an "Answer with" style of a daily check in the editor (TrackerBuilder.swift:241). "Progress to a goal" exists only in the editor (TrackerBuilder.swift:277). Dates: the flow's Days until / since is a bare MonthGrid with no "Pick a date" field and no type-in (TrackerFlow.swift:356-361), while its Place "Until" and Finish by use DayPicker (TrackerFlow.swift:262, 303). The editor's DayPicker omits `weekStart` (TrackerBuilder.swift:232, 293), so its month always starts on Monday; the flow passes `session.weekStart`.
   Now: the same tracker is described with different words and options depending on whether it is new or being edited. A countdown date is picked one way when new and another way when edited. The editor's calendar ignores the week-start setting.
   Should: one set of words and options, taken from the approved Design/tracker-flow (steps 2 and 8: "I add it · Apple Health · Count in my calendar"). Every date uses the shared DayPicker with `session.weekStart` (rule: "Dates are None or a date picker"; qa-log.md:111 says tracker "Days until" uses the shared day picker).
   Tag: FIX
   Done: ✓ cc60746

4. [Medium] The edit-tracker sheet doesn't follow the approved flow's sheet layout
   Where: TrackerBuilder.swift:157-189 (one long page: title, then "Save" / "Add to Today" + "Cancel" at the bottom left, plus a ✕ top right) vs TrackerFlow.swift:85-99 (Cancel | title | Next/Add bar at the top, no ✕).
   Now: Add uses a step-by-step bar with the action at the top right. Edit puts the action at the bottom and has two ways to cancel.
   Should: the approved tracker-flow only covers adding. Ask whether Edit should open the same steps already filled in (name → kind → set up) with the Cancel | title | Save bar. That would make Edit a new flow, so it goes to astrid.
   Tag: ASK-ASTRID
   Held for astrid.

5. [Medium] "Not connected" is shown five different ways, and only one can be tapped
   Where: TrackersGrid.swift:343-350 (SourceNote: "Turn on in Settings", a button that opens the Settings front page); TrackerTiles.swift:169 (a custom Health tile always says "From Apple Health", even when Health is off or has nothing today); TrackerTiles.swift:118 (calendar count tile: "Connect your calendar to count", plain text, not tappable); TrackerBuilder.swift:345-347 ("Connect it in Settings › Connections", plain text); TrackerFlow.swift:373-399 (no state at all: choosing Apple Health or Count in my calendar when not connected says nothing, and the "N so far" preview just doesn't appear).
   Now: the same state reads differently on each tile and sheet. Most versions give no way to fix it from where you are.
   Should: one SourceNote everywhere, with the same three states (connected, connected but empty, off). When off, it is a button that opens Settings › Connections. In the flow, show it under the chosen source. Source: behaviours.md "Connected / not connected / denied … once connected, no Connect button anywhere"; SourceNote is already the house pattern.
   Tag: FIX
   Done: ✓ 618f297

6. [Medium] Shortcut links open a place's front page, not the thing they name
   Where: TodayView.swift:237-243 ("Fri ›", VoiceOver "Tomorrow" → `openPlace(.calendar)`); TodayCards.swift:287 ("Plan tomorrow →" → Calendar); TodayCards.swift:617 (Habits "All" → Vision); TodayCards.swift:530 (Anytime "+N more" → Vision); TodayView.swift:384 (item sheet "Project →" → Vision); TrackersGrid.swift:347 ("Turn on in Settings" → Settings). `Place` carries no target (Root/RootView.swift:11-12).
   Now: "Fri ›" and "Plan tomorrow" open Calendar wherever it was, not on tomorrow. "All" and "+N more" open Vision's default tab, not Habits or Anytime. "Project →" doesn't open the project.
   Should: prototype today.js:13 opens /calendar/day on tomorrow; components.js:386 opens /vision/habits; components.js:367 opens /vision/anytime; core-sheets.js:92 opens the project page. Calendar's own "Plan tomorrow" already opens tomorrow (Calendar/CalendarPages.swift:360).
   Tag: FIX
   Done: ✓ 618f297

7. [Medium] Start the day and the Schedule header give different counts for the same day
   Where: TodayCards.swift:144-145 (Start: every Mira event, including the 4-hour-plus work band and untimed ones, plus every calendar event, so calendar events already linked to an entry are counted twice; tasks = all tasks) vs TodayCards.swift:333-338 with 375 and 383-386 (Schedule: events under 4 h, linked calendar events once; tasks = timed tasks and repeating sessions only). TodayCards.swift:330 computes `taskCount` and never uses it.
   Now: the morning card can say "5 events · 9 tasks" while the Schedule under it says "3 events · 2 tasks".
   Should: one count used in both places. The prototype uses `M.sel.counts.today()` for the Schedule header (today.js:16-17) and the ritual grid. CLAUDE.md: no derived number on a screen, so make it a query.
   Tag: FIX
   Done: ✓ 618f297

8. [Medium] Dismissing a card on Today follows four different rules
   Where: TodayCards.swift:154 (Start the day ✕: Command, with an Undo toast "Start the day dismissed"); NoticedLine.swift:97 (✕: silent, no Undo); PlanMyDayCard.swift:52 ("Not now": silent, no Undo, stored in @AppStorage outside Commands); SampleCard.swift:132 (✕ hides the card for good, silently, with no Undo).
   Now: one card can be brought back and three can't. The sample card is hidden permanently by one tap on a 28 pt ✕.
   Should: the same pattern as the prototype's dismiss actions: hide, with a toast that offers Undo (today.js:189 `ritual.dismissStart`, today.js:207 `suggest.dismiss` "Dismissed [undo]"). Rule: every data change returns an Undo.
   Tag: FIX
   Done: ✓ dba85d9

9. [Medium] Logging again when today is already logged behaves differently on each tile
   Where: TrackerTiles.swift:60 and :82 (1-to-5 and Yes/No: tapping the answer that is already chosen inserts another log, MiraDomain/Commands.swift:444-446, and shows another "Logged" toast); TrackersGrid.swift:581-583 (mood sheet: picking the current face logs again); TrackerFlow.swift:808 (ThingTile: once a day, guarded); TrackersGrid.swift:279 (older media tile: a button that does nothing, see 2).
   Now: a daily check that should take one tap a day keeps adding logs and toasts when the chosen answer is tapped again. Yes then No leaves two logs.
   Should: "One tap a day" (TrackerFlow.swift:342; tracker-flow step 8). Tapping the chosen answer again does nothing, and a different answer replaces today's answer, with one Undo.
   Tag: FIX
   Done: ✓ cc60746

10. [Medium] Two reading/watching tiles that log in different ways; neither cover opens the book
    Where: TrackersGrid.swift:232-233 and 296-304 (built-in reading/watching kinds: "+10 pages" adds to a running sum, and "More…" opens AmountSheet, which also adds to the sum) vs TrackerFlow.swift:824 (a thing added through the flow: "Log pages" → Where did you stop?, the page reached). Covers: TrackersGrid.swift:266-270 and TrackerFlow.swift:724-735 have no tap.
    Now: the same book logs as a sum or as a page depending on how the tracker was made. Tapping the cover does nothing.
    Should: the approved tracker-flow steps 6-7 ("Tap the cover to open the book, or Log pages to say where you stopped … you give the page you're on, not a sum"). The prototype tile (components.js:172) has "+10 pages" and a cover that opens the collection item. Ask which logging wins on Today. The cover tap is agreed in both and can be built now.
    Tag: ASK-ASTRID
   Held for astrid.

11. [Medium] Tracker sheets place Done and Cancel differently, and the amount sheet closes silently on empty input
    Where: TrackerTiles.swift:197-207 (AmountSheet: Add + Cancel at the bottom left and a ✕ top right); TrackerFlow.swift:857-863 (Where did you stop?: Cancel | title | Save bar, no ✕); TrackersGrid.swift:578 and TodayCards.swift:407 (mood and routine: ✕ only); TrackerTiles.swift:198-200 (Add with an empty field or 0 just dismisses).
    Now: three different layouts for small tracker sheets. An empty or 0 amount closes the sheet as if it saved.
    Should: one layout for tracker sheets: the approved Cancel | title | Save bar (tracker-flow step 7), or the ✕-only header (SheetHeader), never both. Empty or 0 input is refused with the red border and shake (`PlainField failed`, behaviours.md "rejects empty input with a shake").
    Tag: FIX
   Done: ✓ cc60746

12. [Medium] Tap targets below 44 pt, and a tile button that clips at larger text
    Where: StationerySchedule.swift:479-481 (Schedule task box: 17×17, no extra hit area; the list's Check has a 40 pt area, Components.swift:226); TodayCards.swift:155, NoticedLine.swift:98, SampleCard.swift:133 (✕ 28×28); TodayCards.swift:342 (Schedule + 28×28); TrackersGrid.swift:397 (TileButton fixed `frame(height: 26)`, not minHeight, so text clips at larger sizes, unlike MiraButtonStyle in Toast.swift:208); TrackersGrid.swift:299-303 ("More…"), TrackerTiles.swift:225-231 ("Not yet"), TrackersGrid.swift:347 ("Turn on in Settings"): 11-11.5 pt plain text as buttons.
    Now: the same tick is easy to hit in the Today list and hard to hit on the Schedule. Tile buttons cut off their labels at accessibility sizes.
    Should: at least a 44 pt hit area (contentShape inset, as Check does). TileButton uses minHeight. Source: BRIEF "large text"; Check component sets the house standard.
    Tag: FIX
   Done: ✓ dba85d9

13. [Low] VoiceOver can't open some things a finger can
    Where: TodayCards.swift:580-581 (task row title opens the item via onTapGesture, with no button trait or accessibilityAction); TrackersGrid.swift:189-190 (Health steps tile tap, no trait; sleep adds `.isButton` at :209 and mindful is a Button); TodayCards.swift:516 (Anytime row titles can't be tapped at all; prototype components.js:367 opens the editor); TodayCards.swift:649 (habit rows read "title, sub" with no action, prototype components.js:135 "Log <title>"); TodayView.swift:243 ("Tomorrow" label on a button that opens Calendar, see 6).
    Should: every tap target is a Button, or has `.isButton` and a label that says what it does, matching the tile and row next to it.
    Tag: FIX
   Done: ✓ dba85d9

14. [Low] The same task offers different actions on the Schedule and in the Today list
    Where: TodayCards.swift:585-590 (Today list rows: context menu Edit · Tomorrow · Move to… · Let go); StationerySchedule.swift (blocks and lines: no context menu, only tap to open).
    Now: long-pressing (or right-clicking on Mac) a timed task on the Schedule does nothing; the same press on an untimed task opens the menu.
    Should: same menu on both. Prototype `task.tomorrow` and `task.letgo` handle schedule tasks too (today.js:178-187).
    Tag: FIX
   Done: ✓ dba85d9

15. [Low] The routine sheet opened from Today has no Run it or Edit
    Where: TodayCards.swift:398-427 (RoutineSheet: steps only).
    Now: a routine opened from the Schedule can only tick steps.
    Should: prototype core-sheets.js:111 routine sheet has "Run it" and "Edit". Vision's routines already have both (ipad-gaps.md F4).
    Tag: FIX
   Done: ✓ dba85d9
# Today and trackers: software architect review (Dec 19)

Lens: structural consistency. Each finding was traced in the source. The Swift was read, not built.

1. [High] Close out still shows in the middle of an event (sweep item 9 is not really fixed)
   Where: Packages/MiraKit/Sources/MiraFeatures/Today/TodayCards.swift:36 (MiraDomain/Rituals.swift:10-15 for DayPhase, MiraDesign/Preferences.swift:38 closeFrom = 17*60)
   Now: `minute >= prefs.closeFrom || (phase == .evening && minute >= lastEvent)`. The two parts are joined with OR, so once the time passes closeFrom (default 5 PM, the same minute evening starts) the card shows whatever the events are doing. At 5:30 PM with an event from 5 to 6 PM, Close out shows. The `lastEvent` guard only matters when closeFrom is later than 5 PM, and then it makes the card show *earlier* than the time she set. No test covers this, because the rule lives in a view.
   Should: show the card only once it is past closeFrom and no event is running or still to come (`minute >= closeFrom && minute >= lastEvent`). Sweep item 9 says "Close out can show mid-event" was fixed. Move the rule into a Query (for example `queries.closeOutDue(on:minute:calendar:)`) and test it.
   Tag: FIX
   Done: ✓ 618f297

2. [High] DayRecord is "one per day" with nothing to keep it to one, so a synced store can hold two and Today reads either
   Where: MiraModel/Planning.swift:207-222; MiraDomain/Filing.swift:358-361 (`dayRecord(on:)` → `.first`, no sort, no `deletedAt == nil`); MiraDomain/Rituals.swift:21-26 (`record(for:)` inserts when none is found)
   Now: CloudKit cannot have unique constraints, so two devices that each start, dismiss or close a day, or tick a routine step, before they sync will each insert a DayRecord for the same dayISO. After the sync, `dayRecord(on:)` returns whichever one comes `.first`, so Started, Closed, the intention and doneStepIDs can come and go between launches and devices. A closed day can reopen itself, and routine steps can untick. The query also ignores `deletedAt`, unlike every other query.
   Should: per the CloudKit rule, records that are keyed by a value need merge-on-read. Have `dayRecord(on:)` fold every live record for the day (earliest startedAt, latest closedAt, the union of doneStepIDs, any dismissedStart), and have `record(for:)` merge the duplicates when it writes. Filter `deletedAt == nil`. Add a test that inserts two records for one day.
   Tag: FIX
   Done: ✓ 618f297

3. [High] The countdown widget brings back the "N days until" after the date that sweep item 7 removed
   Where: App/MiraWidgets/WidgetReader.swift:97-99 (Today uses the shared words at Today/TrackersGrid.swift:235 and Today/TrackerTiles.swift:128; MiraCore/DayCount.swift:17-20)
   Now: the widget calls `DayCount.words` and then throws away `words.line` for "until" trackers and rebuilds it as `"day until"`/`"days until"` from `words.big`. Three days after the date, `big` is "3", so the widget reads "3 days until", which is the bug sweep item 7 fixed on Today. The countdown words are also built twice, so they can drift again.
   Should: use `words.line` as Today does (one source: DayCount). Add a widget-reader test for a date that has passed.
   Tag: FIX
   Done: ✓ 618f297

4. [High] "Start the day" counts events differently from the Schedule, even though the code comment says they count the same way
   Where: Today/TodayCards.swift:143-144 against Today/TodayCards.swift:371-386 (Schedule entries) and 333 (Schedule header)
   Now: Start the day counts `items.filter { kind == .event }` plus every calendar event. The Schedule leaves out blocks of 4 hours or more and Mira events with no time, and it drops a calendar event that is linked to a Mira entry (`calendarItemID`). So an event Mira put in Apple Calendar is counted twice in Start the day, and a "work 9 to 5" block is counted as an event in one card but not in the other.
   Should: one Query (for example `queries.eventsToday(on:calendar:)` that returns the Schedule's entries) used by Start the day, the Schedule header, Close out's `lastEvent` (TodayCards.swift:24-29) and Plan my day. Add a test with a linked event.
   Tag: FIX
   Done: ✓ 618f297

5. [High] Sleep "score / rested / short" uses two different formulas on the same screen, and the minutes↔hours conversion is copied in six places
   Where: Today/TodayCards.swift:162 (score = sleep/480, "rested" when 7h or more, otherwise "short"); Today/TrackersGrid.swift:193-200 (score = hours/tracker goal, "rested" at 80 or more, "short" under 60, nothing in between); conversions at TrackersGrid.swift:96, TrackerTiles.swift:162-163, TrackerFlow.swift:451-453, TrackerBuilder.swift:331-332, Onboarding/OnboardingView.swift:281
   Now: 6h 30m in Start the day reads "score 81 · short", while the Sleep tile, with its default 8h goal, reads score 81 and "rested". The derived number is computed in two views and never in a Query. Unit handling is spread out: TrackerFlow stores unit "hours" for sleep (TrackerFlow.swift:453), but the editor's Health chip stores `m.unit`, which is "minutes" (TrackerBuilder.swift:331), next to a goal in hours (line 332). The 480-hour-goal bug (sweep item 6) came from exactly this kind of scattered conversion.
   Should: one domain function for the sleep reading, for example `SleepReading(minutes:goalHours:) -> (score, word)` in MiraCore or a Query, used by both cards. Give HealthMetric a display unit and a conversion (`shownValue`/`shownUnit`/`suggestedGoalShown`) so no view converts by hand. Test both.
   Tag: FIX
   Done: ✓ 618f297

6. [Medium] "N of M done" for today's tasks has three definitions, and the Query meant for it is not used
   Where: Today/TodayCards.swift:444-445 (Today card: tasks with no time only), :214-223 (Close out: every task), :333-334 (Schedule header: timed tasks plus repeats), App/MiraWatchWidgets/MiraComplications.swift:77-79 (all tasks); MiraDomain/Queries.swift:78-82 `taskCount(on:)` ("as Today's header shows them") is fetched at TodayCards.swift:330 into `count` and never read
   Now: on the same screen the Today card can say "3 of 5 done" while Close out says "4 of 8 done". Each count is computed in the view.
   Should: the task totals come from Queries (CLAUDE.md: "Never cache a derived number … on a screen; add a query"). Have `taskCount` take a scope (untimed / all), or add a second query, and remove the dead `count` local. Whether the Today card and Close out should count the same tasks is a product call. Even if they stay different, both counts belong in Queries.
   Tag: FIX
   Done: ✓ 618f297

7. [Medium] Watch and the complication rebuild "habits due" and drop weekStart, so weekly rings differ from Today
   Where: App/MiraWatch/MiraWatchApp.swift:269-271, App/MiraWatchWidgets/MiraComplications.swift:76, 81 (compare MiraDomain/Queries.swift:201-207, Today/TodayCards.swift:608-609, App/MiraWidgets/WidgetReader.swift:47-48)
   Now: both filter `habits().filter { !$0.isPaused && $0.rhythm.isScheduled(on:) }` instead of `habitsDue(on:)`, and call `stats(for:today:)` with no weekStart, so it defaults to Monday. When the week starts on Sunday, a "3 times a week" habit has a different `progress`/`countThisWeek` on the Watch than on Today and the Home Screen widget. The habit filter is copied, so the next change to `habitsDue` will not reach the Watch (sweep item 3 had to fix this same drift on Today).
   Should: the Watch and the complication call `habitsDue(on:)` and pass the user's weekStart.
   Tag: FIX
   Done: ✓ 618f297

8. [Medium] Tapping an amount habit does something different on each surface
   Where: Today/TodayCards.swift:625-628 (`guard h.source == .manual, !h.rhythm.isAmount else { return }`: the ring is a Button that does nothing); App/MiraWatch/MiraWatchApp.swift:280 (`log(h)` with no value, which adds 1); Vision/HabitsAndAnytime.swift:239-241 (adds goal/2)
   Now: the same "8 glasses" habit does nothing on Today, adds 1 on the Watch, and adds 4 in Vision. A Health-sourced habit's ring on Today is also a silent button.
   Should: one rule for an amount habit's quick log (for example `HabitRhythm.quickStep`, in MiraCore) used everywhere, and no button that does nothing (brief: "No button does nothing").
   Tag: FIX
   Done: ✓ 618f297, cc60746

9. [Medium] A ticked Anytime task disappears from Today with no Undo
   Where: Today/TodayCards.swift:515 (`session.performQuietly { $0.toggleDone(entry) }`); MiraDesign/MiraSession.swift:112-121; Vision/HabitsAndAnytime.swift:862
   Now: `anytime()` returns only open tasks (Queries.swift:102), so a ticked task leaves the fold at once, and `performQuietly` drops its Undo. Vision's Anytime list uses `session.tick(e, leaves: true)` for this exact case, and MiraSession's own rule says a tick that leaves the screen gets a toast.
   Should: `session.tick(entry, leaves: true)`, the same as Vision.
   Tag: FIX
   Done: ✓ 618f297

10. [Medium] "+ Glass" on the water tile is a write with no Undo until the goal is reached
    Where: Today/TrackersGrid.swift:107-121
    Now: a water log under the goal runs `performQuietly` and shows nothing. There is no minus, so a mistaken tap stays in the store. Every other tracker log on this grid shows its Undo (line 119, the mood at 582-583). README: "every command returns an Undo that the toast offers."
    Should: show the Undo toast for every water log (it can be a quiet one), or add a way to take a glass back on the tile.
    Tag: FIX
   Done: ✓ 618f297

11. [Medium] The thing tracker's tile and goal save on every tap and keystroke inside a sheet that has Save and Cancel; Undo is thrown away
    Where: Today/TrackerFlow.swift:1033-1045, 1059-1063 (ThingSetupFields → `performQuietly { setUp(...) }` from `onChange(of: perDay)`); used at Today/TrackerBuilder.swift:226 inside the sheet whose Save/Cancel are at :179-181. Also TrackerBuilder.swift:395-397
    Now: picking a tile style or typing "2", "20" writes to the store each time. Cancel keeps those writes, and the Undo is dropped. Clearing the field writes 20 (`Double(perDay) ?? 20`). This is the same pattern as the note-typing bug in the sweep (Library 2). When an edit both swaps the book and renames it, the edit save calls `session.perform` twice, so two toasts appear and the visible Undo takes back only the rename, even though `Undo.combined` exists (TrackerFlow.swift:802).
    Should: keep the tile and goal in the sheet's state and save them in the sheet's single Save, as one `Undo.combined` with the follow and update commands. Cancel then changes nothing.
    Tag: FIX
   Done: ✓ cc60746

12. [Medium] A "number" tracker's running total is worked out in the view, and the widget shows a different number
    Where: Today/TrackerTiles.swift:138 (`(c.start ?? 0) + runningTotal(...)`); App/MiraWidgets/WidgetReader.swift:76 (`value = t.total(on: today)`, which the `.number` look shows at App/MiraWidgets/TrackerWidget.swift:220-228); MiraDomain/TrackerFlow.swift:36-38 (`reached` uses `config.startAt`); MiraCore/TrackerConfig.swift:80, 94
    Now: a "saving for Japan" total with a goal reads "1,250 of 3,000" on Today but only today's amount ("50 of 3,000") on the widget. The "where it started" offset is stored in two config fields that mean nearly the same thing: `start` for numbers and `startAt` for things. Things add it up in a Query (`reached`), numbers in the view.
    Should: one Query (for example `queries.trackerValue(t, on:)`) that returns what a tile shows (today's total, the running total with its start, a calendar count or a Health value), used by Today, the widget and the Watch. Fold `start` and `startAt` into one field through a migration, or at least name what each one means.
    Tag: FIX
   Done: ✓ dba85d9

13. [Medium] EventKit and HealthKit are read again on every render and on every data change, on the main actor
    Where: Today/TodayCards.swift:127-129 (`calendarEvents`, a synchronous `EKEventStore.events(matching:)` through MiraServices/Calendars.swift:165-169 plus a `hidden()` store fetch), called from RitualCard (:27), StartCard (:144), ScheduleCard (:319) and PlanMyDayCard (:62); Today/TrackersGrid.swift:48 (`.task(id: …session.revision…)` reruns `refreshHealth()` and every tracker's Health query and calendar count at :71-90)
    Now: one Today render does four EventKit fetches on the main thread. Every tick, log or edit bumps `session.revision`, which reruns all Health queries and every month-long calendar count. Values can also briefly disagree between cards that read at slightly different times.
    Should: have Connections hold today's events and Health readings, refreshed on its own revision (the EventKit change notification, the Health observer, a day change), and have views read that snapshot. The tracker `.task` id should not include `session.revision`.
    Tag: FIX
   Partly done: dba85d9 stops re-reading Health on every data change (the tracker task is keyed on today, the connections revision and the tracker ids). The shared Connections snapshot comes with Calendar architect #1.

14. [Medium] Health sleep and mindful minutes add up overlapping samples
    Where: MiraServices/Health.swift:201-207 (sleep), 212-213 (mindful)
    Now: every asleep sample from every source is added up. With an Apple Watch plus the iPhone or a third-party sleep app, the same night is counted more than once, so Today can show "14h" and a score of 100. The 6 PM-to-midnight window (:196) also means tonight's sleep counts for both today and tomorrow.
    Should: merge the sample intervals before adding them up (or read the sources Health prioritises), and end the window at the next morning's cut-off rather than at midnight. A test belongs in MiraCore: interval merging is plain Swift.
    Tag: FIX
   Done: ✓ dba85d9

15. [Low] "Hide for today" is stored three ways on one screen
    Where: MiraDomain/Rituals.swift:42-50 (Start the day: DayRecord.dismissedStart, synced, with Undo); Today/PlanMyDayCard.swift:16, 52 (`@AppStorage("MiraPlanDismissed")`, this device only, no Undo); Today/NoticedLine.swift:12, 97 (`@AppStorage("mira.noticedHidden")`, a different key style, no Undo)
    Now: hide Start the day on the iPad and it is gone on the iPhone too. Hide Plan my day or Mira noticed, and it comes back on the other device, with no Undo toast.
    Should: one mechanism. Either put all three on DayRecord through Commands with an Undo, or keep all three as device-local preferences behind one helper with one key scheme. Which one is a product call, but they should match.
    Tag: FIX
   Open: waits for DayRecord.hiddenCards from the parts 8–9 schema; done when that merges.

16. [Low] Leftover code paths repeat tracker logic with different maths
    Where: Today/TrackersGrid.swift:255-310 (`mediaTile`: progress from `runningTotal`, ignoring `startAt`; "N days so far" counts every log at :275); compare ThingTile at Today/TrackerFlow.swift:716 (uses `reached`) and the widget at App/MiraWidgets/WidgetReader.swift:162 (counts distinct days). Also TrackerBuilderSheet's new-tracker branch (Today/TrackerBuilder.swift:399-407), which is only ever opened for edits (:582-585) and makes every new tracker `.custom`, unlike TrackerFlowSheet.add (TrackerFlow.swift:432-447)
    Now: reading and watching trackers now resolve to `.thing` (MiraModel/Library.swift:76-77), so `mediaTile` is reached only by a stored config with no mode. It and the builder's "new" branch are second copies that already disagree with the live paths.
    Should: delete both, or send them to the live code (ThingTile, TrackerFlowSheet).
    Tag: FIX
   Done: ✓ cc60746

17. [Medium] Most of the Today sweep fixes have no test, because the fixed logic lives in views
    Where: Packages/MiraKit/Tests/MiraDomainTests/TodaySweepTests.swift:10 ("one test per fix") covers items 1, 3 and 4. MiraCoreTests/DayCountTests.swift covers 7. Items 2, 6, 9, 10, 12 and 15 have none.
    Now: the fixes for 6 (sleep goal in hours, TrackerFlow.swift:449-453), 9 (event count and close-out timing, TodayCards.swift:24-36, 143-144) and 10 (no empty intention, TodayCards.swift:58-62) sit in SwiftUI bodies that can't be tested. Findings 1, 3, 4 and 5 above are those same items drifting again.
    Should: move these rules into Queries or MiraCore (see findings 1, 4 and 5) and add the missing tests to TodaySweepTests, so it really has one test per fix.
    Tag: FIX
   Done: ✓ 618f297, cc60746, dba85d9
