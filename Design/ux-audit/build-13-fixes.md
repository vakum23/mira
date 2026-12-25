# Build 13: fixes from the whole-app UX audit

**Update Dec 23:** astrid chose to ship the finished fixes first. Build 13 = what is already coded. Everything else in this file, plus the hands-on batch, is build 14.

Written from the code at main 3de54ff (build 12). Rule for all of it: keep Mira's look (type, colours, cards, feel); where the prototype and plain logic disagree, logic wins.

Status words: **In code** = read in the source, certain. **Check** = suspected, look at it running before changing it. Nothing here has been seen on a running app yet; the hands-on pass comes when the Mac is back, and may add a batch 4.

Nothing in this file needs a schema change. (Tick-off lists do; see the separate note sent Dec 22.)
Every fix gets an automated test. Anything marked **Mock** is drawn in the mock linked at the end.

## House rules these fixes follow (put them in the release gate)
1. Tapping a thing's circle or box ticks it. Tapping its name opens it. On every page and device.
2. Squares are tasks. Circles are habits. Bars are progress over a week, month or goal. Nothing else borrows those shapes.
3. If a thing exists, it can be found by search, moved, corrected, and brought back after deleting.
4. The same action has the same word everywhere, and a word has one meaning.
5. Nothing is left out silently. If a page can't show something, it says so in a line you can tap.
6. A control for a day acts on the day on screen, not on today.

---

# Batch 1: things that go missing or can't be done

**1.1 Unfinished tasks from earlier days vanish from Today. In code. Mock.**
`Queries.items(on:)` only matches that day, and only Close out moves open tasks on. Skip Close out once and the task is gone from Today, widgets and Watch.
- New query `earlierOpen(before:)`: kind task, filed, open, not deleted, not repeating, day before today, project not finished or deleted. Newest day first.
- Repeating tasks that come round less than weekly (monthly, yearly, every N weeks) also show their one latest missed day until it's ticked, skipped, or the next one arrives. Daily and weekly ones don't: they come round again soon.
- A group "From earlier" at the top of the to-do list, on iPhone, iPad and Mac. Each row: box, title, the day it was for ("Sat", "Dec 12"). Show 3, then "Show 9 more". Header control "Move all": To today / To Anytime, one Undo for the lot. Row menu and swipe as on any task.
- Never change a task's day by itself. Ticking one records it done today.
- Today's count and Mira's line say both: "4 to do · 3 from earlier". Today widget and Watch include them after today's own.
- Replaces the iPad/Mac "carried" line, which only knew about tasks Close out had moved. Close out offers them too.
- Tests: missed yesterday shows; 200 old ones show 3 and a count; a repeating daily one does not pile up; a missed monthly one shows once; Move all then Undo restores every original day.

**1.2 A past day's task, opened from Calendar, can't be moved. In code.**
`ItemDetailSheet` hides Tomorrow, Move to and Anytime when the day is before today (`late`). Show "Move to today" and "Move to…" there.

**1.3 iPhone Today › To do leaves out tasks that have a time. In code. Mock.**
The header counts them all, the list shows only untimed ones. List every task for the day; timed ones first, with the time. They still show on the schedule too. Test: the number in the header equals the rows.

**1.4 Today's Schedule silently drops things. In code. Mock.**
`entries()` uses `timeline.blocks`, so all-day, multi-day and untimed events, and any event of 4 hours or more, never appear, and it can say "Nothing planned" on a day with a wedding on it.
- A strip above the hours for all-day, multi-day ("day 2 of 5") and untimed events, and deadlines due today. Two lines at most, then "+2 more". Each opens its thing.
- Events of 4 hours or more are drawn at their real length as a quiet tinted band with the title pinned at the visible top, with other things drawn over it. Tappable.
- "Nothing planned" only when all of these are empty. `miraLine` stops skipping long events.
- Same on iPad, Mac, widgets. Tests for each kind, and for the empty wording.

**1.5 "Let go" means two different things. In code. Mock. Approved by astrid Dec 22.**
On Today, Anytime, notifications and Plan my day it hides the task where only a project page can bring it back; in Weekly reset it deletes.
- Use "Delete" everywhere. It goes to Trash, with Undo. On one day of a repeating task, "Skip this time".
- Finishing a project with open tasks: "Delete them too" / "Keep them". 
- Tasks already let go: list them in Trash under "Let go earlier", with Put back. Don't auto-empty those. The project page's fold stays while it has any. Keep the stored status so files still import and export.

**1.6 A habit can't be logged for a past day. In code. Mock.**
`log(habit, on:)` and `tap(habit, on:)` already take any day. Let the week circles on the habit's page, and the habit circles on any past day or week in Calendar, tick or un-tick that day. Future days stay flat and don't look like circles you can press. Toast names the day: "Logged for Mon". Streaks recount. Amount habits open the amount sheet (1.9) on that day.

**1.7 Search can't find lists, routines or trackers. In code.**
`searchDocs` skips them. Index list titles and lines, routine names and steps, tracker names. Results open the thing itself; a list opens scrolled to the line.

**1.8 A tracker taken off Today is gone for good. In code. Mock.**
The ✕ sets `deletedAt`; Trash doesn't list trackers, and Put back makes a new empty one.
- Trash lists trackers. Restoring brings back its history.
- In the Trackers sheet, "Put back" lists the real removed ones first, by name with last-used date, before the new built-ins.
- Row word is "Delete tracker", not an ✕.

