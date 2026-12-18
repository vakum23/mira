# Prototype vs Swift app: full gap list (iPhone, Mac, Watch, shared)

Read-only audit, 2026-12-18. Prototype = artifact cf756f7e (file names below are its files). Swift = vakum23/mira at d9c71ea, paths under `Packages/MiraKit/Sources/` unless they start with `App/`.
iPad-specific gaps are in `ipad-gaps.md` (send those first). Renders of every prototype page at 2:20 PM: `shots/phone-*`, `shots/mac-*`, `shots/padL-*`, `shots/padP-*`, `shots/watch-*`; Today also at 8:10 AM and 9:05 PM (`*-am-*`, `*-pm-*`).

The short version: the Swift app has most of the features but a different look almost everywhere. The prototype is paper and ink: italic Fraunces titles, Caveat pencil notes, a yellow highlighter on whatever is selected, drawn SVG widgets and ink-in animations. Swift mostly uses Inter, plain rings and SF Symbols. Fixing the shared pieces in section A changes every screen at once, so do those first.

---

## A. Shared design pieces (seen on every screen)

1. **Titles are italic.** `.ttl` (`css/components.css` l.8) is Fraunces italic, weight 450, opsz 72, SOFT 50, used for page titles, card titles (Schedule, Today, Habits, Trackers), sheet titles and tab words. Swift `MiraDesign/Theme.swift` Fonts.display and Fonts.title are upright regular; only `section` is italic. Card titles are 22 pt italic.
2. **Tabs.** `U.tabs` + `.tab`: italic Fraunces 21 pt in `--faint`, 22 pt apart; active = ink, weight 520, with a yellow highlighter band (rgba(244,206,120,.55) from 58% to 90% of the line height). Swift `SectionTabs` (Today/TodayView.swift) and `PageHeader` (MiraDesign/Components.swift): Inter, bold active, amber 2 pt underline.
3. **No repeated page titles.** `U.pageHead`: places with tabs show the tabs as the header, never a big "Vision"/"Library"/"Calendar" H1. Inbox, Search and Settings show "‹ Today" (where you came from) then an italic H1. Swift PageHeader shows a 34 pt place name above the tabs on Vision and Library.
4. **Segmented switch** (`U.seg`, `.seg`): paper-2 capsule, 4 pt padding, 34 pt segments, active = white card with soft shadow. Used for Planner | Mira, Agenda | Blocks | Journal, Focus | Areas, Today | Week | Month and more. Swift uses chip rows for most of these (Calendar styles, Habits span, Notes by topic/date).
5. **Orb:** 4-stop radial gradient #FFF6E4 → #F3CB8A → #DC9C45 → #B97A2A, a 3 pt amber halo (rgba(232,170,80,.16)), breathing scale 1 → 1.07 → 1 over 4 s ease-in-out. Swift `Orb`: two colours, 0.96↔1.06 over 2.6 s with a large glow.
6. **Icons:** custom line icons with 1.7 stroke and round caps (`components.js` IC: search, inbox, plus, pencil, chevrons, close, check, mic, camera, sun, moon, fog, gear, book, loop, undo, dots), plus kind glyphs: ● event, ▢ task (rounded square), ↻ habit loop, ≡ routine (`U.glyph`). Swift uses SF Symbols (magnifyingglass, tray, pencil.tip, ellipsis.circle, arrow.up…) and capsule bars instead of glyphs.
7. **Monogram:** the user's initial ("V" for Vera, `data.js` user), italic Fraunces 15 pt, golden radial gradient (#FFF4DE → #F1D39E → #D9A85A), brown #5A3A12 letter, ring when Settings is open. Swift: a hard-coded "M" on a dark circle. Swift stores no user name at all (needed for the monogram and "Good afternoon, Vera").
8. **Done tasks:** title in pencil grey with a 1.2 pt strikethrough, and **"done at 12:40" in Caveat pencil** under it (`U.doneAt`). Swift `DoneStamp` is an uppercase boxed stamp rotated −3°.
9. **Check:** 20 pt; ring #CFC6B8; done = filled #3A332C, white tick draws in (.45 s), pop animation (scale .6 → 1.14 → 1 with a small rotate). Swift Check is close; add the pop.
10. **Chips:** 21 pt tall, 11 pt semibold. `due` = amber-soft/acc-ink, `suggested` = dashed #CDBFAA, `on` = ink with paper text. "from yesterday" carries the undo icon. Swift chips are 24 pt.
11. **Buttons:** 34 pt capsules (26 pt small), Inter 600 13 pt; kinds dark, ghost (1 pt line inset), soft (paper-2), link (amber text, no box). Check MiraButtonStyle against these.
12. **Toast:** always #2B2320 with #F6F0E6 text, even in dark mode; Undo is its own small pill (rgba(255,255,255,.12) background, #FFD89A text); enters from 16 pt below with a spring; stays 4.2 s. Swift ToastView uses `MiraTheme.dark`, which turns light in dark mode, and plain Undo text.
13. **Sheets:** iPhone = bottom sheet with grabber, card-warm #FFFDF8, 28 pt top corners, slide up .38 s; Mac/iPad = centred card (see iPad list). Every sheet has a ✕ top right and an italic serif title. Swift uses system sheets with paper backgrounds and Cancel/Save rows.
14. **Motion that Swift doesn't have:** entries "ink in" left to right with a stagger (`inkin` .9 s, 0.08 s apart); Mira's pencil and handwriting "write" in (clip reveal 1.3 s); ritual cards "rise"; the now line draws itself (`pencil` 1.6 s); now bead glows (`nowglow` 2.6 s); the now tag's clock hand sweeps (60 s) and its colon blinks (1 s); confetti when the day's list clears or steps reach goal; day-done "pop". Swift only has a fade + 8 pt rise (`miraEntrance`).
15. **Themes:** 4 light (Studio, Linen, Rose, Harbor) and 4 dark (Ink, Forest, Plum, Midnight) plus 6 accents (Amber, Clay, Rose, Sage, Harbor, Iris), `system.js` THEMES/ACCENTS. Swift has Auto/Light/Dark only. (Earlier plan put themes in phase 5+; flag to astrid.)

