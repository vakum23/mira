# Calendar: designer review (visual consistency)

Reviewer: designer. Scope: `Packages/MiraKit/Sources/MiraFeatures/Calendar/*` and the MiraDesign pieces it uses,
against `Design/prototype/js/pages/calendar.js`, `css/pages/calendar.css` (including its "review 3" overrides at the
end), `css/schedule.css` and the shots `phone|padP|padL|mac-mid-_calendar_*.png`. Paths below are relative to
`/home/user/mira/Packages/MiraKit/Sources/MiraFeatures/` unless they say otherwise.

1. [High] Calendar day Blocks draws the same schedule differently from Today
   Where: Calendar/CalendarPages.swift:168-192, Calendar/CalendarKit.swift (CalLine routine, lines 325-330 of the file), Today/TodayView.swift:184, Today/TodayCards.swift:345-392
   Now: Day > Blocks reuses `StationerySchedule` (good, so the start-to-end blocks match), but it passes different settings and data. (a) The iPhone hour is 40 pt in Calendar (`hourHeight: layout == .phone ? 40 : 42`, line 177) and 52 pt on Today's iPhone, so the same 30-minute block is about 20 pt tall in Calendar and 26 pt on Today. (b) On iPad and Mac Calendar asks for a 110 or 124 pt margin (line 178), so the pink margin rule is drawn, but it passes no `notes` and no `sunset`, which leaves an empty margin column. Today fills that column with Mira's notes. (c) A routine shows "4 steps" in Calendar but "1 of 4 steps" on Today, and tapping it does nothing in Calendar, because `CalLine.routine` has no `thing` and `tap(_:)` only opens a `thing`. Today opens `RoutineSheet`. (d) The empty state reads "nothing on the calendar" in Calendar and "Nothing planned. Write it on your page and I'll put it here." on Today.
   Should: For today, the Blocks view should show what the Today Schedule card shows: the same hour height per device, the same margin notes and sunset, the same routine label, and a routine that opens on tap. On another day, pass `marginWidth: 0` when there are no notes so no empty margin is drawn. Sources: the rule that Today's blocks run from start to end (astrid) and the brief's "two screens doing the same thing differently"; prototype `U.schedule` is shared by both pages.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

2. [High] Fixed hex colours and shadows throughout Calendar break dark mode and the themes
   Where: Calendar/CalendarPages.swift:12-13 (work band), 323, 330, 335, 346, 866, 870, 878, 947, 951, 972, 983-984, 990, 1003, 1050, 1114, 1130, 1275, 1380, 1388, 1390, 1617; Calendar/CalendarKit.swift:115, 120, 124, 163, 166 (CalRing and WeekPips)
   Now: There are 23 `Color(miraHex:)` and several `Color(red: 0.35, green: 0.24, blue: 0.08)` shadows. Examples: the past-day card is `#FDFBF7` (WeekList), the now block `#FFF9EE` (WeekBlock), the month thumbnail paper `#FFFEFB`, the out-of-month numbers `#D3CBBE`, the ring track `#ECE5DA`, the done disc `#3A332C`, and the handwriting navy `#2E3A5A` on cards. In the Ink, Forest, Plum and Midnight themes (MiraDesign/Palette.swift:32-41) these become near-white cards on a dark page, or dark navy writing on a dark card, and the done ring nearly disappears.
   Should: Use MiraTheme tokens only (CLAUDE.md: "Views use MiraTheme colours and fonts only"). Use `card` and `cardWarm` for paper, `faint` and `line` for out-of-month and pip edges, and `checkRing`, `checkDone` and `checkTick` for the ring. Add tokens for the hand navy and the work band, each with a dark value. The prototype gives the dark values for multi-day bars: `css/pages/calendar.css:791`.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

3. [High] The iPhone header does not match the prototype, and iPhone loses half the views
   Where: Calendar/CalendarKit.swift:272-275 and 319-321 (`CalHeader` phone branches), 294-299 (kicker); Calendar/CalendarView.swift:142-161
   Now: On iPhone the top row is a capsule `MiraSegment` for Day/Week/Month/Year. Under it are a centred kicker ("TODAY") over the title, then a second capsule segment for the views. The views are only Agenda/Blocks/Journal, Spread/Blocks/List, Spread/Grid/Due and Glance/Lists/Ahead.
   Should: Match the prototype `head()` phone branch (calendar.js:320-325) and `phone-mid-_calendar_*.png`. Row 1: ‹, then an amber dot and the title with ⌄ (no kicker text), then ›, then a "Today" text link and a view pill such as "Agenda ⌄" that opens the View sheet. Row 2: italic Day · Week · Month · Year words with the highlighter, the same section-tab look as iPad. The phone view lists are `PVIEWS` (calendar.js:290-293). Day adds To do or Done, and Habits, on other days. Week is List, Blocks, Spread, Habits, Projects. Month is Grid, Due, Spread, Habits, Projects. Also noted in Design/audit/all-gaps.md E.1-E.2 (not ticked).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

4. [Medium] iPhone Week opens in Blocks; the prototype opens in List
   Where: Calendar/CalendarView.swift:17 (`weekStyle: WeekStyle = .blocks` for every layout)
   Now: Every device opens Week in Blocks, so iPhone gets the strip plus a three-day hour grid.
   Should: iPhone defaults to List (prototype `M.view.calPV.week = 'list'`, calendar.js:289; shot `phone-mid-_calendar_week.png`). iPad and Mac keep Blocks (`calV.week = 'time'`).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