**1.9 Totals can’t be corrected. In code. Mock.** Once the toast is gone, a wrong number stays.
`NumberField` strips "-", and `AmountSheet` only adds. Tapping the number on a tracker tile or amount habit opens one shared sheet: the day (themed date picker, defaults to the day on screen), the total for that day, typed. Quick + buttons keep adding. Add a command that sets a day's total, returning Undo. Health-filled ones say "From Apple Health" and aren't editable.

**1.10 The habit circle (already queued). Three additions.**
- Rule 1 applies on Today too: circle logs, name opens the habit. Today is the only page where the whole row logs.
- One feedback everywhere: the circle fills, light tap felt, toast with Undo. Today is quiet and Calendar isn't.
- A rest day has no empty circle. Show "rest day · next Fri" with a flat dash, and "Log anyway" in its menu. An empty circle that ignores a tap is the exact bug astrid reported.
- Calendar's VoiceOver says "Log again" when a tap un-logs. Fix the label.

---

# Batch 2: the same thing should work the same everywhere

**2.1 Task marks. In code.** Tasks are round on Today's list, project page, Anytime, Watch and widgets, but square on the schedule, Calendar and Search. Square (rounded corners) everywhere, through the shared `Check`. Habits stay round.
**2.2 Weekly and monthly progress. In code.** Week › Habits and the Month tiles draw progress as a tick circle. Use a small bar ("3 of 5"). Month tiles open the habit.
**2.3 Tapping a thing opens that thing. In code.** Fix: all-day bar in Week (opens the day), span chips, deadlines in the day strip, an area's Coming up rows, This week lines in Anytime (do nothing), Due and Ahead rows (open the day, not the project or person), Filed today rows in Inbox (do nothing), people on the item card (do nothing), place and words tracker tiles (do nothing).
**2.4 Controls act on the day on screen. In code.** The held + menu adds to today even when Calendar shows another day. Pass the shown day to Task, Note and Add anything. The Event/Task switch appears on Calendar too.
**2.5 Default time for a new event. In code.** Three answers now (next free half hour, 12 PM, 9 AM). Always the next free half hour on that day; on another day, the first free half hour after the day starts.
**2.6 Events kept in Mira. In code.** Same form as calendar ones: add All day and Place. `EntryDraft` already allows no start. If Place has nowhere to be stored without a schema change, leave Place out and tell me.
**2.7 Move to sheet. In code.** Offers "Anytime" for events, which have none. Hide it for events.
**2.8 Anytime rows. In code.** Same button is a bare chevron on iPhone, "Plan it" on Mac, "Today" in Today's fold. One labelled button, "Pick a day", opening Move to. "Today" stays first in the menu and as a swipe.
**2.9 "Edit" in a long-press menu. In code.** Opens the card, where you press Edit again. Go straight to the editor (`EditorTarget(direct: true)`).
**2.10 Trackers: making and editing. In code.** The two screens list different options in a different order (Goal/Total/Since/Until; where Apple Health sits). Same words and order as the approved making flow.
**2.11 Tracker tiles. In code.** No menu at all. Long press: Edit, Set amount, Move, Delete tracker.
**2.12 Swipes. In code: none exist.** Task rows: swipe right ticks, swipe left shows Move and Delete. Calendar and Today's schedule header: swipe sideways for the next or previous day, week or month. Must not fight drag-to-reorder, the ink page, or the system back swipe: rows only at the row, pages only on the header strip and day grid. Final (Dec 24): the header strip only, not the day grid.
**2.13 Item card. In code.** Shows no steps and has no Delete. Add both. Row menus everywhere: Edit, Move to…, Tomorrow, Move up, Move down, Delete, in that order.
**2.14 Project lists on iPhone. In code.** "Find a project" is hidden on iPhone, the device that needs it most. Pull down to show it once there are more than 8 projects.

---

# Batch 3: dead ends, hidden places and words

**3.1 Inbox in one list. In code. Mock. Approved by astrid Dec 22.** After 14 days a line moves itself to a second tab, "Unsorted", and "File these" folds them into one note. One list instead, newest first, with an "Older than two weeks" heading and the same actions. The badge counts everything waiting.
**3.2 Trash is buried in Settings › Data. In code.** Give it its own row on the main Settings page, with a count. Delete messages say "It goes to Trash". The item "Remove" already goes there but doesn't say so. Search with no result offers "Look in Trash".
**3.3 The "Hands-on" choice does nothing. In code. Approved by astrid Dec 22.** Its own caption admits it. Hide it until it does. Anyone set to it reads as Helpful.
**3.4 "Time zone & travel" has no controls. In code. Approved by astrid Dec 22.** Fold its one line into Settings › Planner.
**3.5 "What Mira did" opens the wrong tab. In code.** It opens Ask. Open the list of what Mira did.
**3.6 Two things are called Mira. In code. Approved by astrid Dec 22.** On Today the switch says Planner / Mira on iPhone and Notebook / Mira on iPad, and Mira is also the chat in the middle tab. The switch says "Page" / "Day" on every device: the page you write, the day laid out. Keep the pencil icon; drop the orb there, so the orb always means the chat.
   The three tabs under it say Day, To do, Habits on iPhone: rename that first tab "Schedule", as its own card is titled.