## B. iPhone shell

`js/shell.js` app() phone branch, `css/shell.css`. Swift `MiraFeatures/Root/RootView.swift`.

1. **Top bar (50 pt):** monogram left · centre slot (Planner | Mira on Today and Notebook) · white **tools pill** right: search, inbox with an amber count badge on the icon, dark **+**. Swift: SF Symbols, count badge beside the tray, "M" on the right, **no + on iPhone** (Today has its own + in the header instead).
2. **Word bar:** Today · Calendar · (orb 14 + "Mira") · Vision · Library in italic Fraunces 17 pt, active with the highlighter; frosted gradient background, hairline top. Swift: Inter words and a 32–38 pt orb with no word.
3. **Planner | Mira switch** on Today (iPhone): Planner opens her notebook page in place. Missing on iPhone.

## C. Today (all devices; iPad layout in ipad-gaps.md)

`js/pages/today.js`, `js/components.js`, `css/pages.css`, `css/schedule.css`. Swift `MiraFeatures/Today/*`, `MiraDesign/ScheduleView.swift`.

1. **Header:** kicker "THURSDAY · DECEMBER 17 · 2:20 PM" (Inter 11 pt, 0.14 em tracking) + "Fri ›" amber link; H1 "Good afternoon, Vera" (morning/afternoon/evening); Mira's line in amber italic serif with a 13 pt orb; **sky chip**: weather icon (sun / fog / moon), temp, description | "Sunset 4:53 · 2h 33m of light left" (after sunset "Sunrise 7:19 tomorrow"), with a sun-position dot. Swift shows weekday, date, line and a + button. Weather needs WeatherKit + location; sunset can be computed on device. Product call for astrid.
2. **Mac layout (3 columns):** Schedule | intention or ritual, Today tasks, Habits | Trackers (2 columns) + From your page. Columns balance: hours stretch 46–64 pt, Trackers drop to a full-width 4-column row when the middle runs long, and in the evening the morning folds. Swift: ritual on top, 2 columns, trackers row of 4.
3. **iPhone tabs** are **Day** · To do · Habits (Swift says "Plan"). Day tab shows the ritual card only in the morning before Start and in the evening; otherwise just the schedule. To do = intention line, Today tasks, From your page (3 lines). Habits = habits card + trackers in 2 columns.
4. **The Stationery schedule** (`U.schedule`), the most visible gap. Prototype is a printed day page:
   - fixed 7 AM–11 PM, equal hours (Mac 46–64, iPhone 52); **big Fraunces hour numbers** (19 pt, 17 on iPhone) with small "AM/PM" superscript; past hours in pencil; hour rule + **dotted half-hour rule**;
   - each entry: time (Inter 11 semibold), kind glyph (● ▢ ↻ ≡), title in Fraunces 15.5, sub in faint italic serif; long items get a range line "12:00–12:45" and a **gutter bracket** that fills with ink as time passes and closes when done;
   - past and done entries turn pencil grey; done tasks strike through; the task box draws its tick; the walk's loop icon fills;
   - "**40 min left**" pencil tag on the current entry (amber, tilted −1.2°, card-warm chip), "**in 1h 40m**" on the next, "**free · 1h 30m**" pencil in gaps of an hour or more;
   - work band "**WORK · 9 TO 5**" label and dashed "**WORK ENDS**" line; "**sunset 4:53**" with a glowing sun dot;
   - **now**: hand-drawn wavy amber line that draws itself, glowing bead in the gutter, "**now 2:20**" tag with a sweeping clock hand and blinking colon;
   - **margin**: pink rule on the right with Mira's notes in Caveat with little pencil arrows (iPhone: notes ride under their entry instead);
   - Mira's **suggested block**: dashed amber ghost "prep design review deck?" with Add / ✕ (morning);
   - iPhone: earlier items fold into one line "✓ Earlier morning routine · team standup · lunch", tap to unfold.
   Swift ScheduleView: bordered cards, compressed empty hours (20 pt), a straight now line, no gaps, brackets, work band labels, sunset, now tag, suggestions or fold; and `ScheduleCard` passes **no** notes, so the margin is always empty. Header meta should be "4 events · 5 tasks" with a + link (Swift: "x of y done").