5. [Medium] Week List leaves out multi-day events and moved items
   Where: Calendar/CalendarPages.swift:903 (`dayCard` takes `reader.lines` only; `lines()` skips `extraDays > 0`, CalendarKit.swift `guard e.extraDays == 0`)
   Now: A day card never shows "mom visits". Multi-day events don't appear at all in Week List, although Day, Week Blocks, Month and Year all show them.
   Should: Show grey span bars ("mom visits · day 1 of 5") at the top of each day card, styled like `DayStrip`. Show moved lines as "↺ title · moved to Anytime" in faint italic. Source: `phone-mid-_calendar_week.png` and Design/audit/all-gaps.md E.4.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

6. [Medium] The iPhone month marks days differently from the prototype and from the week strip
   Where: Calendar/CalendarPages.swift:1283-1290 (compact dots), 1342-1346 (selected = `accentSoft` cell, today = amber number only), 1190-1193 (selected day shown as `DayMainCard` agenda)
   Now: The selected day tints the whole cell in `accentSoft`. Today is amber text only. Multi-day events become one more ink dot. Under the grid sits a full Agenda card titled "Agenda" with the any-time list.
   Should: The selected day gets an ink disc behind the number. When the selected day is today, the disc is amber with white text (`.mc.on b`, `.mc.today.on b`, calendar.css:352-354). Spans become labelled bands under the numbers (`.mc-band`, calendar.css:781-791). The card below is the same day card as Week List: "THU 17 · today · ✎ wrote", rows, "+8 more" (`phone-mid-_calendar_month.png`).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

7. [Medium] The iPhone week strip styles "picked" differently from the prototype and from the month
   Where: Calendar/CalendarPages.swift:593-631 (`PhoneWeekStrip`)
   Now: The seven days sit in one bordered card. The picked day gets an `accent2` 45% circle, and the three days shown get a `paper2` band.
   Should: Seven separate small cards with the card shadow. Shown days are `on` = ink fill with paper text, lifted 2 pt. When one of them is today it is amber with white text (`.wk-strip`, `.wks.on`, `.wks.on.today`, calendar.css:474-481). The same ink-means-picked and amber-means-today rule as the month (finding 6).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

8. [Medium] Today highlights the prototype removed are still drawn
   Where: Calendar/CalendarPages.swift:258-262 (agenda now-row gradient), 1342-1344 (month today cell gradient, line 1343), 776 and 822 (week today column and no-time tint)
   Now: The now row in Agenda has an amber gradient wash. Today's month cell has an amber gradient. Today's week column and no-time cell are tinted with `accent2`.
   Should: No background on these. The now pill, the now line and the amber date already mark them. Prototype review 3: `.ag-row.now, .pl-r.now, .mg-c.today, .due-r.today { background: none }`, `.mg-c.today { background: none !important }` and `.wk-col.today { background: none }` (calendar.css:734, 795, 813). The now row's title goes weight 500 instead (`.ag-row.now .ag-t`, calendar.css:796).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