**3.7 Words. In code.** Hard/Soft deadline: "Must be done by" / "Aim for". Blocks/Spread/Glance in Calendar: keep the names, but show the existing one-line explanation under each in the menu on iPhone too (Check). "Free until 6 PM" stays.
**3.8 The free-time band says in its code that it opens when tapped. It doesn't. In code.** Tap opens the hours; holding an empty hour adds there.
**3.9 No way back a day from Today. In code.** "Wed ›" leaves for Calendar. Add "‹ Mon" beside it. Both open that day in Calendar with "Today" one tap away.
**3.10 Project page. In code.** The iPhone tab "Activity" holds a card called "Linked". Call the tab "Linked". Tapping "Add a deadline" opens the whole project editor; open just the date picker.
**3.11 Habits. In code.** "New routine" repeats the page's +. On the Routines filter the + makes a routine; remove the link. The filter reads All | Routines, but All hides none of them: "Habits | Routines" (Check).
**3.12 Amount goals. In code.** The stepper takes about 60 taps to reach 10,000. Let the number be typed.
**3.13 Closed card on Today. In code.** Has a tick that isn't a control. Use the plain mark, not `Check`.
**3.14 Notes. In code.** Pinned notes show twice under By topic (`!$0.isPinned || true`). "Add a topic" makes an "Untitled note" and jumps into it: it should make the topic and stay. "Copy text" has a tick icon: use the copy one.
**3.15 Marks menu on the page. In code.** "Not a task" and "Note" do the same thing in one menu. Keep Note.
**3.16 System controls. In code.** Item editor uses a system confirmation dialog; notebook More uses a system switch. Use the shared ones.
**3.17 Item editor. In code.** Project and People disappear when none exist, and a project can't be made from its dropdown. Always show them, with "New project…" and "New person…" at the end.
**3.18 Watch. In code; Check calendar access.** Next up ignores calendar events, so "Nothing else today" can be wrong. Send today's calendar events across with the rest if possible. If not, it says "Nothing else in Mira today". Habit labels show only the first word: wrap to two lines.
**3.19 Page slides under the top bar while scrolling. Check.** IMG_2875 shows "Projects Areas Habits" sliced in half under the search and inbox buttons. The bar needs a solid paper background or fade.

---

# Left alone on purpose
The one adaptive +, the held + menu, the orb-only middle tab, the header, the Schedule's width on iPad, no date chips, tags on collection items, trackers' making flow. All approved by astrid and none are in the way.

# Order
Batch 1 first, then 2, then 3. astrid approved 1.5, 3.1, 3.3, 3.4 and 3.6 on a card (Dec 22, 7:30 PM PT), so nothing is held.

# Mock
https://claude.ai/artifact/9E2ofcrgr45NoX5ggZXFZt (source: /mnt/project-files/mocks/build-13-flows/index.html). It shows behaviour and layout; use the real shared pieces for exact sizes.
Plain-language list for astrid: /mnt/project-files/ux-audit/changes-from-prototype.md. Copy its lines into the repo log "Logic over prototype" as each ships.

# Added Dec 23 for build 14: tap sizes
From the build thread's known-issue lists. "44 points" is for touch (iPhone, iPad). On Mac, with a pointer, today's sizes are fine and stay.

**4.1 Today's paper schedule.** Make the whole line the tap, from the time to the right edge; the tick box keeps its own 44 by 44 target at the start. Give every line at least 44pt. When items in an hour would sit closer than that, stretch that hour (the hour scale already allows uneven hours) so the hour labels stay true. Never push an item past the next hour's label. Two at the same time stack, 44pt each. An event block shorter than 44pt is drawn 44pt tall. Tests: items at 9:00, 9:15, 9:30 and 9:45 each open their own item; no two targets overlap.
**4.2 Pills and the small switch.** The pill stays 34pt to look at, with a 44pt tap area, and stacked or wrapped pills get at least 10pt between rows so the areas never overlap. The small switch grows to 36pt to look at, 44pt to tap.
**4.3 Month grid.** Cells are 44pt tall and as wide as their column, with no gap between rows. The day's circle grows to 34pt. If a sheet gets too tall on the smallest iPhone, it scrolls; the cells don't shrink.
When each is done, take it off the tests' known-issue lists.

# Batch 4: from using the running app (IN PROGRESS, not the last word)
Seen on the iPhone 17 Pro Max simulator, build 202612231146, light mode, fresh install with the welcome's sample. The iPad and Mac haven't been tried yet, and on iPhone only the welcome, Today, a habit's page and a task's card.

**5.1 BLOCKER for 13: sheets stop responding where they're drawn after a date is picked.** Seen every time. In "set the total" (habit page, tap a past day), pick a date: the calendar closes, the sheet shrinks, but taps land on the old layout. Cancel and Save pick dates instead. Swiping the sheet down does close it. Move to and the event and task forms are NOT checked yet.
**5.2 For 13: the same sheet allows a future day** (Dec 31). Future days off.
**5.3 Changing the day in that sheet drops the number just typed**, without a word. Keep a number the person typed; only replace one that was loaded.
**5.4 On Today, tapping the amount on a habit row ("5 of 10") adds 5 more.** It should open "set the total" (1.9). Only the circle logs.
**5.5 A finished amount habit doesn't look finished.** At 10 of 10 and 15 of 10 the circle is a dark empty ring. Fill it with the tick, like every other habit.
**5.6 Opening a habit from Today moves you to Vision, and its back link says "Habits".** Back should return to Today, where you came from.
**5.7 Today's first tab says "Nothing planned" when there are things to do.** With 2 tasks for today and none timed, the first thing a new person sees is an empty page. Say "Nothing at a set time" with a tappable "2 things to do", and open on To do when the schedule is empty.
**5.8 "This week" becomes "today".** The sample line "book a dentist visit this week" is filed on today. It should sit in Anytime under This week, as the welcome's own "I found 6 things" page groups it. From every way of adding.
**5.9 New habit opens as a tall, nearly empty page with the keyboard down.** Fit the sheet to the form, put the cursor in Name, and turn autocorrect off for the unit.
**5.10 Sheets put their buttons in different places.** New habit: Cancel and Save under the form. Set the total: Cancel and Save at the top. The task card: an x. One pattern (changed Dec 23, 9:20 PM PT): every form has Cancel and its main button in one shared footer bar, pinned above the keyboard, on every device; x at the top for cards that only show something. Exception: the tracker steps keep Cancel and Next or Save at the top (Question 3, accepted by astrid).
**5.11 The notifications question appears the moment Today first opens**, with no reason given. Ask when the person first sets a reminder or turns nudges on, or after one line saying what they'd get.
**5.12 "No habits yet." is a dead end.** Add "Add a habit" there, as Trackers already does. Hide "Edit" on Trackers when there are none.

