# Vision: designer review (visual consistency)

Paths are under `Packages/MiraKit/Sources/` unless they start with `Design/` or `/mnt/`.
Shots are in `/mnt/project-files/prototype-audit/shots/`.
Note: `Design/prototype/index.html:40` loads `js/pages/vision.js`, but that file is not in the repo (Vision renders as
placeholders.js stubs). The spec for this review is the shots plus `css/pages/vision.css`, `components.css` and
`all-gaps.md` §F. Someone should restore vision.js. Until then the prototype can't be re-rendered for Vision.

1. [High] Dark mode: every Vision ring, warm card and tick uses light-only colours
   Where: Vision/VisionView.swift:230 (PercentRing track #ECE5DA), 611 (project ring track), 816 (next step card #FFF8EC), 322, 368 (raw brown shadows); Vision/HabitsAndAnytime.swift:130, 299, 519 (ring tracks #ECE5DA), 165 (met card #FBF7F0), 343 (routine card #FFFAF0), 897 (shadow); ticks drawn `.white` on an `MiraTheme.ink` disc at VisionView.swift:755 and HabitsAndAnytime.swift:321, 864. Prototype: vision.css:449-450 (`[data-theme=dark] .vr-track #3A3430`, `.vr-fill #E8DFD2`; `.vf`, `.hw.met`, `.vnext.lit`, `.hd-today.met` fall back to `var(--card)`); components.css:318-319.
   Now: In dark mode the rings show a pale beige track on a dark card. The next step, met habit and routine cards keep a cream wash. Ink turns light in dark mode, so a done task, routine step or Anytime row shows a white tick on a near-white disc, and the tick can't be seen.
   Should: Add theme tokens for the ring track and fill and the warm "lit" wash, each with the prototype's dark value, and use them here. Ticks use `checkTick`/`checkDone`. Source: rule (MiraTheme colours only); prototype dark theme. (The Today designer reported the same hex values for the Today ring.)
   Tag: FIX
   Done: ✓ e644420 eaae634

2. [High] Vision hand-rolls five check circles; Today and the editor use the shared `Check`
   Where: VisionView.swift:306 (In focus NEXT), 751-756 (project task rows), 805 (Next step card); HabitsAndAnytime.swift:315-322 (routine steps), 862-865 (Anytime rows). Shared: MiraDesign/Components.swift:198-235 `Check`, used by Today's routine steps (Today/TodayCards.swift:414) and tasks (515, 565).
   Now: The same routine step is a `Check` on Today (draws its tick in, pops, 10 pt larger hit area, checkDone/checkTick colours) and an 18 pt static circle in Vision, with no draw-in or pop and a white tick. An Anytime task looks different in Vision and on Today. The NEXT circles never show a done state.
   Should: Use `Check(isDone:size:label:action:)` in all five places. Source: README ("one set of pickers", shared components); Today screen; prototype `U.check` (components.js:114) is the one check everywhere.
   Tag: FIX
   Done: ✓ eaae634

3. [High] iPhone Vision has no Areas tab or Area page; the iPad Focus | Areas switch shows up on the phone instead
   Where: VisionView.swift:18, 41-53 (sections are Projects · Habits · Anytime on every device), 138-142 (compact still shows modeSwitch), 168-178 (Areas mode = cards with no way into an area). Prototype: phone-mid-_vision_projects.png and phone-mid-_vision_area.png (tabs Projects · Areas · Habits · Anytime; "Writing · 2 projects · + New project · Edit areas"; Projects | Coming up); mac-mid-_vision_area.png ("‹ Areas", Projects card + Coming up card); all-gaps.md §F.1 (not ticked).
   Now: The phone shows three tabs, then a Focus | Areas segment above the status filter. In Areas mode the area cards can't be tapped and have no New project or Edit areas action. No screen shows an area's Coming up.
   Should: On iPhone, show four tabs with Areas as its own list. On every device, an area card opens an Area page: title, count, New project (the area preset), Edit areas, Projects, Coming up. Source: prototype.
   Tag: FIX
   Done: ✓ eaae634

4. [Medium] iPhone Projects header overflows, and the phone list draws projects the iPad way
   Where: VisionView.swift:53-72 (tabs + 150 pt "Find a project" field + 40 pt round + in one HStack on compact), 197-215 (status filter with counts on phone), 279-283 (In focus card always shows the area kicker and the why), 374-424 (`ProjectLine`: chip, bar, "→ next" on every device). Prototype: phone-mid-_vision_projects.png.
   Now: On a 390 pt phone, three 21 pt italic tabs plus a 150 pt field plus the + run past the width. The phone list then shows the iPad's grouped "Everything else" with chips and bars.
   Should: Phone, per the shot: no search field. The status filter has no counts, with the round + beside it. In focus cards show the ring, title, pace and NEXT only. "Everything else" is one ruled list: the title, a dotted leader, and an italic status on the right ("paused", "someday", "finished Dec 12"). Source: prototype.
   Tag: FIX
   Done: ✓ eaae634

5. [Medium] A project's deadline only shows on the In focus card; the same project reads differently in four places
   Where: VisionView.swift:374-424 (`ProjectLine` has no deadline); Calendar/CalendarPages.swift:1062-1085 (Focus card: "25%" and a 4 pt bar); Calendar/WeeklyReset.swift:209-214 ("3 of 12"); Vision % ring (VisionView.swift:274). Prototype: mac-mid-_vision_area.png ("Of All the Stars ··· by June 30", "→ draft ch 7", "4 of 12"); phone-mid-_vision_area.png; calendar.js:647 (cfp: "3/12", bar, "next: …", "due Mar 31 hard").
   Now: Everything else, Areas mode and the Calendar never show a deadline. Progress appears as "%" in one place, "x of y" in another and a ring in a third, with no "next" on the Calendar.
   Should: `ProjectLine` shows the deadline at the right, after a dotted leader, using `DeadlinePaceLine`'s wording ("by June 30" / "Mar 31 · hard"). The Calendar focus card uses done/total, next and due, as calendar.js:647 does. Source: prototype; consistency.
   Tag: FIX
   Done: ✓ eaae634

6. [Medium] The phone project page and habit page are long scrolls; the prototype uses tabs
   Where: VisionView.swift:528-536 (narrow: next, about, milestones, notes, linked stacked); HabitsAndAnytime.swift:453-462 (narrow: today, week, month, history), 494-506 (Edit · Pause · Archive as words). Prototype: phone-mid-_vision_project-idp-club.png (Plan · About · Notes · Activity), phone-mid-_vision_habit-idh-spanish.png (Now · December · History; Edit plus a ⋯ menu); all-gaps.md §F.3, §F.5.
   Now: On iPhone everything stacks. The habit page shows Pause in amber and Archive in red as bare words in the header.
   Should: On compact width, the project page gets a Plan | About | Notes | Activity `MiraSegment`, and the habit page gets Now | {Month} | History. Pause and Archive move into a ⋯ menu on the phone. iPad and Mac keep the current columns. Source: prototype.
   Tag: FIX
   Done: ✓ eaae634

7. [Medium] Amount habits use three different wordings for one number
   Where: HabitsAndAnytime.swift:190-193 (Vision card: "10 to go"), 548 (habit page button: "Log some"), 243 (card pill: "+10 pages"); Today/TodayCards.swift:661-662 (Today: "10 of 20", no unit). Prototype: phone-mid-_vision_habits.png and padL-mid-_vision_habits.png ("reading 20 pages · 10 of 20 pages · +10 pages"; Health steps "5,760 to go").
   Now: Reading shows "10 to go" in Vision, "10 of 20" on Today, and on its own page the button reads "Log some" while the card's button reads "+10 pages".
   Should: Manual amount habits read "10 of 20 pages" everywhere. Health and step habits read "5,760 to go". The habit page button matches the card's "+10 pages". Source: prototype; consistency.
   Tag: FIX
   Done: ✓ eaae634

8. [Medium] Paused habits sit in the grid; archived habits can't be found at all
   Where: HabitsAndAnytime.swift:42-46 (all non-archived habits, paused included, in one grid), 120 ("PAUSED" kicker); MiraDomain/Queries.swift:191-196 (`habits()` drops archived habits; nothing in Vision lists them). Prototype: padL-mid-_vision_habits.png ("PAUSED AND ARCHIVED" tray: "journal before bed · paused Nov 30 · 41 days kept · Resume", "phone off at 10 · archived Oct 12 · 9 weeks met · Restore").
   Now: A paused habit keeps a full card with an empty ring. After Archive ("Its history stays."), the habit disappears and nothing can bring it back.
   Should: Show the quiet paper-2 "Paused and archived" tray under Routines, with Resume / Restore. Source: prototype; rule "no button does nothing" (the archive promise).
   Tag: FIX
   Done: ✓ eaae634 (paused tray with Resume)
   Held for astrid: finding archived habits again (UI 9, architect 11)

9. [Medium] The iPhone Habits list uses the iPad card instead of the phone row
   Where: HabitsAndAnytime.swift:33 (cols 1 on compact, same `HabitCard`), 35-39 (Add a tracker + New habit buttons), 117-169 (kicker, streak, footer under the ring). Prototype: phone-mid-_vision_habits.png.
   Now: Each phone card is about 170 pt tall, with the rhythm kicker, a streak line and the log pill under the ring.
   Should: On the phone, one row per habit: ring, italic title, sub, and the log pill on the right ("Log it", "Log one", "+10 pages", "done at 7:04" in pencil). Above the list: an All | Routines filter and a round dark +. Source: prototype.
   Tag: FIX
   Done: ✓ eaae634

10. [Medium] No entrance motion: rings and bars don't grow, cards don't rise, soon-due cards don't glow
   Where: no `miraEntrance` anywhere in Vision (Today uses it, TodayCards.swift:657); PercentRing VisionView.swift:228-241 and the habit/project rings animate only when the value changes. Prototype: vision.css:9 (`.vr-fill.grow` 1.3 s), 23 (`.vbar i.grow`), 53 (`.vf.rise`), 55 (`.vf.soon` glow loop), 202 (log rows rise).
   Now: Vision appears all at once with full rings. Today rises and fills.
   Should: The In focus cards, habit cards and routine cards use `miraEntrance(delay:)`, staggered about 0.05-0.07 s. Rings and bars grow from 0 on first appear. A card due soon gets the soft glow, and Reduce Motion stays respected. Source: prototype.
   Tag: FIX
   Done: ✓ eaae634

11. [Medium] Project page is missing the milestone ✎ / fold chevron, Suggest more, Sprint and Log
   Where: VisionView.swift:687-735 (milestone row: title, date and "x of y"; a reached milestone hides its tasks with no way to open them; no rename or date edit); no "Suggest more", Sprint or Log anywhere (grep). Prototype: padL-mid-_vision_project-idp-club.png ("Milestones · 1 of 4 reached · ◉ Suggest more", each milestone "Feb 15 ✎ … 0 of 3 ⌄", Sprint card "day 11 of 30", Log "what got done").
   Now: A milestone's date can only be set when it is first made, through Commands (`addMilestone(day:)`); the UI has no date field. A finished milestone can't be unfolded.
   Should: Add ✎ (rename and date with the shared DayPicker) and a ⌄ fold per milestone. Suggest more, Sprint and Log are new flows the prototype draws, so astrid should see them first.
   Tag: FIX (✎ and ⌄); ASK-ASTRID (Suggest more, Sprint, Log)
   Done: ✓ eaae634 (✎ milestone sheet and ⌄ fold)
   Held for astrid: Suggest more, Sprint, Log

12. [Low] The same group of projects is called "Other" in one view and "No area" in the next
   Where: VisionView.swift:337 ("Other" in Everything else) vs 171 ("No area" in Areas mode) and 1017 (the sheet's dropdown, "No area").
   Should: Use "No area" in all three. Source: copy rule (plain words, same thing, same name).
   Tag: FIX
   Done: ✓ eaae634

13. [Low] New project and Edit project sheets don't match each other
   Where: VisionView.swift:456-457 (New: placeholder "What is it?" plus the "Give it a name." error) vs 946 (Edit: placeholder "Title", no error text). Both put Done means then Area right after Why (VisionView.swift:1011-1015), which meets astrid's rule.
   Should: Use the same placeholder and the same error line on both sheets. Source: consistency (the call-out 39 comment says the fields are "the same on the new and edit sheets").
   Tag: FIX
   Done: ✓ eaae634

14. [Low] Streak mark is an SF Symbol; on-days kicker uses commas
   Where: HabitsAndAnytime.swift:150, 489 (`Image(systemName: "flame.fill")`); MiraCore/HabitStats.swift:34 (`joined(separator: ", ")` gives "MON, WED, SAT"). Prototype: padL-mid-_vision_habits.png (a small amber drop/flame glyph, `.hd-sk svg` #D9A24E at vision.css:282; kicker "MON · WED · SAT").
   Should: Draw the streak mark as a custom glyph (LineIcon/SVGPath) and join days with " · ". Source: all-gaps.md A6 (custom line icons); prototype.
   Tag: FIX
   Done: ✓ eaae634

15. [Low] Large text: numbers overflow fixed-size rings
   Where: VisionView.swift:228-241 (PercentRing 64 pt frame, text scales relativeTo .body); HabitsAndAnytime.swift:142, 304 (72 pt rings with serif 20 "9.2k" / "4/4"); 281 (focus title `lineLimit(1)`), 145 (habit title `lineLimit(1)`).
   Now: At the larger accessibility sizes, "9.2k", "25%" and "2/4" grow past their fixed rings.
   Should: Use `@ScaledMetric` for the ring sizes, or cap the in-ring text with `minimumScaleFactor`. Let titles wrap to two lines at accessibility sizes. Source: brief (check large text).
   Tag: FIX
   Done: ✓ eaae634
# Vision: UI expert review (interaction and states)

Reviewer lens: logging habits (check / amount / weekly) vs Today, archive/delete/undo, empty and edge states,
dropdown/date rules, rotation, Dynamic Type, VoiceOver, buttons that do nothing.
Code read: `Packages/MiraKit/Sources/MiraFeatures/Vision/VisionView.swift`, `Vision/HabitsAndAnytime.swift`,
`MiraFeatures/Today/TodayCards.swift` (HabitsCard), `MiraDesign/MiraSession.swift`, `MiraDomain/Commands.swift`,
`MiraDomain/Vision.swift`, `MiraCore/HabitStats.swift`, `MiraFeatures/Calendar/CalendarKit.swift` (WeekPips),
`MiraFeatures/Root/AddSheet.swift`. Prototype: `js/pages/today.js` (habit.log), `js/sheets/core-sheets.js` (habit sheet),
shots `/mnt/project-files/prototype-audit/shots/phone-mid-_vision_*.png`.

1. [High] Today's habit rows for amount and Apple Health habits are buttons that do nothing
   Where: Packages/MiraKit/Sources/MiraFeatures/Today/TodayCards.swift:625-628 (`guard h.source == .manual, !h.rhythm.isAmount else { return }` inside a PressScale Button); compare Vision/HabitsAndAnytime.swift:239-247 ("+N unit" pill) and prototype js/pages/today.js:159-163
   Now: On Today, tapping "reading 20 pages" or "walk 15k steps" presses (scale animation) and nothing happens. The same habit on Vision › Habits logs half its goal with "+10 pages". So one habit logs one way on Vision and can't be logged at all from Today.
   Should: Prototype `habit.log`: a Health (auto) habit opens the habit sheet, a manual one logs. Rule: no button does nothing. An amount habit on Today should log the same step as the Vision card (+goal/2). A Health habit should open its page/sheet.
   Tag: FIX
   Not done: Today’s habit rows are in the Today engineer’s files; the shared fix is MiraSession.logHabit and HabitLogPill (eaae634) for them to use

2. [High] Milestones can't be renamed, dated or opened once reached
   Where: Packages/MiraKit/Sources/MiraFeatures/Vision/VisionView.swift:701-746 (milestone row: tick, title, date text, context menu with only Mark reached / Delete); :739 `if !reached { tasks… }`; `Commands.update(_ milestone:title:day:)` in MiraDomain/Vision.swift:120 is called from no view. Prototype shot phone-mid-_vision_project-idp-club.png (✎ beside each milestone date, "3 of 3 ⌄" to open a reached one)
   Now: A milestone's date shows, but nothing in the app sets or changes it, and there's no way to fix a typo in its name. A reached milestone hides its tasks, and there's no way to show them again. Design/audit/qa-log.md:111 says milestones were moved to the shared date picker, but no milestone sheet exists.
   Should: Per the prototype, a ✎ on each milestone opens a small sheet: name, plus a date (None or the shared DayPicker). A reached milestone folds, and its "n of n ⌄" opens it.
   Tag: FIX
   Done: ✓ eaae634

3. [High] Logging an amount on the habit page has no way back, and it's labelled differently from the card
   Where: Packages/MiraKit/Sources/MiraFeatures/Vision/HabitsAndAnytime.swift:541-548 (`performQuietly` … `Text(habit.rhythm.isAmount ? "Log some" : "Log it")`) vs :239-246 (card: `session.perform`, "+10 pages")
   Now: On the habit page, "Log some" adds half the goal with no toast. The Undo button only shows for check habits (:537), so an accidental tap can't be taken back anywhere. The card shows the same action as "+10 pages", the habit page as "Log some".
   Should: Use one label everywhere, "+10 pages" as in the prototype phone-mid-_vision_habits.png. An amount log should offer Undo (toast), as the card does. The quiet rule only covers ticks that untick with a second tap, and that's not true for amounts (MiraSession.swift:103-106).
   Tag: FIX
   Done: ✓ eaae634

4. [Medium] The same habit log gives three different kinds of feedback
   Where: HabitsAndAnytime.swift:267 (card "Log it"/"Log one": `session.perform` → toast "Logged"), :228 (card "Undo": `session.perform` → toast "Cleared", which offers an undo of the undo), :538/:542 (habit page: `performQuietly`, no toast), TodayCards.swift:628 (Today ring: `performQuietly`)
   Now: A check habit logged from Today or the habit page is quiet. Logged from a Vision card, it shows a "Logged" toast. Undone from the card, it shows a "Cleared" toast.
   Should: Design/audit/behaviours.md:487-488 (`habit.log`: "quiet, the ring is the feedback") and :570-571 (`habit.toggle`: quiet, "Log it" ↔ "Undo today"). The card's Log it / Log one / Undo should be quiet like Today and the habit page. The card's "Undo" should also read "Undo today", as on the habit page (:538).
   Tag: FIX
   Done: ✓ eaae634

5. [Medium] An amount habit that reaches its goal shows an empty ring on its card
   Where: HabitsAndAnytime.swift:131-140 (progress arc drawn only `if !done && stats.progress > 0`; the full-ring branch only `if done && !h.rhythm.isAmount`)
   Now: Once "reading 20 pages" hits 20, the card's ring draws only the grey track with "20" in it, so it looks less done than at 10. The habit page fills the ring at the same moment (:520 `done ? 1 : …`), and so does Today (TodayCards.swift:674).
   Should: Draw the full ring when an amount habit is done, matching the habit page and Today.
   Tag: FIX
   Done: ✓ eaae634

6. [Medium] A day counts as "met" for amount habits on some views and not others
   Where: CalendarKit.swift WeekPips `let met = (v ?? 0) > 0` (used by the card's Week span, HabitsAndAnytime.swift:204); MonthHeat HabitsAndAnytime.swift:433 `(values[d] ?? 0) > 0`; rest-day pips :215-217 `> 0`; versus habit page week card :581 `hit = (v ?? 0) >= habit.rhythm.dailyGoal` and HabitStats.swift:95 `met = value >= goal`
   Now: A day with 3 of 20 pages logged is filled on the card's Week and Month spans. It's empty on the habit page's This week, and it doesn't count toward the streak.
   Should: One meaning of "met": the day's goal reached, as the streak and habit page use. Pass the goal (or a met flag from the query) to WeekPips and MonthHeat.
   Tag: FIX
   Done: ✓ e644420 eaae634

7. [Medium] "Add" on Anytime puts the new thing on Today
   Where: HabitsAndAnytime.swift:835 (`openAdd()`) → MiraFeatures/Root/AddSheet.swift:172-174 (`let onDay = p.day ?? (loose ? nil : (day ?? session.today))`)
   Now: Typing "buy batteries" after tapping Add on the Anytime list files it on today. It never appears in the list you were on, unless you type "anytime".
   Should: Add from a list should land in that list, as New habit → Habits and + → Projects do. The Anytime Add should open the sheet with no day (Anytime) as the default.
   Tag: FIX
   Done: ✓ eaae634

8. [Medium] Today's "All" opens Vision on Projects, and no habit can be opened from outside Vision
   Where: TodayCards.swift:617 (`openPlace(.vision)`); VisionView.swift:12 (section defaults to `.projects`, remembered only per view life); MiraSession.swift:35-38 (`Opening` has project/person/collection, no habit or Vision section)
   Now: "Habits · 2 of 5 today · All" lands on the Projects tab. A Today habit can't lead to its own page.
   Should: "All" should open Vision › Habits. An auto habit's tap should open its page, per the prototype `habit.log` (see 1). Add `.habits` / `.habit(UUID)` to `Opening`, as was done for projects.
   Tag: FIX
   Not done: Today’s "All" link is in the Today engineer’s files; Vision already opens habits through MiraSession.Opening

9. [Medium] Archived habits are gone for good; habits can't be deleted
   Where: HabitsAndAnytime.swift:474-478 (Archive → ConfirmSheet "Its history stays."); Queries.habits(includeArchived:) (MiraDomain/Queries.swift:191) is never called with `true` by any view; HabitEditSheet (:667-768) has no Delete, unlike RoutineEditSheet (:383-385) and the project page (VisionView.swift:570)
   Now: After the toast expires, there's no list, filter or Settings row for archived habits, so "its history stays" can't be seen and the habit can't be brought back. A habit made by mistake can only be archived, never deleted.
   Should: Somewhere to see and unarchive archived habits (e.g. an "Archived" fold at the end of Habits), plus Delete in the habit's ⋯ menu as the prototype draws it (phone-mid-_vision_habit-idh-spanish.png "Edit · ⋯"). Where to put them is astrid's call.
   Tag: ASK-ASTRID
   Held for astrid

10. [Medium] Areas have no page, can't be renamed or removed, and a new empty area shows nowhere
   Where: VisionView.swift:169-179 (Areas mode drops groups with no projects: `groups.filter { !$0.1.isEmpty }`); :1016-1025 (the only area command used is `addArea`; MiraDomain has no rename/archive/delete for Area); comment at :990 refers to archived areas that can't be archived. Prototype phone-mid-_vision_area.png (Areas tab, area page "Writing · 2 projects · New project · Edit areas", "add a project")
   Now: "New area…" in the project sheet makes an area that only appears in that dropdown. A misspelled area stays forever. Area cards in Areas mode can't be tapped (plain `Card`, no action).
   Should: Per the prototype, tapping an area opens its page, with Edit areas (rename, remove) and "add a project" (new project with that area preset). Areas mode should list empty areas with an "add a project" row instead of hiding them.
   Tag: FIX (the prototype draws it)
   Done: ✓ eaae634 (Area page on iPad and iPhone, empty areas listed)
   Held for astrid: rename, archive, delete and reorder (architect 10)

11. [Medium] Large text clips: fixed heights around scaling text, and system fonts
   Where: VisionView.swift:61 (search field `height: 40`), :202 (status filter segments `frame(height: 34)`), :594 and :630 (project head pills `height: 34`), :225-241 (PercentRing: text scales, ring fixed at 64); HabitsAndAnytime.swift:142 (72 pt ring with scaling `serif(20)` "9.2k"), :497 (Edit pill `height: 26`), :584 (week pips 24×24), :644/:656 (history labels fixed 100/60 wide); :150 and :489 `Image(systemName: "flame.fill").font(.system(size: …))`
   Now: All `MiraTheme.Fonts` are `relativeTo:` and grow with Dynamic Type (Theme.swift:81-86), but these containers don't grow with them. At AX sizes, labels overflow pills and rings, the week letters spill out of their circles, and "Someday 1" clips. The flame uses the system font, and it doesn't scale.
   Should: Use minHeight/padding instead of fixed heights, and scale the rings with `@ScaledMetric`. Rule: "Views use MiraTheme colours and fonts only", and check large text (BRIEF). Use MiraTheme fonts (or a LineIcon) for the flame.
   Tag: FIX
   Done (part): ✓ eaae634 rings scale with text, rows wrap; not checked at the largest sizes on a device

12. [Medium] VoiceOver: habit cards and project links read badly
   Where: HabitsAndAnytime.swift:127-160 (the card's open Button has no label, so VoiceOver reads ring number, title, sub, "flame", streak, "days" one by one, and done state isn't announced); :578-589 and :211-221 (week pips read "M, T, W…" with no done/not-done state); VisionView.swift:877-888 (link rows use `.onTapGesture`: no button trait, not reachable by keyboard, and the icon is `.book` here but `.link` in the sheet at :1029)
   Now: The same habit on Today has one label ("title, sub") and `.isSelected` when done (TodayCards.swift:650-651). On Vision it has neither.
   Should: Give the card one combined label like Today, with the done trait. Give each pip a label ("Mon, done"), or one summary label ("3 of 7 this week"). Make link rows Buttons with the `.link` icon.
   Tag: FIX
   Done: ✓ eaae634

13. [Low] Deleting a routine uses the system dialog; everything else uses ConfirmSheet
   Where: HabitsAndAnytime.swift:401-406 (`.confirmationDialog("Delete this routine?")`) vs VisionView.swift:546-551 (project delete) and HabitsAndAnytime.swift:474-478 (habit archive), both `ConfirmSheet` (MiraDesign/Toast.swift:136)
   Now: The routine confirmation is an unthemed system action sheet, with a different look and button order.
   Should: Use the shared ConfirmSheet ("Delete morning?" with "Its steps go to Trash" or similar). Rule: themed shared components in sheets.
   Tag: FIX
   Done: ✓ eaae634

14. [Low] The two project groupings disagree on names and on Done
   Where: VisionView.swift:171 (Areas mode: "No area", Done projects mixed into their area) vs :335-339 (Focus mode: "Other", Done gathered at the end)
   Now: Switching Focus | Areas renames the same group and moves finished projects in among live ones.
   Should: Use one name for projects without an area, in both modes, and keep Done last in both.
   Tag: FIX
   Done: ✓ eaae634

15. [Low] Focus states and prompts that don't act
   Where: VisionView.swift:585-600 (the "Focus" pill toggles on any status), :149 (In focus lists only `isFocus && status == .active`); :314 ("add a first step" pencil text on a focus card with no steps is plain Text); :941-946 / :983 (Edit project with an empty title turns the field red but shows no "Give it a name.", which New project (:457), New habit (:687) and New routine (:365) show)
   Now: A paused or someday project can show a lit "In focus" pill, yet it's never in "In focus". "add a first step" reads like an action but does nothing. The edit sheet fails silently.
   Should: Either turn off or hide the Focus pill unless the project is active, or say "in focus when active". Make "add a first step" open the project (or an inline add). Show the same error line in the edit sheet.
   Tag: FIX
   Done: ✓ eaae634 (Focus only for active projects, "add a first step" acts)

Checked and fine: deadlines in both project sheets use the shared DayPicker with "None" (VisionView.swift:462, :951), with Soft/Hard as a fixed two-chip set. Area is a MiraDropdown with "New area…". Habit "On days" with none ticked stays blocked. Archiving a habit and deleting a project both go back to the list. A paused-status filter with nothing in it says so. Habit counts on Today and on Vision both use `habitsDue`.
# Vision (projects, habits, areas, anytime): software architect review (Dec 19)

Lens: structural consistency. Every finding was traced in the source; the Swift was read, not built.
Not repeated here because they were already filed: Watch/complication habit filter and weekStart (today-architect 7),
the amount-habit quick log differing per surface (today-architect 8), the Anytime tick on Today (today-architect 9),
and Calendar's own habit "done" counts (calendar-architect 5).
Paths are under Packages/MiraKit/Sources unless they start with App/.

1. [High] A milestone is "reached" in one way on the project page and in another everywhere else
   Where: MiraFeatures/Vision/VisionView.swift:667-675 (`reachedFlags = m.isDone || all its tasks done`, and "N of M reached", both worked out in the view); against MiraDomain/Queries.swift:144 (nextTask), :169 (progress, `milestoneReached: e.milestone?.isDone == true`) and :180 (`deadlines(in:)`, `where !m.isDone`), which only look at `isDone`. deadlines() feeds Calendar › Day (MiraFeatures/Calendar/CalendarPages.swift:289), Ask (MiraDomain/Ask.swift:119) and the weekly reset's Ahead (MiraDomain/WeeklyReset.swift:79)
   Now: when she ticks the last task of a dated milestone, the project page draws it ticked and counts it in "1 of 4 reached". The same milestone still shows as coming up (and later as late) in Calendar, Ask and the weekly reset, because `isDone` was never set. The rule sits in a view, so nothing else can use it and no test covers it.
   Should: one domain rule, for example `Queries.isReached(_ milestone:)` plus `milestoneProgress(of:)` giving reached and total, used by the project page, nextTask, progress and deadlines. Add a test where every task is done and isDone is false. Source: CLAUDE.md, "never cache a derived number on a screen; add a query"; the project page and Calendar must agree.
   Tag: FIX
   Done: ✓ e644420 eaae634

2. [High] Deleting a project leaves its tasks live and still showing its name, and the confirm sheet says they go to Trash
   Where: MiraFeatures/Vision/VisionView.swift:547 ("Its steps stay in Trash until you empty it."); MiraDomain/Commands.swift:378-385 (`delete(_ project:)` sets only `project.deletedAt`); MiraDomain/Trash.swift:96-111 (restore brings back alongside items for pages only). Deleted project still named at MiraFeatures/Today/TodayCards.swift:378, Vision/HabitsAndAnytime.swift:872 and :906, Calendar/CalendarKit.swift:47, and in search text at MiraDomain/SearchQueries.swift:22
   Now: the project's tasks stay on Today, Anytime and Calendar with the deleted project's title under them. When Trash is emptied, the `.nullify` rule (MiraModel/Planning.swift:47) silently takes the project off them. People are filtered with `deletedAt == nil` before their names show (Library/LibraryView.swift:587); projects are not.
   Should: do what the sheet promises, as page delete does: soft-delete the project's open tasks with the same `deletedAt` and bring them back together in `restore` (Trash.swift:100-101 is the pattern). Add a test for delete, restore and empty. Until then, no screen should show a deleted project's title. Source: the confirm copy; the "deletes recoverable" rule.
   Tag: FIX
   Done: ✓ e644420 eaae634

3. [High] "In focus" means four different things, and focus has two write paths
   Where: Vision/VisionView.swift:149 (`isFocus && status == .active`); Calendar/CalendarPages.swift:1062 ("Focus this week/month" = `projects(status: .active).prefix(4)`, which ignores isFocus); App/MiraWatch/MiraWatchApp.swift:240 (Next steps = `isFocus`, any status, so paused and done projects too); App/MiraWidgets/WidgetReader.swift:255-256 (first `isFocus` that isn't done, paused included); MiraDomain/Queries.swift:155 (sorts isFocus first whatever the status). Writes: VisionView.swift:586 (`update(project) { $0.isFocus.toggle() }`, toast "Saved") against MiraDomain/WeeklyReset.swift:61-64 (`setFocus`, toast "… · in focus")
   Now: a paused project left in focus shows on the Watch's Next steps and in the project widget, but not under In focus in Vision. Calendar's "Focus" card lists projects that aren't in focus. The same tap gives two different toasts.
   Should: one `Queries.focusProjects()` (active and isFocus) used by Vision, Calendar, the Watch and the widget, and the project page calls `setFocus`. Add a test.
   Tag: FIX
   Done: ✓ e644420 eaae634

4. [Medium] "Next step" is computed two ways, and they can name different tasks
   Where: MiraDomain/Queries.swift:140-147 (`nextTask`, sorts on the Double sortOrder) against :166-170 → MiraCore/ProjectProgress.swift:35-43 (`nextStep`, sorts on `Int(e.sortOrder)`). Uses: nextTask in FocusProjectCard (VisionView.swift:269), the project page (:800), the Watch (MiraWatchApp.swift:240) and Ask (Ask.swift:173); nextStep in ProjectLine (VisionView.swift:398), nudges (MiraDomain/Nudges.swift:27-29) and the widget fallback (WidgetReader.swift:260)
   Now: Entry.sortOrder is `Date().timeIntervalSinceReferenceDate` (Commands.swift:47). New project › "First steps" adds every line in the same second (VisionView.swift:499-501), so `Int(sortOrder)` ties and `project.entries` (an unordered relationship) decides. The "→ next" on an Everything else or Areas row, and the nudge's "Next: …", can name a different step from the In focus card and the project page. The project page orders tasks a third way, by (sortOrder, createdAt), at VisionView.swift:665.
   Should: one ordering. Either `progress(of:)` takes its next step from `nextTask`, or ProgressTask carries the Double order plus createdAt. Add a test with two tasks made in the same second. The existing test (MiraCoreTests/LabelAndParserTests.swift:155-173) never sets `milestoneReached`, so the QA Dec 19 "skip a reached milestone" fix is untested.
   Tag: FIX
   Done: ✓ e644420 eaae634

5. [Medium] Inside Vision, the Month view and the habit page disagree on which days a habit was met
   Where: Vision/HabitsAndAnytime.swift:424-439 (MonthHeat, the Habits list's Month span: `values[d] > 0` for the last 28 days, every day); against MiraDomain/Queries.swift:211-222 (`monthsMet`: value ≥ the daily goal, only on due days, only from startedOn), used by the habit page's month line and History (HabitsAndAnytime.swift:455, 595-663), and the week card's `>= dailyGoal` (:568, :581)
   Now: an "8 glasses" habit with 3 logged is a filled square on the Habits list and not met on its page. On a Mon/Wed/Fri habit, rest days look the same as missed days, and days before the habit started show as missed.
   Should: MonthHeat reads a met-per-day query (from `monthsMet` or a `Queries.metDays(of:in:)`), so that both views show the same days.
   Tag: FIX
   Done: ✓ e644420 eaae634

6. [Medium] The habit page's "This week" numbers are worked out in the view, and the QA fix for them has no test
   Where: Vision/HabitsAndAnytime.swift:563-576 (target, met, left); Design/audit/qa-log.md:80 ("3-times-a-week habit met by Thursday", checked by "code")
   Now: target, met and "N left this week" are computed in the view from `stats.week`, next to HabitStats' own `countThisWeek` (MiraCore/HabitStats.swift:90, 112). The two can drift, and the fix can't be tested on Linux.
   Should: add `weekTarget`, `weekMet` and `weekLeft` to HabitStats in MiraCore, and test daily, on-days and times-a-week habits (MiraCore tests run anywhere). Source: CLAUDE.md, "never cache a derived number on a screen".
   Tag: FIX
   Done: ✓ e644420 eaae634

7. [Medium] Routine and milestone deletes are soft deletes that never reach Trash
   Where: MiraDomain/Vision.swift:59-66 (`delete(_ routine:)`), :141-151 (`delete(_ milestone:)`); MiraDomain/Trash.swift:10-11 (Trashed has no routine or milestone case), with the header at :6-8 describing this exact bug for other types (Dec 18 audit)
   Now: Undo lasts only as long as the toast. After that, the routine or milestone can't be brought back and is never purged, so it stays in the store and syncs forever. A deleted milestone's tasks are also unlinked, so restoring it by hand wouldn't put them back.
   Should: add `.routine` and `.milestone` to Trashed. Restoring a milestone puts back the tasks that were unlinked with it, and Empty Trash purges both. Add a test for each.
   Tag: FIX
   Done: ✓ e644420 eaae634

8. [Medium] New project writes to the model from the view, and "New area…" saves before the sheet does
   Where: Vision/VisionView.swift:496-497 (`p.doneMeans = …; p.links = links` on the model inside the sheet); MiraDomain/Commands.swift:330-344 (`addProject` has no doneMeans or links); VisionView.swift:1016-1025 (the dropdown's "New area…" runs `addArea` through `session.perform`, with its own toast, while the sheet is still open)
   Now: Done means and links skip Commands. Cancelling New or Edit project after making an area leaves the area behind, and a second toast ("Area added") shows in the middle of the sheet.
   Should: `addProject(title:why:doneMeans:links:deadline:deadlineKind:area:)`. Make the new area part of the sheet's Save: pass the name and have the command make or reuse the area, so that one Undo covers both. Source: CLAUDE.md, "all data changes go through Commands"; "never mutate models from a view".
   Tag: FIX
   Done: ✓ e644420 eaae634

9. [Medium] Area groups are keyed by name, so duplicate or reserved names break the lists
   Where: Vision/VisionView.swift:171-173 (`ForEach(groups…, id: \.0)` with a synthetic "No area" group); :335-339 and :350 (`id: \.0` with synthetic "Other" and "Done" groups); MiraDomain/Commands.swift:351 (the name check in addArea only sees this device's store)
   Now: an area she calls "Done" or "Other" clashes with the synthetic group of that name. Two devices that each make "Writing" before they sync end up with two areas (CloudKit has no unique constraints), so two groups share one ForEach id. That is undefined in SwiftUI: rows go missing or repeat. Projects with no area are also called "No area" in Areas mode and "Other" in Focus mode.
   Should: key groups by Area.id, with a fixed sentinel id for the synthetic groups. Merge areas with the same name when reading (one Query that returns the area groups, used by both modes). Use one label for projects with no area.
   Tag: FIX
   Done: ✓ e644420 eaae634

10. [Low] Areas can only be added: no rename, archive, delete or reorder, and `Area.archivedAt` is never written
    Where: MiraModel/Planning.swift:11-12; MiraDomain/Queries.swift:133-137 (filters on archivedAt); Vision/VisionView.swift:990 (comment: "An archived area isn't offered"); the only area command is Commands.swift:347. Entry.area can be set in the item editor (MiraDesign/ItemEditor.swift), but no screen reads it
    Now: a typo'd area stays forever, and the archived-area paths are dead code.
    Should: decide where areas are managed. The prototype's iPhone has an Areas tab (Design/audit/all-gaps.md F1). Then add rename, archive and delete commands with Undo.
    Tag: ASK-ASTRID
    Held for astrid

11. [Low] Archived habits can't be found again
    Where: MiraDomain/Commands.swift:432-440 (`archive`, "Its history stays."); `habits(includeArchived: true)` is used only for sortOrder (MiraDomain/Vision.swift:80) and export (DataTransfer.swift:77); no command or screen lists archived habits or unarchives them
    Now: once the toast is gone, archiving works like a delete that can't be undone.
    Should: an "Archived" list on the Habits page with Unarchive, or archived habits in Trash. Either way it's a new flow.
    Tag: ASK-ASTRID
    Held for astrid

12. [Low] The link between a routine and a habit is stored twice, and editing a step drops it
    Where: MiraCore/Kinds.swift:70 (`RoutineStep.habitID`, in the routine's JSON blob, read by toggleStep at MiraDomain/Rituals.swift:104 and shown at HabitsAndAnytime.swift:328); MiraModel/Planning.swift:127/188 (`Habit.routine` relationship, written only by NebulaImport.swift:369 and the preview world, never read); MiraDomain/Vision.swift:48 (update keeps a step only when its words are unchanged)
    Now: renaming a step in the routine editor makes a new RoutineStep without habitID, so ticking it no longer logs the habit, while `Habit.routine` still points at the routine. The two links drift apart.
    Should: one link. Keep `habitID` on the step and drop the relationship in the next schema version, or the other way round. Keep habitID when a step is reworded (match by position, or let the editor carry step ids).
    Tag: FIX
    Done: ✓ e644420

13. [Low] The same habit action shows a toast on one screen and not on the other
    Where: Vision/HabitsAndAnytime.swift:228, 241, 267 (Habits card: Undo, +N and Log it through `session.perform`, so a toast); :538, :542-546 (habit page: Undo today and Log it through `performQuietly`, so no toast); MiraDesign/MiraSession.swift:102-104 (rule: a habit ring is quiet)
    Now: logging on the card shows "Logged · Undo"; logging the same habit on its page shows nothing.
    Should: one rule for habit logging, in line with MiraSession's tick rule, used by both.
    Tag: FIX
    Done: ✓ eaae634 (MiraSession.logHabit: amounts toast with Undo, checks are quiet everywhere)

14. [Low] A hard deadline that has passed reads "days over" in Vision and "days late" everywhere else
    Where: Vision/VisionView.swift:251-257 (DeadlinePaceLine builds its own words, "N days over"); MiraCore/ProjectProgress.swift:46-57 (DeadlinePace, "N days late", used by Ask.swift:122 and NudgePlanner.swift:236 and tested at LabelAndParserTests.swift:177-179)
    Now: the same late project reads "3 days over" on its Vision card and "3 days late" in Ask and the nudge.
    Should: the overdue words come from MiraCore (a DeadlinePace variant for the "104 days" count) and are tested there.
    Tag: FIX
    Done: ✓ e644420 eaae634

15. [Low] Most of Vision's Dec 19 QA fixes and its commands have no tests
    Where: Design/audit/qa-log.md:77-84 (milestone skip, reached milestone, weekly "left", empty On days: all "code"); Tests/MiraDomainTests has no test for `delete(_ project:)` with tasks plus restore, `setPaused`, `archive`, `toggleDone(_ milestone:)`, `addArea` from the dropdown, or the focus definition
    Now: the fixes live in views or untested queries, so they can come back unnoticed.
    Should: once 1, 4 and 6 are moved into Queries or MiraCore, add one test per QA line, plus project delete/restore and milestone reached/deadline agreement.
    Tag: FIX
    Done: ✓ e644420 eaae634