9. [Medium] The work band is a filled block on Week but a thin label in Agenda
   Where: Calendar/CalendarPages.swift:788-797 (`WeekGrid.column` fills `workFill` across the band's height); compare 134-144 (Agenda draws a dashed rule and an italic label)
   Now: On Week Blocks, "work from home 9–5" is a tan rectangle behind every weekday column. In Agenda it is a one-line italic label.
   Should: A thin 1.2 pt tan rule down the left of the column, with the small caps label on the first day only (`.wk-band { background: none; border-left: 1.2px solid rgba(168,143,106,.5); width: 0 }`, calendar.css:797). That keeps the grid paper-white like the Day view.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

10. [Medium] Week Blocks don't run start to end for short items and drop routines
    Where: Calendar/CalendarPages.swift:781 (`$0.glyph != .routine`), 803 (`max(duration, min(38 or 52, room))`)
    Now: A 15-minute task on the week grid grows to 38 pt, or 52 pt in narrow columns, so it reaches past its end time. Routines that show in Day Agenda and Day Blocks vanish from the week. The week block also uses `KindGlyph(.habit)` for a repeat, while Day uses `LineIcon(.loop)` (CalendarPages.swift:855 against CalendarKit `LineGlyph`), so the same thing gets two different icons.
    Should: Keep blocks at their true start-to-end height, as Today and Day Blocks do (a short item becomes a slim line that is still tappable; StationerySchedule.swift:241-245 and its block note). Show routines with the ≡ glyph. Use one loop glyph everywhere. Source: astrid's start-to-end rule, and consistency with Day.
    Tag: FIX
    Not done yet: next, after the iPhone fix and build 6 went first

11. [Medium] The Anytime · Inbox tray sits in the wrong place on iPhone and iPad portrait
    Where: Calendar/CalendarView.swift:109-113 (overlay at the bottom for Week Blocks and List on every layout), Calendar/CalendarPages.swift:586 (60 pt spacer)
    Now: A frosted tray floats over the bottom of the scroll on every device, so on iPhone it also sits on the word bar.
    Should: iPhone: a small pill "Anytime 12 · Inbox 6 ›" under the header (`phone-mid-_calendar_week.png`). iPad portrait: the tray inline under the reset card (`tray(ctx, iso, { inline: true })`, calendar.js:577). Only iPad landscape and Mac keep the floating tray at the foot (calendar.js:578). The pill copy is also "Anytime 12 · Inbox 6", where Swift has "Anytime · 12   Inbox · 6".
    Tag: FIX
    Done: ✓ 36becd6

12. [Medium] Year › Lists looks like a settings form, not the stationery lists
    Where: Calendar/MasterListsView.swift:104-110, 143-155 (`Image(systemName: "ellipsis")`), 163-174 (lines in `Fonts.body` Inter, actions only in a long-press `contextMenu`)
    Now: Each list is a generic `CardHeader` with an SF Symbol ⋯ menu. Lines are in Inter. Edit, Send to Anytime and Delete are hidden behind a long press. "New list" is a card with a grey field and an Add button.
    Should: Use LineIcon, not SF Symbols. The title is inline-editable serif. Lines are in her hand (Caveat, navy) on 34 pt ruled lines. The "→ Anytime" action shows on touch devices. The add line is in the hand in `accentInk`. "New list" is a dashed card: "+ / New list / you name it" (calendar.css:426-436, calendar.js:697-700). This is also the only Calendar screen whose actions are hidden from touch users.
    Tag: FIX
    Done: ✓ 36becd6 (the link rule lives in the shared timeline, by the event not its occurrence, with a test)

13. [Medium] Year › Ahead styles its marks and "today" differently from the rest of Calendar
    Where: Calendar/AheadTimeline.swift:28-31, 54-66, 75-82
    Now: "Today" is a small amber dot with accent-ink text, where everywhere else uses the amber "now" pill. Birthdays get an `accent2` amber dot, which breaks the rule that colour means time or state. The relative time is Inter 12 in `sub`, the detail is Inter 11.5 and the date is serif 19 with "Thu".
    Should: The today row is the bead plus a white-on-amber "today · Dec 17" pill, like `NowRow` (`.tl-now`, `.tl-nowt`, calendar.css:446-449). A birthday is an event: a hollow ink ring (`k: 'ev'`, calendar.js:706). Hard is the ink disc with its double ring (`.tl-mk.hard`). The detail is italic serif 12.5 in `faint`. The relative time is Inter 600 11 in `faint`, or amber when soon, and the title goes weight 500 when soon. The date is serif 22 over an uppercase weekday (calendar.css:456-466).
    Tag: FIX

14. [Low] The Written card's link and count don't match the prototype or the rest of Calendar
    Where: Calendar/CalendarPages.swift:387-396
    Now: The header is "Written" with "Page →", which opens the Notebook place. The overflow says "+ more" with no number, and there is no meta line.
    Should: Use "Written · {page heading}" with "Journal →", which switches this day to its Journal view. The overflow is "+5 more", the "+N more" every other Calendar list uses (calendar.js:438-441; shot `padL-mid-_calendar_day.png`).
    Tag: FIX

15. [Low] iPhone agenda shows notes the prototype hides, and "+N more" changes colour between views
    Where: Calendar/CalendarPages.swift:241-243 (AgendaRow sub on all layouts); 764 and 943 (`accentInk`) against 1320 (`accent`)
    Now: On iPhone each timed agenda row has an italic note ("Zoom", "grace community") squeezing the title. "+N more" is amber in Month but `accentInk` in Week List and Week Blocks.
    Should: Hide the note on iPhone (`.dev-phone .ag-s { display: none }`, calendar.css:801; `phone-mid-_calendar_day.png`). Use one colour for "+N more", amber (`.mg-more` and `.more` use `--acc`).
    Tag: FIX

Not re-reported: week start Sat in the sheet, calendars sheet scrolling, iPad header (ipad-gaps 4.1 ticked), and the
tray "Move to" sheet. Hard deadlines as a filled disc in Month and Due but a ring on Year Glance follow the prototype, so
they are not flagged.
# Calendar: UI expert review (interaction and states)

Reviewer lens: navigation between views and dates, taps on events, days and empty slots, add flows, shared pickers,
connected / refused / no-calendar states, all-day and overnight events, many events, rotation and layout,
Dynamic Type, VoiceOver, and where Calendar handles something differently from Today. Code paths are under
`Packages/MiraKit/Sources/` unless they start with `Design/` or `App/`. I checked every finding in the source.
I left out items already ticked in `Design/audit/*`, items listed there as "not yet" (jump scale, phone view sets,
Due earlier fold, span editing), and Today's "links open the front page" (today-ui.md #6), which also covers
Calendar's "All" and "Projects" links.

1. [High] All-day and overnight events disappear or move depending on the view, and Today shows them differently again
   Where: MiraServices/Calendars.swift:179 (an event from 10 PM to 1 AM gets `extraDays: 1`); MiraFeatures/Calendar/CalendarKit.swift:52 (`guard e.extraDays == 0 else { continue }`) and :66-70 (spans); CalendarPages.swift:132 (Agenda "any time" leaves out events: `$0.glyph != .event`), :169 (Blocks: timed only), :289-299 (DayStrip: spans and deadlines only), :681 and :741 (Week Blocks: the all-day row shows spans only, and the no-time row shows tasks only), :105 (header count includes the hidden all-day events), :903 and :1266 (Week List and Month do show them); Today/TodayCards.swift:128 (`!$0.isAllDay && $0.day == day`). Prototype calendar.js:335 (`strip` shows a single all-day event as a plain chip, `cs-span plain`).
   Now: a one-day all-day event (a birthday, a holiday, "Day off") counts in the Day header ("1 event") but shows nowhere in Day › Agenda, Day › Blocks or Week › Blocks. It does show in Week › List and Month. A timed event that crosses midnight loses its time everywhere in Calendar: it becomes a "· day 1 of 2" all-day chip on Day, an all-day bar on Week, a multi-day bar on Month and Year, and "multi-day" in Ahead. On Today the same event is a timed block from 10 PM, and Today never shows all-day events at all.
   Should: one rule in every view. A single-day all-day event is a plain chip in the day strip and sits in the Week all-day row (prototype `strip`). A timed event that crosses midnight stays a timed block from its start time on its first day. Today and Calendar read events through the same rule.
   Tag: FIX
   Done: ✓ 36becd6 (one timeline: overnight stays timed, all-day shown in every view)

2. [High] Calendar buttons that do nothing: routines, and the habit ring on any day but today
   Where: CalendarKit.swift:59-61 (a routine line has `routine` but no `thing`), CalendarPages.swift:190-192 (`tap` only opens a `thing`), which is reached from the Agenda title button (:234) and from Blocks `open` (:181). Habit ring: CalendarKit.swift:200-207 (`guard day == today, h.source == .manual, !h.rhythm.isAmount else { return }`, VoiceOver label "Log <habit>"). Title: CalendarKit.swift:209-214 (plain text). Today: TodayCards.swift:360 (a routine opens RoutineSheet). Prototype calendar.js:252 (the ring is a button only when it's today, the habit isn't an amount and it's due; otherwise it's a plain span) and the habit title `data-route="/vision/habit"`.
   Now: tapping "Morning routine" in Day › Agenda or Day › Blocks does nothing. Today opens its steps for the same tap. On a past or future day, and for Health or amount habits on any day, the ring is a pressable button that does nothing, and VoiceOver reads "Log Walk". The habit name can't be tapped.
   Should: a routine opens RoutineSheet for that day, as Today does. The ring is a button only when a tap logs something (prototype rule); otherwise it's a plain ring. The habit name opens the habit. Rule: no button does nothing.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

3. [High] Calendar's "+" opens a blank editor, but Today's "+" opens Add anything
   Where: CalendarPages.swift:111 → CalendarView.swift:223-225 (`EditorTarget(mode: .new(EntryDraft(day: day)))`, which opens the ItemEditor form), also used by the phone month card (CalendarView.swift:96). Today: TodayCards.swift:341 (`openAdd()` → Add anything). `AddAnythingSheet.day` exists for this case ("the day the sheet was opened from", Root/AddSheet.swift:12-13), but nothing passes it (Root/RootView.swift:145). Prototype calendar.js:381 (`sheet: 'add', data: { kind: 'event', date: iso }`) and :398 (Due "+ Add" → `add` with the date).
   Now: Calendar's + opens the full item form with empty fields. Today's + opens the write-it-how-you'd-say-it sheet. Two add flows for the same button.
   Should: Calendar's + opens Add anything for that day (pass `day`), as the prototype does. A day with no time in the text lands on the day shown, not today.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

4. [Medium] Calendar forgets the view, the scale and the date whenever you leave it
   Where: Root/RootView.swift:313 (`case .calendar: CalendarView()` is rebuilt on every visit); CalendarView.swift:14-19 (period, anchor and the four view styles are @State). Links out of Calendar: CalendarPages.swift:337 ("Open the page"), :358 ("Open Today"), :389 ("Page →"), WeeklyReset.swift:198 ("Sort the Inbox"), the "All" and "Projects" links, and the tab bar. Prototype calendar.js:281 and :288 (`M.view.calV` / `calPV` keep the chosen view per scale for the session, and routes carry the date).
   Now: someone looks at Week › List for next week, taps "Page →" on a day, then comes back to Calendar. They land on Day › Agenda for today, and each scale's view choice is back to its default.
   Should: keep the scale, the date and each scale's view when you leave and come back, as the prototype does (hold them in the session or in scene storage, not in the view).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

5. [Medium] Jump to a date skips the shared date picker: no type-in, and an extra Go tap
   Where: CalendarView.swift:247-266 (a bare `MonthGrid`, Cancel and Go, `.presentationDetents([.medium])`). The shared `DayPicker` has the type-in field (MiraDesign/Pickers.swift:146-152). Prototype calendar.js:877 (`U.datePicker('jumpD', { open: true })`, with the "or type: next fri, jan 9, june…" field, pickers.js:83) and :853 (picking a day jumps at once).
   Now: you can't type "jan 9". You pick a day and then also have to press Go. Every other date in the app can be typed.
   Should: the shared picker, open, with its type-in field. Picking or typing a date jumps and closes the sheet (prototype). Rule: shared pickers only.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

6. [Medium] iPad layout switches at a different point from Today
   Where: CalendarView.swift:55 (`width >= 880 ? .padL : .padP`) vs Today/TodayView.swift:40 (`width >= 880 && (height == 0 || width > height)`).
   Now: on a 13-inch iPad in portrait (1032 pt wide), Today uses the portrait layout and Calendar uses the landscape one. This also happens in a tall Stage Manager window. Turning between Today and Calendar changes the layout family.
   Should: one rule for portrait and landscape, as Today has (BRIEF: check iPad portrait AND landscape; the portrait prototype is the spec).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

7. [Medium] Mac: the ← and → keys don't step to the previous or next period
   Where: CalendarKit.swift:291 and :312 (prev and next buttons, no keyboard shortcut); App/Mira/MiraApp.swift:133-143 (the Go menu has no Calendar commands). Prototype calendar.js:857-862 ("Mac: arrows step to the previous / next period", skipped while a sheet or text field has focus).
   Now: on Mac the only way to page through days or weeks is clicking the small chevrons.
   Should: ← and → step the period while no field or sheet has focus (prototype).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

8. [Medium] VoiceOver: unnamed ticks, taps that aren't buttons, and counts that don't match what's drawn
   Where: CalendarPages.swift:227 (Agenda tick says "Mark done" or "Mark not done" with no title, for habit repeats too), :467-470 (Due tick, no label), :928-930 (Week List tick, no label); :693, :811 and :936 (week bars, week blocks and Week List titles open with `onTapGesture`; :880 merges the block with no button trait); :1627-1647 (a Year day is read as its number only, and its deadline or event mark is never spoken); :1353 (a Month cell is read as "N things" counting events and tasks, while its dots at :1285 also count deadlines and multi-day bars); :605 and :624 (phone week strip counts `items(on:)`, which includes notes and let-go items and leaves out calendar events). Today: StationerySchedule.swift:483 and :490 ("Mark <title> done", "Log <title>").
   Now: in a list of tasks VoiceOver says "Mark done, button" over and over. Week blocks and List titles aren't announced as buttons. Year deadlines are invisible to VoiceOver. Counts read aloud differ from the dots on screen.
   Should: the same labels as Today ("Mark <title> done", "Log <title>"), real Buttons for anything that opens something, and labels for Year and Month days that say what is marked, counted the way the cell draws it (and the way `CalendarReader.things` filters).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

9. [Medium] Large text: Calendar's grids have no size limit, unlike Today's schedule
   Where: Today caps its hour grid (StationerySchedule.swift:79, `.dynamicTypeSize(...DynamicTypeSize.xLarge)`). Calendar has fixed heights with scaling text: CalendarPages.swift:648 and :690-696 (week hours, and all-day bars 24 pt tall in 27 pt rows), :1631 (Year day cells `maxHeight` 19 or 24), :298 and :305 (day strip chips 24 pt), :222 (agenda time column 64 pt), :613 (phone strip 32 pt disc); CalendarData.swift:117 (EventSheet `.height(320)`); CalendarView.swift:266 (Jump sheet `.medium`, no scroll).
   Now: at the larger accessibility sizes, week block and bar titles are clipped, Year dates overflow their cells, agenda times truncate ("10:0…"), and the event sheet clips its own text and Close button (the long-title fix in sweep #13 doesn't cover large text).
   Should: the same approach as Today. Cap the fixed grids (Week Blocks, Year Glance, month cells) at xLarge. Let chips, the time column and the sheets grow or scroll.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

10. [Medium] Things before 7 AM vanish from Blocks views; Today folds them into "Earlier"
   Where: CalendarPages.swift:177-181 (Day › Blocks uses StationerySchedule from 7 with no `foldBefore`; `visible` drops earlier entries, StationerySchedule.swift:57), :781 (Week › Blocks: `($0.start ?? 0) >= h0 * 60`). Items at 11 PM or later are placed below the 7–23 grid (:800, :820). Today: TodayCards.swift:351 (`foldBefore`: an "Earlier" line).
   Now: a 6:30 AM run shows in Day › Agenda but not in Day › Blocks or Week › Blocks, with no hint that anything is missing. An event from 11:15 PM is drawn off the bottom of the grid.
   Should: Day › Blocks folds early items into "Earlier", as Today does (the component already supports it). Week › Blocks shows a marker, or widens its hours, when a day has items outside 7–23. The prototype cuts at 7 too (calendar.js:488), but only because its sample data has nothing earlier.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

11. [Medium] Due list rows do nothing
   Where: CalendarPages.swift:1492-1514 (rows are plain HStacks). Prototype calendar.js:625 (the date is a button to that day; a task row has its own tick).
   Now: Month › Due lists deadlines, but tapping one does nothing. Every other list in Calendar (Ahead, Week List, Month cells) opens the day.
   Should: tapping the date or the row opens that day (prototype).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

12. [Medium] Master list lines hide their actions behind a long press
   Where: MasterListsView.swift:163-173 (Edit, Send to Anytime and Delete are only in `.contextMenu`); :176-178 (adding a line drops focus). Prototype calendar.js:699 (each line is editable in place, with "→ Anytime" and "×" buttons always showing; :843 puts focus back in the add field).
   Now: nothing on a line says it can be changed, sent or deleted. On iPad without a pointer you have to know to long-press. After adding a line you have to tap the field again for the next one. Day › Due keeps focus for the next line (CalendarPages.swift:501).
   Should: visible "→ Anytime" and delete on each line and edit in place, as in the prototype. Keep focus in "Add a line" after adding, as the Due card does.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

13. [Medium] Dragging to plan isn't built and isn't in any gap list
   Where: Prototype calendar.js:744-762 (`mountDnD`: drag a block, an untimed task, or an Anytime or Inbox chip from the tray onto a day or an hour in Week › Blocks, onto the no-time lane or onto the strip; `moveThing` toasts "<title> · Fri at 2 PM" with Undo). App: no `draggable`, `dropDestination` or `onDrop` anywhere in MiraFeatures/Calendar; the tray chip opens Move to (CalendarPages.swift:1148).
   Now: on iPad and Mac the week grid can't be planned by dragging, which is the tray's main use in the prototype. It isn't listed in all-gaps.md, ipad-gaps.md or behaviours.md.
   Should: drag and drop on iPad and Mac as in the prototype, through Commands with Undo. Keep the tap → Move to as the iPhone and VoiceOver path.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

14. [Low] An item opened from Calendar has no "Open the day" and no "Check off late"
   Where: CalendarView.swift:218 opens the shared ItemDetailSheet (Today/TodayView.swift:361-420); EventSheet (CalendarData.swift:93-126) has only Close. Prototype calendar.js:925 (`cal-item`: "Check off late" on a past day, no Move to on a past day, and "Open the day"), :984 (`cal-span`: "Open the first day").
   Now: tapping an item in Week or Month opens its card, but the card can't take you to that day. A past task offers "Mark done" and "Tomorrow" as if it were today's.
   Should: when the sheet is opened from Calendar, offer "Open the day" (and "Open the first day" for multi-day events). On past days say "Check off late" and leave out Tomorrow and Move to (prototype).
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

15. [Low] Connected and refused states in Calendar differ from Settings and the welcome
   Where: CalendarKit.swift:401-406 (the Calendars sheet builds its own SwitchRow list: no colour dot, no account groups, and nothing at all when access is on but there are no calendars) vs Settings/CalendarSwitchList.swift:7-9 ("the same list in the welcome and in Settings"). Refused state: Settings/ConnectButtons.swift:17 and :34-39 (the text says "Settings › Mira › Calendars" and the Open Settings button is iOS-only) inside CalendarView.swift:76-80 (an HStack that puts that paragraph and "Not now" side by side).
   Now: the gear sheet shows the same calendars as Settings, but they look different. On Mac a refused calendar gives iPhone directions and no button. On iPhone the refusal text is squeezed into half the card beside "Not now".
   Should: the gear sheet uses CalendarSwitchList and says "No calendars on this device" when the list is empty. Use Mac wording on Mac ("System Settings › Privacy & Security › Calendars", with a button that opens it). Stack the refusal text above the buttons.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first
# Calendar: software architect review (Dec 19)

Lens: structural consistency. I traced each finding in the source. The Swift was read, not built.
Paths are under Packages/MiraKit/Sources unless they start with App/ or Design/.

1. [High] Today, Calendar, Plan my day, Close out and the widgets each build "what's on a day" their own way, and they already disagree
   Where: MiraFeatures/Calendar/CalendarKit.swift:41-64 (`CalendarReader.lines`), MiraFeatures/Calendar/CalendarData.swift:62-74 (`things`); MiraFeatures/Today/TodayCards.swift:126-128 (`calendarEvents`), :24-28 (Close out), :144 (Start the day count), :372-393 (Schedule `entries`); MiraFeatures/Today/PlanMyDayCard.swift:62-65; App/MiraWidgets/WidgetReader.swift:27-37
   Now: There are five copies of one merge. They differ in these ways:
   - The long-block cut-off (`>= 240`) is written out in CalendarKit.swift:50,54, CalendarData.swift:49 and TodayCards.swift:25,27,376,385. The widget has no cut-off, so a 9-to-5 block shows there as an ordinary row (WidgetReader.swift:29).
   - A device event with no length counts as 60 minutes on the Schedule (TodayCards.swift:386), the Calendar (CalendarKit.swift:53) and Plan my day, but as 30 minutes in the Close out gate (TodayCards.swift:28).
   - Today drops device events that are linked to an entry (`calendarItemID`, TodayCards.swift:383). The Calendar does not.
   - Today counts only timed, non-band events. The Calendar Day header also counts all-day, untimed and multi-day events (`nE`, CalendarPages.swift:105, which adds `spans.count`). Start the day counts every Mira event, untimed ones and bands included (TodayCards.swift:144). On the same day, Today can say "3 events" while Calendar › Day says "5 events".
   - The `sub` line from project or body is built twice (CalendarKit.swift:47-48, TodayCards.swift:377-379).
   Because CalendarReader lives in MiraFeatures, which has no test target (Package.swift:43-45), none of this can be tested.
   Should: Make one Query in MiraDomain, for example `Queries.timeline(on:events:)`, that returns timed blocks, bands, all-day lines and spans, with one rule for durations, bands and linked events. Today, the Calendar, Plan my day, the Close out gate and the widget should all read from it, and it should have tests in MiraDomainTests. Source: rule "never cache a derived number on a screen; add a query"; README layering ("every screen reads the store through these", Queries.swift:24-25).
   Tag: FIX
   Done: ✓ 36becd6 (Queries.timeline; Today, Calendar, Plan my day, Close out, counts)

2. [High] A timed event that runs past midnight is a block on Today but an all-day bar on the Calendar, and it shows as "multi-day" in Ahead
   Where: MiraServices/Calendars.swift:172-179 (`extraDays` from the end date); MiraFeatures/Calendar/CalendarKit.swift:52 (`guard e.extraDays == 0 else { continue }`), :66-69 (spans); MiraFeatures/Calendar/AheadTimeline.swift:21-23; MiraFeatures/Calendar/CalendarPages.swift:1570-1571 (year marks); MiraFeatures/Today/TodayCards.swift:127
   Now: An event from 11 PM to 1 AM gets `extraDays = 1`. Today keeps it as a timed block, because it filters only on `day == day && !isAllDay`. Every Calendar view drops it from the hours and draws it as a multi-day bar on both days: the Day strip, the Week "all day" row, the Month bars and the Year span. Ahead lists it as "multi-day · Dec 19 – Dec 20". On the second day, Today shows nothing for the first hour and the Calendar shows a bar.
   Should: Count an event as multi-day only when it is all-day, or when it runs 24 hours or more. An overnight timed event should be a block on its first day, and on the next day if the shared timeline (finding 1) clips it there. Add a test with an event from 11 PM to 1 AM. Source: Today vs Calendar consistency; prototype `allDayOn` takes spans only from `c.spans` (Design/prototype/js/pages/calendar.js:151-155).
   Tag: FIX
   Done: ✓ 36becd6

3. [High] Single-day all-day events are counted on Calendar › Day but not shown there, and they are missing from Week › Blocks
   Where: MiraFeatures/Calendar/CalendarPages.swift:105 (count), :125 (`untimed` excludes `.event`), :166 (blocks need a start), :284-311 (`DayStrip` shows only spans and deadlines), :676-697 (the Week "ALL DAY" row draws only `spans`)
   Now: A one-day all-day event, such as a birthday or holiday in Apple Calendar, or a Mira event with no time, adds to "N events" in the Day header but appears nowhere on the Day page in either Agenda or Blocks. Week › Blocks leaves it out too. Month › Grid shows it (:1266, :1300) and Week › List shows it (:903). So whether an event appears depends on which view you use.
   Should: Show it as a plain chip in the Day strip and in the Week all-day row, as the prototype does. `strip` renders `cs-span plain` for non-span all-day items, and the week grid places `singles` (Design/prototype/js/pages/calendar.js:333-335, :477). This becomes free once finding 1's timeline has an all-day list.
   Tag: FIX
   Done: ✓ 36becd6 (one-day all-day events are one-day bars in the Day strip and the Week all-day row)

4. [Medium] Every render reads EventKit on the main thread, including a full year on Year › Glance and Ahead, and Today reads it up to five times per render
   Where: MiraServices/Calendars.swift:165-181 (synchronous `store.events(matching:)` on a `@MainActor` source); MiraFeatures/Calendar/CalendarPages.swift:39, :565, :1184, :1568 (`yearMarks`, Jan 1 to Dec 31), AheadTimeline.swift:21 (380 days); MiraFeatures/Calendar/CalendarView.swift:114 (`onGeometryChange` writes `@State width`, which redraws the whole page on every resize); MiraFeatures/Today/TodayCards.swift:27, :144, :319, PlanMyDayCard.swift:62, plus the tracker counts
   Now: There is no shared fetch and nothing is fetched off the main thread. Each body evaluation runs a fresh EventKit query: any tick bumps `session.revision`, a minute passing redraws Today, and a Split View drag redraws the Calendar. Month › Grid also calls `queries.items(on:)` and `routineProgress(on:)` for each of its 42 cells. That is about 4 SwiftData fetches per cell, plus `repeatingEntries()` fetched again for every cell.
   Should: Load events for the visible range once, keyed by the range and `connections.revision`, in an `@Observable` model, off the main thread (EKEventStore is safe to use off the main thread). Pass the result down. Fetch `repeatingEntries()` once per range, for example with a `Queries.items(in:)` that returns `[LocalDay: [DayItem]]`. This cache holds the inputs, not a derived number, so the screen rule is kept.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

5. [Medium] The Calendar habit cards decide "done" and "of N habits" differently from HabitStats and habitsDue
   Where: MiraFeatures/Calendar/CalendarKit.swift:199, :204, :237-238 (`CalHabitsCard`); MiraFeatures/Calendar/CalendarPages.swift:410-414 (`PlannedDoneCard`); compare Queries.swift:201-207 (`habitsDue`, whose comment says "Today's card, Close out and Vision all count from this") and MiraCore/HabitStats.swift:93-95 (`met` means value ≥ goal)
   Now: On a past day, `done` means `valuesByDay[day] > 0`. An "8 glasses a day" habit with 3 logged gets the filled, ticked ring, while the line under it says "3 of 8". "Planned and done" counts `habitsDone` the same way, and its denominator is every unpaused habit rather than the habits due that day. So Calendar › yesterday says "2 of 6 habits" where Close out said "1 of 4".
   Should: Add `Queries.habitsMet(on:)` (due habits plus met-by-goal) and use it in CalHabitsCard, PlannedDoneCard and Close out. Source: rule "never cache a derived number on a screen; add a query"; the `habitsDue` contract.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

6. [Medium] Event identity is unstable and not unique, so recurring multi-day events collide in ForEach
   Where: MiraServices/Calendars.swift:176 (`id: e.eventIdentifier ?? UUID().uuidString`); MiraFeatures/Calendar/AheadTimeline.swift:22 (`"ev-\(e.id)"`), CalendarKit.swift:68 (`CalSpan.id = e.id`), CalendarData.swift:16 (`"ek-\(e.id)"`), TodayCards.swift:386 (`"cal-\(e.id)"`)
   Now: EventKit gives every occurrence of a repeating event the same `eventIdentifier`. A weekly two-day event therefore produces many Ahead rows with one id, which SwiftUI reports as a duplicate ForEach id, so rows go missing or animate wrongly. When the identifier is nil, a new UUID is made on every fetch, so the view's identity changes on every render. The same event also has two prefixes, "ek-" on the Calendar and "cal-" on Today.
   Should: Give `CalendarEvent.id` the occurrence: `eventIdentifier + start date`, falling back to `calendarItemIdentifier + start` rather than a random UUID. Use one prefix everywhere, which comes for free with finding 1.
   Tag: FIX
   Done: ✓ 36becd6 (occurrence id = event + start)

7. [Medium] EventKit fixes the time zone at launch while "today" and "now" follow the current zone
   Where: MiraServices/Calendars.swift:141 (`private let calendar = Calendar.current`, kept for the app's life, App/Mira/MiraApp.swift:101); MiraCore/LocalDay.swift:41 (`today(calendar: .current)`), MiraDesign/MiraSession.swift (`clockMinute` uses `Calendar.current`)
   Now: `Calendar.current` is a snapshot. After she travels, or the time zone changes while Mira is running, event days and start minutes are still worked out in the old zone, while today and the now line use the new one. Events then sit hours off the now line, or on the wrong day, until Mira is relaunched. Nothing listens for a time zone change.
   Should: Use `Calendar.autoupdatingCurrent`, or read `.current` on each call, in EventKitCalendarSource. Call `connections.refresh()` on `NSSystemTimeZoneDidChange` and on a significant time change.
   Tag: FIX
   Done: ✓ 36becd6 (Calendar.autoupdatingCurrent)

8. [Medium] The widgets never show device events, though the Today Schedule they mirror does
   Where: App/MiraWidgets/WidgetReader.swift:27-37 (`todaySnap`), :193-207 (`weekSnap`), :212-230 (`monthSnap` "coming up"); compare TodayCards.swift:319, :383-387
   Now: The Today widget's schedule, the week widget and the month widget's "coming" list read only `q.items(on:)`. A Today that is all meetings shows an empty schedule on the widget. The calendars-switched-off rule cannot be applied there because events never reach the widget.
   Should: Give the widget the same timeline (finding 1) through a VisibleCalendarSource wrapped around EventKit, with the hidden ids read from the shared store. If that is not wanted, the widget needs to say it shows Mira's plans only. Source: Today vs widget consistency.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

9. [Medium] Month › Grid hides Mira's repeating events but shows repeating Apple Calendar events, and Year › Glance marks only Apple Calendar events
   Where: MiraFeatures/Calendar/CalendarPages.swift:1265 (`!$0.repeats`), CalendarKit.swift:50 vs :53 (device events never set `repeats`); CalendarPages.swift:1565-1578 (`yearMarks` reads deadlines and `reader.events` only)
   Now: A weekly Spanish class made in Mira is left off the month grid. The same class in Apple Calendar shows in every cell. The year glance puts an "event" dot only for device events, so Mira's own dated events never mark the year. CalendarView.swift:8 says "Mira items and the device's calendar events show together".
   Should: Carry `repeats` on CalendarEvent (EKEvent.hasRecurrenceRules) so the grid treats both kinds the same, as the prototype's `rep` flag does. Have `yearMarks` include Mira events through the shared timeline.
   Tag: FIX
   Not done yet: next, after the iPhone fix and build 6 went first

10. [Low] "Every 2 weeks" counts weeks from Monday whatever week start she picked
    Where: MiraCore/RepeatRule.swift:75-77
    Now: `weekIndex = (n + start.weekday.rawValue) / 7` is fixed to Monday. With weeks starting on Sunday (Settings, or the Calendars sheet at CalendarKit.swift:413), "every 2 weeks on Sun and Mon" puts that Sunday and Monday in different counted weeks. One shows and the other is skipped, though both sit in the same week on her calendar. Everything else (`startOfWeek`, month grid, pips) uses `session.weekStart`.
    Should: Pass weekStart into `RecurrenceEngine.occurs`, using `Preferences.weekStart` from Queries, and add a test for a Sunday-start custom weekly rule.
    Tag: FIX

11. [Low] The hidden-calendars filter runs twice, against the comment that says it is "the one filter"
    Where: MiraFeatures/Calendar/CalendarData.swift:76-80; MiraServices/Calendars.swift:79-83 (the comment), :95-99; MiraServices/Connections.swift:29
    Now: `connections.calendar` is always a VisibleCalendarSource, which already removes hidden calendars. CalendarReader then fetches `hiddenCalendarIDs()` again and filters a second time. That is harmless today, but it is a second rule that can drift if one of the two changes.
    Should: Drop the filter in CalendarReader and keep VisibleCalendarSource as the only filter.
    Tag: FIX

12. [Low] `calendarItemID` and `createEvent` are a half-built link: never written, but read on Today only
    Where: MiraModel/Entry.swift:38, SchemaV4.swift:30; MiraServices/Calendars.swift:69-70, :182-190 (`createEvent`, no callers); MiraFeatures/Today/TodayCards.swift:383
    Now: Nothing sets `calendarItemID` or calls `createEvent`, so Today's dedupe is dead code and the Calendar has no dedupe. If someone later wires "add to Calendar", Today and the Calendar will behave differently at once, and a recurring event's shared identifier (finding 6) would hide every occurrence.
    Should: Either remove the dedupe and the unused `createEvent`, or put the link rule into the shared timeline (finding 1) with a test. Do not leave a rule in only one screen.
    Tag: FIX