Works well: tapping a habit's name opens it, its circle logs with Undo, past days can be logged, task boxes are square, the + on Habits makes a habit, the count at the top follows ticks.

## From astrid's Settings › Data screenshot (Dec 23, evening; a build before 13). For build 14
**5.13 Nobody can find the routines repair.** In code. The Data page never mentions it; it only shows after a file is chosen, as the button's own words ("Fix 15 routines"). If the backup also has anything new, the button says "Import 20 things" and the note above it counts the routines as tasks ("puts 18 tasks back in Nebula's order"), so routines aren't named at all.
- Data page, Import from Nebula: "Choose the same backup again to bring in what's new and fix routines and task order from an earlier import."
- Review page: always say what will be fixed, using `repairWords(tasks:routines:archives:)`, whether or not there is anything new. Button when there's both: "Import 5 and fix 15 routines".
- Tests: routines only; tasks only; routines plus new things. None may call a routine a task.
**5.14 Data page order.** A red Remove sits between two import rows. Three cards: "Back up" (Make the file); "Bring things in" (Mira file, Nebula, a list); "Remove" at the bottom (what came from Nebula, then Delete everything). Trash already has its own page in 13.
**5.15 "Remove what came from Nebula" pushes its button to its own line.** Shorten the title to "Remove Nebula's things" and let every row keep its button beside the title; if a title must wrap, the title wraps and the button stays.
**5.16 The soft button is darker than the card in dark mode, so it barely looks like a button.** Give it a step lighter than the card, in every dark theme, and test the contrast between the two. This is the shared style, so check every page that uses it.
**5.17 3.19 is confirmed on astrid's phone:** "Data" is sliced by the top bar while scrolling. Fix in the shared page header.
**Left as is:** Today stays marked in Settings. It marks where the back link returns to, and marking nothing was tried and judged worse. The ringed initial shows you're in Settings.

## From astrid's Projects screenshot (Dec 23, evening; a build before 13). For build 14
**5.18 The count and the bar measure two different things. In code. Do this first in this group.** The row's "0 of 3" counts tasks; its bar is milestones reached (`ProjectProgress.fraction`). Neither says which. So "0 of 3" can sit over a half-full bar.
- One measure per project, and the count and the bar always show that same one, in words: "2 of 4 milestones" when it has milestones, otherwise "5 of 12 tasks". Put the words and the fraction in one place on `ProjectProgress`, so no screen can mix them.
- Every active project with something to count gets a bar, an empty track at zero. Now a row loses its bar at zero, so half the list has bars and half doesn't. Nothing to count: no bar and no count.
- The project's own page may show both, because it names both ("1 of 3 milestones · 4 of 9 tasks"); its bar and percent follow the first.
- Use the same words everywhere a project shows progress: Focus card, Calendar's projects, Weekly reset ("0 of 3" with no word), Ask ("is 0 of 3 done"), Search, nudges and the project widget. The last five use task counts today.
- Tests: milestones 2 of 4 with tasks 0 of 3 gives "2 of 4 milestones" and a half bar; no milestones gives tasks; zero shows an empty track; every caller's words and fraction agree.
**5.19 Why so many say "0 of". In code.** The Nebula import leaves "Done tasks" off ("Left out unless you want them"), but brings milestones with their done marks. So a project arrives with only its unfinished tasks, and can only say 0. The import has one "Done tasks" group, so switch that group on by default, all of it: its count on the review page then stays true. Replace "Left out unless you want them" for this group with "So your projects show what you've finished." A second import of the same file offers whatever isn't in Mira yet, on. Confirmed by the Nebula thread against the real backup: from the code it adds the missing ones to the right projects without doubles (that path has not been run). Needs a test that imports twice, the first time with the group off. The build thread lands this; nobody else edits it.
**5.20 Deadlines have no year. In code.** `DeadlineWords.line` and `spoken`, and Ask's project answer, never show it. Add the year whenever it isn't this year: "Aug 31, 2027".
**5.21 The coloured dots explain nothing. In code: they are area colours.** Put the area's name after its dot, on the line under the title: "● Money · Aug 31, 2027 · 2 of 4 milestones". No area, no dot. The line wraps; the title keeps the full width.
**5.22 The dashed ring before a date means "soft deadline" and nobody could know.** Drop the mark for soft ones. A must-do date already says so in words (3.7).
**5.23 The + hides the end of a row.** Every scrolling page gets enough room at the bottom to scroll its last row clear of the +. Check on the smallest iPhone.
The sliced "Projects" title is 5.17.

# Last batch, part 1 (Dec 23, late evening). For build 14
From astrid's list screenshot (build 13) and from using build 202612232157 on the iPhone simulator. "In code" = also read in 594f5ac. "Seen" = seen in the running app.