5. **Today tasks card:** title "Today", meta "1 of 5 done", "+ Add" link. Rows: Fraunces 16 title, state chip (from yesterday with undo icon, due Fri amber; "today" is hidden on Today), project in faint 12 pt, Mira's pencil note under the title ("petco is on your walk"), done = strike + "done at" pencil. "**Anytime · 12**" italic serif fold with chevron; open rows have a "Today" link, "+6 more" → Anytime. All done: "✓ Today's list, cleared." banner with pop + confetti. Swift: title "To do", no project line, no pencil notes, the boxed stamp, plain "Anytime 12".
6. **Habits card:** "Habits · 1 of 6 today · All". One row per habit: 38 pt ring that fills (done = dark disc with drawn tick and pop; Health habits show a tiny glyph inside: steps zigzag, book), Fraunces title, right-aligned sub ("23 days", "morning routine", "1 of 3 this week", "5,760 to go", "10 of 20 pages", "2 of 4 this month"). Tap logs; auto habits open the habit sheet. Swift: a grid of 52 pt rings with the streak number inside, caption titles, no count or All, amount habits do nothing on tap.
7. **Trackers = living widgets** (`components.js` TR.*). "Trackers · Edit" card holding the tiles and a dashed "**+ Add a tracker**" tile. Swift TrackersGrid tiles are mostly generic rings or "+1":
   - **Mood:** a drawn orb-face sticker (`js/moods.js`, 15 moods: Joyful, Excited, Loved, Grateful, Proud, Content, Calm, Hopeful, Focused, Tired, Meh, Anxious, Stressed, Sad, Angry, each with its own gradient, eyes, mouth, blush and accent like stars, hearts, a crown, sweat drops, zzz, steam) + "Mood / Calm". Tap → "**How are you feeling?**" sheet with all 15 faces; logging pops the face with a ring burst and a toast "Mood logged · Calm". **Swift uses five system emoji (😣😔😐🙂😄) inline.** These faces are the "emoticons" astrid means; draw them in SwiftUI (Canvas/Path) from moods.js.
   - **Water:** a glass with two animated waves, rising bubbles, a highlight, fill level = glasses/goal; "5 of 8", blue "+ Glass" button; toast at goal. Swift: ring.
   - **Steps:** a winding pink path with a white walker (footprints) that moves along it, a flag at the end that turns solid at goal, confetti at goal; "9,240 · 5,760 to go", "+1,500". Swift: ring.
   - **Sleep:** purple ring with "82 sleep score" inside and three twinkling stars; "7h 12m · goal 8h · rested". Swift: ring, no score.
   - **Mindful:** a breathing teal orb (solid when done); "12 of 20m · +2 min", whole tile taps. Swift reuses Mira's amber orb.
   - **Reading:** book cover, italic title, "p. 142 of 320 · about 4h left", green progress bar, "+10 pages", "10 pages today". Swift: generic "+1".
   - **Watching:** poster, italic title, "Up next · ep. 5, The Lantern Keeper · 48 min", episode pips, "Watched it" (→ "Finished"). Swift: generic "+1".
   - **Countdown:** amber "COUNTDOWN", big number, "days until New Year's Day".
   - Labels are small caps in each tracker's colour (#C98A3A mood, #5E97E0 water, #E06A9B steps, #8776C9 sleep, #4C9E90 mindful, #4FA87E reading, #C2577A watching).
   - **Tracker library sheet** (`vision.js` tracker-library, custom trackers) is missing in Swift.
