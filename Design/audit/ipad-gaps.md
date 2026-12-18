# iPad: where the Swift app differs from the prototype

Read-only audit, 2026-12-18. Prototype = artifact cf756f7e (files named below). Swift = vakum23/mira at d9c71ea.
Reference renders of every prototype page on iPad landscape and portrait (2:20 PM, light): `prototype-audit/shots/padL-*.png` and `padP-*.png`. Ordered by how visible each gap is. Items the coordinator already listed as fixed or in progress (iPhone layout on iPad, typed onboarding prompt, marks over the writing) are not repeated except where more is missing.

## 1. Shell (every screen)

1. **Top bar.** Prototype (`js/shell.js` app(), `css/shell.css` .pad-tb): monogram left (user's initial "V", golden radial gradient, italic Fraunces, opens Settings) · Notebook | Mira switch centred · right side: in landscape outside the notebook a solo dark **+** (Add); in portrait and on the notebook a white **tools pill** (search, inbox with amber count badge, dark +). Swift `RootView.swift` PadHeader/ToolButtons: no monogram on the left, an "M" dark circle on the right, SF Symbol search/tray, **no + anywhere on iPad**, and in landscape-with-rail the right side is empty.
2. **Landscape rail.** Prototype .rail: 112 pt, no background, words in **italic Fraunces 17 pt**, active word gets the yellow highlighter stroke (rgba(244,206,120,.6) band at 58–90% height), orb 15 + "Mira", then at the foot Search · Inbox (amber count pill) · Settings at 15 pt. Swift WordRail: 150 pt on paper2 background, Inter, bold for active, no highlighter. The rail is hidden while on the Notebook (Swift: Notebook is full width, matches).
3. **Portrait word bar.** Prototype .dev-padP .wordbar: centred words 56 pt apart, italic Fraunces 20 pt, highlighter on active, small orb + "Mira" inline, frosted gradient background. Swift WordBar: phone bar (Inter, big 32–38 pt orb with no word, spread edge to edge).
4. **Section tabs** under the top bar on every Mira page (Calendar Day·Week·Month·Year, Vision Projects·Habits·Anytime (+Areas), Library Notebook·Notes·Collections·People): italic Fraunces 21 pt, faint, active = ink + highlighter. No big page title that repeats the tab word. Swift PageHeader/SectionTabs: a 34 pt "Vision"/"Library" title, Inter tabs with an amber underline.
5. **Sheets on iPad** are centred cards (`css/components.css` .sheet-center): card-warm #FFFDF8, 26 pt corners, widths 440/580/780 by size, ✕ top right, italic serif title, pop-in (scale .96→1, .32 s spring), scrim rgba(40,30,20,.34). Swift uses system sheets with paper background and upright titles.
6. **Orb** (`.orb`): 4-stop radial gradient #FFF6E4 → #F3CB8A → #DC9C45 → #B97A2A with a 3 pt soft amber halo, breathing scale 1 → 1.07 over 4 s. Swift Orb: 2 colours, 0.96↔1.06 over 2.6 s with a big glow.

## 2. Notebook (iPad home)

Prototype `js/pages/library.js` notebookPage / nbBar / paperHTML, `css/pages/library.css` .nb*. Render: `padL-mid-_notebook.png`.

1. **Toolbar row** under the top bar: ‹ **Thu, Dec 17** (italic serif) / "page 14" › on the left (title opens All pages) · centre: Fountain (active = amber-soft tile), Pencil, Marker, Eraser, Lasso, **Text** tool, then 3 quick inks (navy #2E3A5A, black, red) and 3 nib sizes · right: Undo, **Redo**, marks toggle (hidden in portrait), **Parse** (white pill with amber dot; turns to "✓ Parsed", disabled when nothing new), ⋯ More. Tap the active tool again → colour pop-over (10 inks + custom hue picker + sizes + live stroke preview: `pen` sheet). Swift NotebookView toolbar: SF Symbols for 4 tools only (no Text, no colours, no sizes, no Redo), Parse is a dark button that says "Parsing…".
2. **Ink.** Default ink is navy #2E3A5A, fountain pen with pressure/speed width; Swift draws in MiraTheme.ink (near-black) with a fixed 2.4 pt PKInkingTool .pen. Marker is yellow multiply at 45%.
3. **The page.** Card-warm sheet with **punch holes down the left**, **a margin column on the right behind a rule** where Mira's marks live, a date **stamp** top right ("THU DEC 17 · 1:48 PM", boxed small caps), the first line is the page heading (amber underline doodle), "N filed" pencil note in the margin beside the heading, **page curl** bottom right in Flip mode. Paper: blank / lined / dotted / grid, per page, default lined; pages Scroll or Flip with flip animation (flipNext / flipPrev keyframes). Swift PaperBackground: one lined style with a pink margin on the **left**, no holes, stamp, heading, curl, flip mode or paper choice (Settings offers Dots/Lines/Plain, default Dots, prototype default is Lined).
4. **Parse feedback.** Marks write in **one line at a time** (every 420 ms, Caveat "write" reveal), no spinner; then a chip "◉ Filed 6 · 1 in Inbox  Undo" that fades after ~5 s. Ink Mira can't read gets "? in Inbox" pencil beside it. Swift: "Parsing…" label, then a plain amber chip for 2.5 s, no Undo on the chip.
5. **Tap a mark → pop-over** (popHTML): change kind / when / project, Undo this line ("Undone. Your ink stays."), Not a task. Missing in Swift.
6. **⋯ More sheet** (`nb-more`): "Written Thu, Dec 17 · 1:48 PM", Paper ›, New page, Mira's marks switch, First-week review switch, All pages and search, Export as PDF, Delete page (keep or delete its items, `nb-delete`). Swift menu: show/hide marks and Delete page only.
7. **First-week review** sheet (`parse-review`): each line with a check, kind chips Task/Event/Note/Habit/Inbox, when and project chips, "File N" / "Send all to Inbox". Missing.
8. **Lasso** selection menu (Delete / Done, with undo toast). Swift uses PencilKit's lasso with no Mira menu.
9. **Text tool** on iPad: "Type a line…" row on the page. Swift turns typing off entirely on iPad.

## 3. Today on iPad

Prototype `js/pages/today.js` miraSide. Renders: `padL-mid-_today.png`, `padP-mid-_today.png`.

1. **Landscape layout:** two columns. Left: Schedule card. Right: intention line or ritual card, Today (tasks), Habits, Trackers (2 columns), From your page. If the right column runs long, Trackers move to a full-width row under both (3 columns) and the schedule's hour height stretches 44–60 pt to match. Swift `TodayView.regular`: ritual card full width on top, schedule | tasks + habits, then a 4-column tracker row; no From your page.
2. **Portrait layout:** ritual, then Schedule full width; then Today tasks | Habits + From your page (3 lines) side by side; then Trackers 3 wide. Swift `narrow` is one column.
3. **Header** (all devices): kicker "THURSDAY · DECEMBER 17 · 2:20 PM" + "Fri ›" link, H1 "Good afternoon, Vera" (italic Fraunces), Mira's line with a small orb in amber italic serif, and the **sky chip** on the right (weather icon, 57°, "Clear and bright" | "Sunset 4:53 · 2h 33m of light left"). Swift: "Thursday" / "December 17" / line, plus a + button. Swift has no user name, weather or sunset.
4. Schedule, tasks, habits, trackers, rituals: same gaps as on every device (see the full list): the Stationery schedule (big serif hours, half-hour dots, ink glyphs, brackets, free gaps, WORK · 9 TO 5, sunset, pencil "40 min left", hand-drawn now line with glowing bead and "now 2:20" tag, margin notes behind a pink rule), habit rows, living tracker widgets (water glass with waves, steps path with walker, mood face stickers, sleep score ring, breathing mindful orb, book and show covers), ritual cards.

## 4. Calendar on iPad

Prototype `js/pages/calendar.js` head(), render: `padL-mid-_calendar_day.png`.

1. Header row: Day · Week · Month · Year italic tabs, then on the right a **segmented view switch** (Day: Agenda | Blocks | Journal; Week: Spread | Blocks | List; Month: Spread | Grid | Due; Year: Glance | Lists | Ahead) and a **gear** (Calendars sheet: hide a calendar). Below: "‹ Wed, Dec 16" · kicker "● TODAY" over **"Thursday, December 17 ⌄"** (italic, opens Jump to a date) · "Fri, Dec 18 ›". Swift: title + chevron, round grey arrow buttons, Today chip, then chips for only two views per period (no Journal, Week Blocks, Month Spread, Year Ahead), no gear.
2. Day page right column: "Open Today · tasks, rituals, trackers ›", "Plan tomorrow · Fri, Dec 18 ›", Habits with M–S week squares, "Written · wfh, bible study tonight · Journal →". Swift DayPage has the agenda and a habits row only.

## 5. Other iPad pages (same as other devices, listed in full in the main list)

Vision (Focus | Areas switch, status filter with counts, "Find a project", In focus cards with % ring and deadline pace, Everything else grouped by area), Library (page thumbnails by month, handwriting search, styled collection shelves), Inbox (Waiting · Filed · Unsorted, guess cards), Search (Recent, Jump to), Settings (themes), onboarding (Sign in with Apple step, progress dashes, animated calendar and Health previews, "I found N things" answer with a first planner).

## 6. Not in the prototype but in the screen list

Glance pane (the day beside the page while writing, landscape) is in the hand-off screen list (#88) but the prototype stubs it out, so there is nothing to match yet.

## Status (updated as batches land)

- [x] 1.1–1.6 Shell: monogram, Notebook | Mira switch, solo + / tools pill with badge, 112 pt italic rail with highlighter, portrait word bar, section tabs, centred sheets, orb. (433457f)
- [x] 2.1 Notebook toolbar: date title / page N, six tools incl. Text, quick inks, sizes, undo/redo, marks toggle, Parse pill → "✓ Parsed", ink pop-over. (dd58b08)
- [x] 2.2 Navy fountain ink, marker, eraser, lasso. (dd58b08)
- [x] 2.3 Holes, right margin behind a rule, stamp, heading with underline, "N filed", paper per page (lined default). Flip mode (default) with the page-curl corner, Scroll | Flip in ⋯ More and Settings › Notebook.
- [x] 2.4 Marks write in line by line, filed chip with Undo. (dd58b08)
- [x] 2.5 Mark pop-over (kind, when, project, Undo, Not a task). (dd58b08)
- [x] 2.6 More sheet and Delete page (keep or delete items), Export as PDF, First-week review switch.
- [x] 2.7 First-week review: a switch in ⋯ More; with it on, Parse shows each line with a tick and Task / Event / Note / Habit / Inbox chips plus when and project, then File N or Send all to Inbox.
- [x] 2.8 Lasso: Mira's own loop (amber dashes) selects the strokes inside it, with Delete N strokes / Done and an Undo on the toast.
- [x] 2.9 Text tool row on iPad. (dd58b08)
- [x] 5 Onboarding: Sign in with Apple, progress dashes, moving glow, calendar week and Health rings that fill in, which hand, import tiles, handwritten prompt with sample, "I found N things" with a first planner. Phone voice and photo buttons come with voice capture.
- [x] 3.1–3.2 Today: landscape two columns (schedule | intent, tasks, habits, trackers, from your page) and portrait stack; Stationery schedule with margin notes, living trackers, 15 mood faces, sky chip. (8f95ac2)
- [x] 4.1 Calendar header: italic Day · Week · Month · Year, view switch per scale (Agenda | Blocks | Journal, Spread | Blocks | List, Spread | Grid | Due, Glance | Lists | Ahead), gear (Calendars sheet), neighbours either side of the kicker and title.
- [x] 4.2 Calendar Day: agenda with work band, any time, now pill and "min left"; Open Today, Plan tomorrow, Habits with week squares, Written; past days planned and done, days ahead due and free time. Week blocks grid with all day, no time, work band, now line, floating Anytime · Inbox tray; Month grid with bars, deadlines, "+N more", task counts, habit strips, focus, this month; Year glance with legend.
- [x] F2 Vision projects: Focus | Areas, status filter with counts, Find a project, round +, In focus cards (% ring, area, deadline pace, why, tickable next), Everything else by area with chips, bars and finished dates.
- [x] F4 Vision habits: "1 of N today", Today | Week | Month, Add a tracker, New habit, habit cards with rings, streaks and log pills (Log it, Log one, +10 pages, done at … · Undo, rest days); Routines with step ticks, Run it, Edit (new routine editor and commands).
- [x] F7 Vision anytime: "12 to do", Mira's order | Newest | By project, Add, serif rows with project and Mira's pencil hint, This week card.
- [x] F3 Project page: area kicker, italic title, status / deadline / In focus / Edit pills, % ring, Why and Done means, milestones on a timeline (current one glows), tasks with subtasks to tick, ON TODAY, add a task, next step card, notes filed to the project with a write box, Linked.
- [x] F5 Habit page: rhythm kicker, streak, Edit · Pause · Archive, Today ring with Log it, This week pips, the month as a line, History by month (new monthsMet query).
- [x] G1 Library notebook: "14 pages · 1 not parsed", New page, Open notebook, Search your handwriting (highlights the words), month groups with page thumbnails in her hand on their paper, date · time · lines, "not parsed · Parse".
- [x] G2 Notes: count, By topic | By date, New note; pinned ruled cards with a pink margin; topic cards in columns with her hand, dates and project/@person chips; Add a topic; by date: This week, Earlier in December, months.
- [x] G3 Note page: italic title, topic · date, Handwriting | Text, Topic menu, Pinned, Delete, ruled paper, Links, From your page.
- [x] G4 Collections: each drawn as itself (shelf of spines with the one being read face-out, taped posters, boxed games, records with the playing one turning, recipe cards, franked stamps), "+", Open, and what's under way.
- [x] G5 Collection page: count, Edit, Add, the reading strip with +10 pages, Status filter, designed covers in a grid with status words and stars, Delete collection.
- [x] G6 People: count, Add person, birthdays coming up (with the Anytime gift note), Everyone with mentions and tear-off dates.
- [x] G7 Person page: warm header with avatar, about, birthday badge and project chips, Tasks with + Task, Notes, In your notebook with the name highlighted.
- [x] H1 Ask: Ask · What Mira did tabs, TODAY divider, question bubble, answer beside the orb with facts in bold and highlighted, FROM source cards, time, suggestion chips with tiny orbs, "Ask Mira…" with mic and dark send. What Mira did lists changes from Ask (Undo, or "undone") and what Parse filed.
- [x] H2 Inbox: "‹ Today", italic Inbox, N waiting, Accept every guess; cards for Not sure how to file (her line, MIRA'S GUESS dashed chip, pencil reason, Accept / Change / Edit…), Possible duplicate (New ≈ Already have, Merge / Keep both), Couldn't read this (scribble, Type it), Couldn't file (a note about Maria, or a task?); Filed today ring and list, Unsorted with days waiting and File these. Portrait: Waiting · N | Filed | Unsorted.
- [x] H3 Search: Search everything with Ask Mira inside, Recent chips, Jump to (Today, This week, People, Collections), Latest, From your pages with the words highlighted; results with kind filters when typing.
- [x] H4 Settings: account card (Signed in with Apple · Mira Free), grouped rows with icons and live summaries (Themes, AI, AI privacy, Planner, Notebook, Notifications, Connections, Time zone & travel, Data); page beside the list in landscape, back and Next in portrait; Account (Sign in with Apple, plan, Replay the welcome, Sign out), work hours, nudge preview, daily maximum −/+.
- [x] all-gaps A15 Themes: 4 light (Studio, Linen, Rose, Harbor), 4 dark (Ink, Forest, Plum, Midnight) and 6 accents, applied across the app at once.
- [x] 2.6b Export as PDF in ⋯ More (the page's typed lines and ink, shared from the sheet).
- [x] all-gaps J1 Watch: one crown-scrolled stack — Mira's reminder when one is due (Done / Later), Now with "40 min left" and a bar, Next "in 1h 40m", To do · N with ring ticks and "N done", Next steps from focus projects, Habits · N of M as rings to tap, Capture (orb mic, dictation) and the mood face. Fraunces and Caveat on the Watch.
- [x] all-gaps J2 Watch accent is amber #E9A84A.
- [x] all-gaps J3 Complications: Now and next (rectangular, inline), Habit rings (circular, corner), Tasks left (circular, inline, corner) and Capture (opens the mic).

## Simulator sweep, Dec 18

Every iPad screen shot in portrait and landscape and set beside the prototype
(`Design/compare/ipad/sweep/P-*.png`, `L-*.png`). Fixed in this pass: Ask stacks the
conversation over What Mira did in portrait and opens with the prototype's question, Inbox
stacks Filed today (two columns) / waiting / Unsorted in portrait, Search is one column below
900 pt, In focus keeps the order projects were made (social club first, 25%), Ask's project
answer reads "Social club is 3 of 12 done, with a hard deadline of March 31. Next up: …".