## Lists. Do these first: astrid hit them
**5.24 Tapping a line brings up "→ Anytime" and a bare ×. In code.** Take both off the line. Tapping a line only puts the cursor in its words. Press and hold: Tick, Move up, Move down, "Make it a task", Delete line. Swipe left: Delete, with Undo.
**5.25 "Send to Anytime" copies and doesn't say so. In code.** The line stays and a second thing appears elsewhere. "Make it a task" keeps the line and says "Task made, in Anytime", with Undo and Open.
**5.26 Return closes the keyboard. In code.** Return saves the line and opens an empty one right under it, with the cursor there. On the last line that is "Add a line". Return on an empty line finishes. This needs an insert-after-line command with Undo; ticks must stay with their own lines. No schema change.
**5.27 Emptying a line silently brings the old words back. In code.** Leaving a line empty deletes it, with Undo. Backspace in an empty line deletes it and moves to the end of the line above.
**5.28 No visible way to finish.** While the keyboard is up, a slim bar above it with "Done" on the right, in Mira's style (iPhone and iPad with the on-screen keyboard; not Mac). Dragging the page down also closes the keyboard. The line being written always stays clear of both.
**5.29 The bright blue tick key.** That is iOS's own key for "done" and its colour can't be themed. Use the plain return key in lists, and everywhere else return moves on or adds a line. Check the 10 places that use `.submitLabel(.done)`.
**5.30 The name is cut off. In code.** It wraps, up to three lines, while reading and while editing. Return in the name saves it and never adds a line break. The same for the title of any project, page, collection, note or person.
**5.31 "11 of 12 left". In code (`ListLeft.words`).** Count what's done, as projects do: "1 of 12 done". Nothing ticked: "12 lines". All ticked: "All done". The Collections row and VoiceOver say the same.
**5.32 The ••• is faint and its tap area is 30 points. In code.** 44 by 44, in the same ink as the search icon. Do it wherever ••• stands alone.
Tests: return in the middle of a ticked list keeps every tick on its own line; empty line deletes and Undo restores it with its tick; a 60-letter name shows whole at the smallest iPhone and at large text; no button appears on a line when it is tapped.

## Events and days
**5.33 An event with no day is thrown away. Seen. First of this group.** On "Here's what I found", choose Event: the row says "Anytime" and "12 PM to 1 PM". "Add to Mira" then files a task in Anytime. An event always has a day: no "Anytime" for events, and the day starts as the page's day.
**5.34 Invented 12 PM. Seen, in code (`refile`).** At 10:20 PM "File it" as an event filed "today at 12 PM". An event with no time said is All day, from Parse, Inbox and the line card. The + form keeps "next free half hour". The Add toast has 12 PM written into it; it must state the real time.
**5.35 Two "Time" rows** on one event in the review. Show one.
**5.36 + on a project. Seen.** It adds the task to today, while "add a task" on the same page gives no day. From a project: no day unless one is said, and the sheet shows "In <project>".
**5.37 Inbox. Seen.** The drawer's summary says "event · Today" while its date button says "Pick a date": show the real day. Keep "File it" and "Change"; put "Edit…" inside Change. On Filed, a line appears twice ("in Inbox", then filed) and both count: each thing once, only when filed. Drop the full ring, which means nothing.
**5.38 Untimed things have three names. Seen.** A day's untimed things: "No set time". "Anytime" only for things with no day.

## Adding things
**5.39 The + jumps up when a toast shows. Seen: I opened a task by mistake.** The + never moves. The toast sits above it.
**5.40 New event with no title: Add does nothing. Seen.** Every form: "Give it a name." and the cursor in the name. Every form opens with the cursor in its first empty field.
**5.41 New project. Seen.** Return in the name creates it at once, skipping First steps. Return moves to the next field; only Create creates. Put Links last.
**5.42 Adding steps to a project. Seen.** The keyboard closes after each. Keep the cursor there, as lists do. Once, on an empty project, the next words became a milestone (seen once, not repeated): check where the cursor goes when the first task turns the empty state into a list.
**5.43 Collections' + makes a list; a collection needs press and hold. Seen.** Tap offers "New collection" and "New list". A new list opens with the cursor in its first line.
**5.44 Empty pages** (Collections, People, Notes, Lists, Projects) say "No people yet." and stop. One line on what goes there, and its add button. Extends 5.12.

## Notebook
**5.45 The line card. Seen, in code (`MarkPopover`).** The date button shows "…" with plenty of room: give it its own row. "When" floats at mid height: top. "Undo" really means take it off your lists: "Leave as writing". "Not a task" goes (3.15).
**5.46 The page's ••• sheet. Seen.** "New pages use this paper" contradicts "Paper for this page": make it a switch, "Use for new pages too". "Pages" reads "Turn pages by: Scroll / Flip". Export as PDF needs a share icon, not a T. Remove "All pages and search", which repeats the back link. Deleting the only page is a dead end: delete it and leave a blank one, with Undo.
**5.47 Library › Notebook has two black buttons (pencil and +). Seen.** Keep the +. A page's row leads with its heading or first line, with the date under it. One search on the page.

## Calendar, Vision, Search
**5.48 "See your calendar events here too" fills the top of all four views. Seen.** One slim line with its two buttons beside it.
**5.49 Calendar words. Seen.** Day's heading "Blocks" becomes "Schedule", as on Today. The Week pill leaves out a part that is zero: "Anytime 5", not "Anytime 5 · Inbox 0". Both zero: "Anytime". Year opens on "Nothing coming up yet" while dated tasks exist: include them, and next year's.
**5.50 Projects. Seen.** The heading "Projects" repeats the tab: drop it. "Finish project" is as loud as the status on a new project: put it in ••• until every step is done. "add a task" is tiny and faint: use the normal add row.
**5.51 Anytime. Seen.** "My order" is already grouped by project, so it equals "By project": make it one flat list. Show one count, and the search field only past 8 things. Line the tick and arrow up with the title.
**5.52 Search. Seen.** Hide "0 people" and the like. A list returns only its matching lines. Call its section "Lists". Before typing, show what was opened last.