8. **From your page** card: her handwriting (Caveat, navy #2E3A5A) on ruled card-warm paper with a pink margin, lines write in, ✓ on done lines, "Open in Planner →". Missing.
9. **Ritual cards** (`components.js` startCard / intentLine / closeCard):
   - Start the day: sun glow, "Thursday · 8:10", grid "Slept 7h 12m · score 82 · rested" | "The day 4 events · 5 tasks", Top three, from-yesterday line, handwritten input "one line for today…", Start; ✕ dismiss with undo. Swift: a plain field "What matters most today?".
   - After start: amber-soft strip "☀ Started 8:12  "protect the afternoon for design"" in Caveat. Swift: "today" + text.
   - Close out (evening): "Close out · 1 of 5 done · 1 of 6 habits", done chips with ticks, "Moves to tomorrow" rows each with Tomorrow / Let go, "✎ 1 new page · File it", tomorrow line + Plan tomorrow, handwritten "one line about today…", "Close the day"; toast "Day closed · 3 moved to Fri" with undo. Swift: one sentence + field.
   - Day closed: check, "Day closed", note or "Sleep well.", pencil "3 moved to Fri: …", "Plan tomorrow →" and Reopen.

## D. Notebook (iPhone and Mac)

`library.js` nbBar (lite) / paperHTML. Swift `MiraFeatures/Notebook/NotebookView.swift`.

1. iPhone bar: ‹ "Dec 17 / page 14" › · keyboard (type a line), mic (speak a line), Parse (white pill, amber dot), ⋯. Mac adds the marks toggle. Swift: chevrons, tool menu, undo, ⋯, dark Parse.
2. Page: same as iPad minus holes (stamp, heading with amber underline, amber bullet per line, navy handwriting in Caveat 30 pt, "Type a line onto the page…" row, page curl in Flip). Swift shows typed lines in Inter.
3. Parse feedback, mark pop-over, More sheet, delete page with keep/delete items: same as iPad list.

## E. Calendar

`js/pages/calendar.js`, `css/pages/calendar.css`. Swift `MiraFeatures/Calendar/*`.

1. **iPhone header:** ‹ · amber dot + "Thu, Dec 17 ⌄" (italic, opens Jump to a date) · › · view pill "Agenda ⌄" (opens the View sheet). Below, Day · Week · Month · Year italic tabs. Swift: title, round arrow buttons, chips row.
2. **Views** (Swift has two per period): Day: Agenda, Blocks, Journal (if a page was written), plus on iPhone for other days To do / Done and Habits. Week: List (iPhone default), Blocks, Spread, Habits, Projects. Month: Grid (iPhone), Due, Spread, Habits, Projects. Year: Glance, Lists, **Ahead**. Missing: Journal, Week Blocks/Habits/Projects, Month Spread/Habits/Projects, Year Ahead.
3. **Day Agenda card:** "Agenda · 4 events · 5 tasks" +; all-day strip ("work from home · 9:00–5:00"); ANY TIME task list; timed rows with "40 min left" pencil chip; the **now line with "now 2:20" tag** between rows.
4. **Week List (iPhone):** "Anytime 12 · Inbox 6 ›" tray pill; one card per day: small-caps weekday + big date, "today" chip, "✎ wrote" if a page exists, pink rule, rows with ticks / times, moved items "↺ spanish homework · moved to Anytime", multi-day spans as grey bars ("mom visits · day 1 of 5"), "+6 more"; today's card has an amber border.
5. **Month Grid:** M–S heads, dots under days with items, today = amber filled circle, multi-day span bars under the row ("mom visits"), selected-day card below.
6. **Year Glance:** legend (event dot, soft target dashed ring, hard deadline ring, multi-day bar); twelve mini months in cards, current month outlined amber, today filled amber, soft targets as dashed circles, hard deadlines as rings.
7. **Sheets missing:** Calendars (hide a calendar, gear), Weekly reset (4 steps), View chooser, span editor / multi-day events, cal-move, rollover chooser.

## F. Vision

`js/pages/vision.js`, `css/pages/vision.css`. Swift `MiraFeatures/Vision/*`.

1. Tabs: Projects · **Areas** · Habits · Anytime on iPhone (Mac/iPad: Projects · Habits · Anytime with a Focus | Areas switch). Swift has no Areas view or area page/editor.
2. **Projects list:** status filter with counts (All 7 · Active 4 · Paused 1 · Someday 1 · Done 1), "Find a project", dark round + / "New project". "**In focus 3**": cards with a % ring, small-caps area, italic title, deadline pace ("● Mar 31 · hard · 104 days", soft = dashed dot "by June 30 · soft"), the why in italic serif, "NEXT ○ visit three venues" (tickable). "**Everything else**" grouped by area with a progress bar, Paused/Someday chips, "→ next step", Done struck through with "finished Dec 12". Swift: flat cards with Focus chip, "x of y done", "Next: …".
3. **Project page:** small-caps area kicker, italic title, big % ring, status dropdown pill, deadline pill, Focus pill, ✎; tabs Plan · About · Notes · Activity; "NEXT STEP" card; "Milestones · 1 of 4 reached" with "◉ Suggest more" (Mira's milestone suggestions sheet); each milestone with date, ✎, "3 of 3" and expandable tasks and subtasks, "add a task" pencil row; "ON TODAY" tag. Swift: Progress card, milestones with AddLine, a menu.
4. **Habits page:** ring "1 of 6 today", Today | Week | Month switch, All | Routines filter, +; each habit a card with a ring (number inside for counts like 1/3, 9.2k, 10, 2/4), italic title, sub, and an action pill: "✓ Log it", "Log one", "Walk at 5:30", "+10 pages"; done shows "done at 7:04" pencil; rest days "rest day · next Sat". Swift: list with chips span, no Routines, no log pills.
5. **Habit detail:** "‹ Habits", EVERY DAY kicker, italic title, a small mark and "23 days", Edit, ⋯; Now | December | History tabs; big ring "not yet today · ✓ Log it"; "THIS WEEK 3/7 · 4 left" with M–S dots. Swift: four stat tiles and a 4-week heat map.
6. **Routine** run sheet / editor and the routine sheet with a ring "2/4" (Swift RoutineSheet is a plain list).
7. **Anytime:** "12 to do", Mira | Newest | Project sort switch; rows with Mira's pencil hints ("before Jan 9", "mom's birthday Jan 9", "renews Jan 31"), @person, project chip, dashed suggested chips "learn to DJ ?", "+6 more". "vision-day" sheet to drop onto a day.

## G. Library

`js/pages/library.js`, `css/pages/library.css`. Swift `MiraFeatures/Library/*`.

1. **Notebook overview:** "14 pages · 1 not parsed", "+ New page", dark "✎ Open notebook", "Search your handwriting" field; month groups ("December 2026 · 8 pages") with a **page thumbnail** (tiny handwriting), date + time, the heading in Caveat, amber "● Parse" on unparsed pages. Handwriting search opens the page with the words highlighted. Swift: "Today's page" card + date chips per month.
2. **Notes:** "12 notes", All | Topics, PINNED, This week, Earlier in December, November… Each note is a small ruled card: italic title, 2 lines of her handwriting (Caveat navy), "Dec 15 · Ideas · [social club] [@zoya]" chips, pin mark. Swift: list grouped by topic or date.
3. **Note page:** "‹ Today", italic title, "Ideas · Dec 15", Handwriting | Text switch, Topic dropdown, Pinned; the note on ruled paper in her hand; LINKS card (project); "FROM YOUR PAGE · Tue, Dec 15 · Open the page →" with a thumbnail.
4. **Collections:** a grid of styled tiles, each drawn in its own style: Books = shelf of spines on a ledge, Shows/Films = poster pair, Games = box art, Records = sleeve with vinyl, Recipes = recipe cards, Places = stamps; each with "● Reading The Salt Orch…" status line. Swift: cards with a horizontal row of covers.
5. **Collection page:** "Books · 12 items", Edit, + Add; current-item tracker strip ("READING The Salt Orchard · p. 142 of 320 · +10 pages · 10 pages today"); Filter All ⌄; 3-column cover grid with title, author, status (Reading / Read / Want to read / Stopped); stars for rating (★); "Delete collection". Covers without art are **designed covers** (gradient + motif + spine + title, `U.cover`), not grey boxes with text (Swift CoverView).
6. **People:** "4 people", Contacts, + Add; "BIRTHDAYS COMING UP" row of round initial avatars with "Jan 9 · in 23 days"; "Everyone 4" rows with avatar, about line, and a small **tear-off calendar date badge** (JAN 9). Missing: birthdays row, date badges, Contacts picker.
7. **Person page:** header card with avatar, italic name, about in italic serif, Edit, birthday badge "APR 3 · Birthday Apr 3 · in 107 days", project chip; tabs Tasks · Notes · Pages; "+ Task". Swift: "With Zoya" list.

## H. Ask Mira, Inbox, Search, Settings, onboarding

`js/pages/system.js`, `css/pages/system.css`. Swift `MiraFeatures/Ask|Inbox|Search|Settings|Onboarding`.

1. **Ask:** tabs Ask · **What Mira did** (the action log as a page, not a button + sheet). "TODAY" divider; her question in a right-aligned bubble; Mira's answer beside a 26 pt orb in Fraunces 16 with key facts **bold + highlighter**; "FROM" source cards (social club · 3 of 12 · Mar 31, venue shortlist · today, Zoya as co-host · note); "earlier today"; suggestion chips with tiny orbs above the input; input "◉ Ask Mira…" with mic and dark send arrow. Swift: "Ask Mira" 34 pt title with a 40 pt orb, chips, a field with an up arrow.
2. **Inbox:** "‹ Today", italic "Inbox", tabs **Waiting · 6 / Filed / Unsorted**; top card "NOT SURE HOW TO FILE · ✎ from Wednesday's page", her line in Caveat, "MIRA'S GUESS ● event · Sat 2 PM" dashed chip, a pencil reason ("Saturdays at 2, last month"), Accept (dark) / Change / Edit…; smaller rows "ERASED LINE", "POSSIBLE DUPLICATE", "COULDN'T READ THIS" with her handwriting; "+2 more"; "✓ Accept every guess". Swift: one list with Accept/Change/Delete and "File all".
3. **Search:** "Search everything" field with an orb button (ask instead), **Recent** search chips, **Jump to** (Today · Thursday Dec 17, This week · Dec 14 to 20, People · 4 people · birthdays, Collections · 7 libraries). Swift: field + results only. Mac: ⌘K opens it as a sheet (Swift Mac: Go menu focuses the Search page).
4. **Settings:** profile card (avatar V, "Vera", "● Signed in with Apple · Mira Free"); grouped rows with icons and a second line: Themes (Studio and Ink), AI (On device · Helpful), AI privacy, Planner (Week starts Monday · reset Sun 5:00 PM), Notebook (Lined paper · scroll · right hand), Notifications (Quiet 10:00 PM–7:00 AM · at most 4 a day), Connections (4 calendars · Health on), Time zone & travel, Data (Backed up 2:04 AM). Swift groups differ (Appearance, Day and rituals, Notebook, Nudges, Connections, Ask Mira, Data and Trash) with no icons or summaries; Themes, AI privacy, Time zone & travel, account are missing. Nudge preview banner with Done / Later / Tomorrow (`nudge.preview`).
5. **Onboarding:** warm glow background that moves per step, "mira" wordmark, progress dashes, "Skip to Today" / "‹ Back"; steps Welcome (breathing orb with rings, "WELCOME · Hello, I'm Mira. · One calm place for your plans and pages." + **Sign in with Apple**) → Bring your calendar? (a mini week that fills with events) → Apple Health? (three filling rings Steps/Sleep/Mindful) → (iPad: which hand) → Coming from somewhere? (Nebula / Reminders / Things / Todoist tiles with a progress bar, "214 tasks · 9 habits · 41 notes") → What do you want to get done? (iPhone: type, "Say it", "Photo of a list"; hint lines today… this week… this year… someday…; "Write a sample for me") → "◉ Mira · I found 6 things." grouped Today / This week / This year / Someday, beside "Your first planner" mini day. Swift has the steps but plain text pages, an extra Nudges step, no Sign in with Apple (earlier plan left it out of v1: flag to astrid), no previews, no grouped answer.

## I. Mac

`js/shell.js` mac branch, `css/shell.css` .mac-*. Swift RootView rail branch, `App/Mira` Mac target.

1. **Title-bar shell, not a sidebar:** traffic lights, italic "mira" wordmark 22 pt, place words in a row (Notebook · Today · Calendar · ◉ Mira · Vision · Library; active = white raised pill), centred page control, then "◉ Ask or search ⌘K" field (200 pt), "Inbox (6)" button, dark "+ Add", monogram. Swift Mac: a 150 pt left rail with Inter words and tools at the foot. ⌘1–⌘4 and ⌘0 map to Today/Calendar/Vision/Library/Notebook in the prototype.
2. Page padding 22/36 pt; Today 3-column layout (section C2).

## J. Watch

`js/pages/watch.js` + `system.js` wStack/face. Swift `App/MiraWatch/MiraWatchApp.swift`.

1. **One crown-scrolled stack**, not four vertical pages: Mira nudge card (when due: "◉ Mira · 5:30 PM · walk · closes your steps" with ✓ / Later / ›) → Now/Next card (amber "40 min left" pencil, progress bar, "Next · in 1h 40m") → To do · N with checks and "2 done" → **Next steps** (focus projects) → Habits rings → Capture (mic "Hold to add by voice" + **mood face** button). Swift uses `TabView(.verticalPage)` with four pages, no nudge, next steps or mood.
2. Accent is amber #E9A84A; Swift WatchInk.accent is an orange-red (0.89, 0.48, 0.29).
3. **Complications** (setup flow "Mira on your wrist" → pick Now and next / Habit rings / Tasks left / Capture → preview face) are missing.

## K. Add and edit sheets

`js/sheets/core-sheets.js`, `js/sheets/edit-capture.js`, `js/pickers.js`. Swift `MiraDesign/ItemEditor.swift`, `Pickers.swift`.

1. **+ is "Add anything"**, a natural-language capture sheet: "Write it the way you would say it.", a text box, live "MIRA HEARD" kind chips (Task/Event/Habit/Note/Project; the guess dashed, tap to correct) plus heard time/date/project/person chips, "Try" examples, mic (voice capture sheet) and camera (photo of paper sheet), "Not sure? Keep in Inbox", Add. Habit/Project kinds hand off to their editors. Swift + opens the full item editor straight away. Not found in Swift.
2. **Tapping an item opens a detail sheet first** (`item`): italic title (struck if done), Mira's pencil, When / Where / Project → / Habit → / Mira rows, and Mark done · Tomorrow · Move to… · Anytime · ✎ Edit. Swift opens the editor directly.
3. **Item editor:** Task | Event switch on top, title as a big italic serif field, rows Date, Time, Repeat, Project, Milestone, Area, People, Deadline (Soft target / Hard deadline), Notes, Subtasks; Save · Cancel · Duplicate · Delete. Swift is close; check Duplicate and the deadline row.
4. **Time picker:** No time · 9 AM · 1 PM · 7 PM · Pick a time… → hour, minute (5-minute steps) and AM/PM columns, "or type: 6:40pm"; duration chips 15m–2h **plus a − / + stepper**. Swift: hour chips and :00/:15/:30/:45 only, no stepper.
5. Mood sheet, habit sheet (big ring, "Log it" / Edit), routine sheet with ring, confirm-danger sheet, Trash sheet: styled as in A13.

## L. Things the prototype has that Swift has no trace of

Add a tracker / tracker library, From your page, What Mira did page, Areas page, Weekly reset, Journal views, Year Ahead, birthdays row, Contacts picker, handwriting search, page thumbnails, flip mode / page curl, confetti, Sign in with Apple, themes, Live Activities (screen list), Share extension (screen list). Search terms used: these phrases in `Packages/` and `App/`.