## Settings
**5.53 Notifications off. Seen.** The three switches look on but greyed, and the reason is at the bottom behind the tab bar. Put "Notifications are off for Mira" with "Turn on" at the top.
**5.54 Planner and Notifications times. Seen.** Each time button drops below its label, leaving a gap. Label and time share one line, at every size it fits.
**5.55 AI. Seen.** "Where Mira thinks" is one radio button, so there is nothing to choose: show it as a sentence. The handwritten line under Proactivity isn't marked as an example and mentions a place the person never wrote: put "For example" before it.
**5.56 Trash's card is titled "Trash" under a page titled "Trash". Seen.** Drop the inner one.

# Last batch, part 2 (Dec 23, late evening). For build 14
From Ask, dark mode and large text on the iPhone simulator, and an empty planner on the iPad simulator in portrait.

## Close out and Today
**5.57 Close out can't tick a task. Seen, in code (`CloseCard.openRow`).** At the end of the day the likeliest answer is "I did that, I forgot to tick it", and the card offers only Tomorrow and Delete. Put the square box before each name, and let the name open the task. "Still open from earlier" lists names in one cut-off sentence: show them as the same rows, three then "N more". The ticked names at the top can be tapped to untick.
**5.58 An empty day is told off. Seen.** With nothing planned it says "Everything's done. Rest well.", "0 of 0 done" and "Moves to tomorrow: Nothing left open". With no tasks and no habits for the day: no count, no "Moves to tomorrow", and the line under the name says "Nothing on your list today."
**5.59 iPad Today has a card called "Today" on a page called Today. Seen.** "To do", as on iPhone.
**5.60 Large text. Seen.** "Calendar" in the bottom bar shrinks while the other words don't: one size for all of them. The date line wraps because it ends in the time, which the status bar already shows: drop the time. "Thu ›" then sits level with the date, in the same size.

## Ask
**5.61 "add milk" is met with "Want me to add this?" Seen.** The person just asked for it. A plain request is done at once and answers "Added milk to today", with Undo. Ask first only for deletes, for changes to more than one thing, or when Mira isn't sure what was meant.
**5.62 It never says where. Seen.** "Done. Added" and a toast "Added"; What Mira did lists it as just "Added". Say what and where: "Added milk to today". Commands' "Added" gets the name and place too, so every screen that shows it improves.
**5.63 Two answers for one add, and the toast lies over the Ask box. Seen.** In Ask, the reply with its Undo is enough: no toast.
**5.64 "Undo" and "Take back" sit in one list and do the same. Seen, in code.** "Undo" everywhere. What Mira did also repeats its own title under the tab: drop the inner one. Put Undo on the line of the time, as it is, but keep each entry to two lines so more than six fit.
**5.65 WITHDRAWN (Dec 23): astrid already accepted Question 6.** Add, Siri and asking Mira put something with no day on today, unless it says "someday" or "anytime". The notebook puts it in Anytime. 5.61 and 5.62 then read "Added milk to Today".

## Areas and Settings
**5.66 Areas with none made shows one card, "No area". Seen.** That explains nothing. With no areas: one line on what an area is ("Parts of life, like home or money. Projects and tasks can belong to one.") and "Add an area". "No area" shows only once a real area exists.
**5.67 The round initial opens the last Settings page you were on. Seen: it opened Trash.** Always open the main Settings list.

## iPad
**5.68 The pen does nothing with a finger, and says nothing. Seen.** Without a Pencil the page looks broken. When a finger drags on the page with a pen tool, say once: "Write with Apple Pencil, or turn on finger writing", with the switch right there, and keep that switch in the page's ••• and Settings › Notebook. Off by default, so palms don't draw. Store it on the device, not in the synced planner.
**5.69 Two pencil icons in one toolbar. Seen.** The right one shows or hides Mira's notes and has no words. Take it out of the toolbar; "Show Mira's notes" is a switch in the page's ••• sheet.
**5.70 Calendar › Day in portrait has gaps beside both cards. Seen, in code (`DayPage`, `.padP`).** The side column is 300 wide inside an equal half. The schedule takes all the width the side column leaves; no gap in the middle or on the right.
**5.71 Vision › Projects shows a lone search button with no projects. Seen.** Show it past 8 projects, as 5.51.
**5.72 "Nothing planned. Write it on your page and I'll put it here." Seen.** Make it a button that opens the page, or drop the instruction. Pick the button.

Tests: a tick in Close out moves the task to done and changes the count; "add milk" makes one Anytime task with one Undo and no toast; an empty day shows no "0 of 0"; Settings opens on its list; portrait Day leaves no gap wider than the spacing.

# Last batch, part 3 (Dec 23, late evening). For build 14. iPad first; the Mac app follows
From the full demo planner on the iPad simulator, in portrait. On its side: not tried by hand, the simulator doesn't turn.

**5.73 Calendar › Day on today hides the tasks with no set time. Seen, in code (`DayPage.side`).** The card says "6 to do" and shows two. `beside(lines)` is only used for past and coming days. On today too, the side column lists what has no set time, with boxes, above Habits. "Open Today" and "Plan tomorrow" become one line of links under it. Same on Mac and iPad on its side. Test: every task counted in the heading is somewhere on the page.
**5.74 Inbox in portrait puts what's done above what's waiting. Seen, in code ("padP: Filed today in two columns, then what's waiting").** The seven things that need an answer start below two cards of finished ones. Waiting comes first, always. Under it, one "Filed" list that joins "Filed today" and "Mira did": what, where, Undo. Now the same line is in both. No ring (5.37). In 14: the order, and no line in both lists. In 15: the joined list with Undo on every row.
**5.75 "Earlier" has a tick, but not everything in it is done. Seen.** "✓ Earlier · morning routine · team standup · lunch", while lunch is still open on the list below. No tick on that line. An unfinished task in it is named first, with its box: "Earlier · ☐ lunch · 2 more". Same on Today.
**5.76 Week: untimed tasks have no box, timed ones do. Seen.** Box on both, and it ticks. "No time" becomes "No set time" (5.38).
**5.77 Month habits show the same thing twice, a thin bar and a row of days. Seen.** Keep the days, drop the bar. The words already give the count.
**5.78 Calendar calls the notebook three things. Seen.** The view is "Pages", the card is "Written", its link is "Journal". Use "Pages" for all three.
**5.79 Next step on a project ends in "· find a venue", a dot with nothing before it. Seen.** "In find a venue", or nothing when there's no milestone.
**5.80 Lists sit under every collection card. Seen.** On iPhone that's a long way down for the thing used most. Lists first, as compact rows, five and then "N more"; collections under them.
**5.81 The + covers the end of rows on Today too. Seen: "1 of 3 this week" is under it.** 5.23 gives room at the bottom; also keep the words at the right edge of a row clear of the + on iPad, where there is width to spare.

## Mac app (1440 by 900, demo planner)
**5.82 CHECK FIRST: Cancel in the new event form may not respond.** I pressed Cancel four times by background control: twice the "No alert" dropdown underneath it opened instead, twice nothing happened. Escape couldn't be sent. It may only be the way background control finds its target, but the buttons sit over a scrolling form (`EventForm`, `.safeAreaInset`), and no Mac test presses them. Add a Mac UI test with a real click: Cancel closes, Add adds, Escape closes, also after scrolling. If it fails, put the buttons under the scrolling part instead of over it, in every form built that way.
**5.83 Vision, Library and Inbox stop at 1,180 points and leave an empty strip on the right. Seen, in code (`maxWidth: 1180`).** Today and Calendar use the whole width. All pages use the same width and the same edges.
**5.84 Search, Inbox and the + move sideways from page to page. Seen.** The + changes width with its words ("New page", "New project", "Add anything"). Give it one fixed width, so nothing beside it moves.
**5.85 The + on the Notebook says "Add anything". Seen.** "New page". Inbox keeps "Add anything".
**5.86 Settings is only in the Go menu. Seen.** Mac apps have it in the menu named after the app, "Settings…" with Command-comma. Move it there.
**5.87 The Notebook's keyboard button does nothing useful on a Mac. Seen.** The page already says "Type a line onto the page…". Remove it on Mac.
**5.88 A search field above eight fixed alert times. Seen.** Dropdowns show search only when the list can grow past 8. All devices.
**5.89 Plan my day's "Do these first" has no boxes. Seen.** They're tasks: give them the square box, and let the name open the task. It also lists lunch, whose time has passed, second: past times go last or not at all.
**5.90 Forms on Mac keep Cancel and the main button at the bottom right,** as Mac windows do. Same footer bar as 5.10.

## Mac app, last look (Dec 23, night). Part 3 is final with these
**5.91 Cards that open nothing for VoiceOver and Voice Control on a Mac. Seen, in code. Do this one first.** Project cards and rows, area cards, habit cards and search results are Buttons with `.accessibilityElement(children: .ignore)` and `.accessibilityAddTraits(.isButton)` but no action, so an accessibility press does nothing. A real press works on projects and areas (tried both). Drop `children: .ignore` and keep the label (a Button is already one element), or add `.accessibilityAction { open() }`. Fix every place the pair is used on something that opens. Test: a press through accessibility opens a project, an area, a habit and a search result; a check fails the build on that pair with no action.
**5.92 CHECK with a real click: a task in quick search (Command-K) may not open.** Presses inside sheets don't get through by background control, so I couldn't prove it. In code the task opens as a sheet over the search sheet (`SearchView.editing`). Wanted: search closes, then the task opens over the page. Every kind of result opens, once each, in the Mac test.
**5.93 The ••• on a project is an empty grey box on the Mac. Seen.** "Active" beside it is a grey system button too. These `Menu`s have no style: VisionView (status and •••), ArchivedFold, HabitsAndAnytime (habit •••), CollectionsAndPeople (two). Use `.menuStyle(.button).buttonStyle(.plain)` as the others do, through one shared Mira menu, so none can be missed. Check that the picture shows.
**5.94 Pressing Steps, Sleep or Mindful opens the list of all trackers. Seen, in code (`ui.library = true`).** Pressing a thing opens that thing (2.3): a tracker you log opens its amount for the day, one filled by Health opens its own settings, a book or show opens its page in Collections. The body of the Reading card did nothing. Same on every device.
**5.95 Eight orange "Delete tracker" links in a row in the Trackers list. Seen.** Move Delete into each tracker's own edit sheet and its long-press menu. The list keeps order and edit.
**5.96 Times in Settings on a Mac sit in wide grey bars, each starting at a different place. Seen.** `MiraTimePicker` ignores `.compact` on the Mac. Compact there is a small field at the right edge, as the switches are.
**5.97 Search results show a square that isn't a tick box. Seen.** It must tick, or not look like a box. Pick: it ticks, with Undo, and the name opens. Same on every device.
**5.98 Small ones. Seen.** "sleep score" runs past its ring on Today: put it under the number or drop it. "0 of 3 done" on a milestone is too pale to read. Your name in Settings › Account has a box inside a box on the Mac. Card shadows in Settings are cut off in a straight line at both sides.

Before 14 goes up: 5.82 and 5.92 pass with real clicks, then I retry the changed pages on the candidate build by hand.

## Added Dec 23, 11:30 PM PT, after astrid asked about cut-off words
**5.99 Words you wrote are never cut off where they could wrap. In code.** 5.30 covers names at the top of a page. The same rule for rows: in any list, card or sheet, a title, a line or a name wraps, up to three lines, and the quiet line under it up to two. One line with "…" is allowed only where the space is a fixed slot on a time grid: a block in Day or Week, a cell in Month or Year, a chip in the all-day strip. There, pressing it shows the whole thing.
Where one line is set now (line numbers from 594f5ac; leave the one-line half of a `ViewThatFits`):
- Today: TodayCards 171, 802, 969; tracker names and titles in TrackerQuickActions 36, TrackerTiles 213, TrackerFlow 781 and 958; picking a book or show, TrackerBuilder 532 and 577.
- Calendar: CalendarPages 482, 528, 609, 1561, 1635, 1675, 1787, 2157; CalendarKit 174; WeeklyReset 239.
- Inbox: InboxView 787. Move to: MoveToSheet 43. Dropdown's chosen value, Dropdown 161: two lines.
- Library: LibraryView 674, CollectionsAndPeople 302 and 1040, CollectionSheets 452 and 471.
- Search and Ask: SearchView 270, 272, 274, 450; AskView 612 and 614. Welcome: OnboardingView 909.
Test: a planner with one long title of each sort (about 80 characters), on the smallest iPhone at default and largest text; no title outside a time grid is cut. Add it to the release checks, so a new `lineLimit(1)` on someone's own words fails.

## Build 14 candidate, hand check (202612250113, Dec 24 evening ET)

Used by hand on iPhone 17 Pro Max and iPad Pro 13 (portrait), sample planner. Not cleared. "Blocks" means no upload until fixed.

- A. View switch says "Blocks"; should say "Schedule".
- B. Notifications, not asked yet: needs the "Notifications are off for Mira" / "Turn on" line at the top.
- C. Project page: the area dot is the accent colour, not the area's.
- D. Lists show a "T" tile; use a list picture.
- E. Settings, Data: Sample day switch sits beside its words, not at the row's end.
- F. Calendar Day habits, iPad and iPhone: "walk 15k steps" touches its circles.
- G. Largest text, iPad: margin notes overlap; the Calendar date is cut.
- H. iPad: the Page / Day switch should not light Day away from Today.
- I. Blocks. White launch screen for 2 to 4 seconds; use a paper-coloured one.
- J. Blocks. A long list line is cut with "…" (one-line text fields). Wrap every field that holds the person's own words: list lines, task and event titles, steps. The guard must cover text fields.
- K. Deleting a list line above the open empty line moves the empty line. Tie it to the line's id; tapping elsewhere closes it.
- L. Toast says "Line removed" where the action says Delete: "Line deleted".
- M. "Add to Collections" puts Cancel between the two choices.
- N. Plan my day: boxes sit above their words.
- O. A swiped row slides past its card's edge.
- P. Blocks. Move to (from Today): the date button shows only "…", and the content is centred. Left align, full width.
- Q. Blocks. Vision, Anytime: a swipe also opens the task. A swipe cancels the press.
- R. Blocks. Task card "Tomorrow" is the day after the task's day. It must be the real tomorrow; offer "Today" for a task on another day; never offer the day it is on.
- S. Blocks. Note page: the topic menu is cut to "Thi…". The topic under the title becomes the menu.
- T. Pressing the tab you are on goes to its first page, or to the top.
- U. Search: hide the bottom tabs only when an on-screen keyboard takes space; don't refocus the field after closing a result.
- V. "Pick a day" opens Move to with the calendar open.
- W. Anytime swipe: Today and Delete only.
- X. Project page: ••• at the end of the title's line.
- Y. Search: open tasks before done ones.
- Z. Vision, Habits: the first switch reads "All", since it shows routines too.
- AA. Note editor: the note's words come right under the title.
- AB. Same as F, on iPhone.
- AC. Month grid: a long event name takes a second line when the cell has room.

---

# Mac hand check of build 14 (d494c09 demo copy, Dec 25, ~2 AM Eastern)

**Mac cleared for build 14.** Tried by hand on the sample planner: Anytime (tick, Undo toast, Pick a day, Move), lists (tick, a very long line wraps, Return adds), New event with a long title, Edit event, Inbox, Search, a note, Calendar Day/Week/Month, Ask Mira, Projects, Habits, Settings and Esc back. Not tried: right-click menus, dragging.

Scope of 14 is frozen: only a crash, lost or wrong data, something unreachable, or a bug astrid reported that is still there can hold it.

For build 15 (none of these hold 14):

- 15.1 Schedule (Today): a title too long for its hour spills under the next event, and hides its own time. Cut the title to the lines that fit and keep the time.
- 15.2 Schedule (Today): the project name beside the time is squeezed to "Mir…". Give it its own line or leave it out when it doesn't fit.
- 15.3 A habit marked "Apple Health" never reads Apple Health: only its hand-kept log counts, so the sample "walk 15k steps" says 15,000 to go while the Steps tracker says 9,240. Nothing in the app makes such a habit; only the sample and a Mira file import can. Read the same Health value the tracker uses.

### Build 14 recheck at faa3469 (Dec 25): cleared by hand
Return and Done in lists, and Return on a task's steps, work with the on-screen keys. Still to confirm by the build thread: launch and task card speed in the Release build.

- **15.4 Next step hides behind the keyboard.** In the task form, after Return adds a step, the new empty step sits partly under the keyboard. Scroll it clear, as list lines do.
