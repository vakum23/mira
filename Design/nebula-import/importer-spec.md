# Import from Nebula: build spec

Approved look: https://claude.ai/artifact/GbtQhrWngYWghP1gR4mb7b (clickable, iPhone / iPad / Mac). astrid's goal: **as little sorting by hand as possible**. File everything straight into its place. Inbox gets only things Mira has no home for.

Placement (astrid, Dec 19): Settings › Data › "Import from Nebula", beside Export and "Import a list". Not in onboarding, and no other apps' importers. The onboarding "coming from" question is being removed.

## Flow
1. **Data**: "Import from Nebula" row and a "Choose file" button (.json). Nothing changes until Import.
2. **Reading**: a progress bar while the file is decoded.
3. **Review**: one row per group with its count and a switch (on by default): Areas, Goals as projects (+ milestones), Open tasks, Events, Habits, Routines, People, Lists, Collections, Trackers, Notes. Off by default, under "Left out unless you want them": Done tasks (history) and Old chats. Shows the Inbox leftovers by name. The button reads "Import N things" and is disabled at 0. iPad and Mac: two-column grid, its columns as even as they can be (Events counts as two rows when past events have their own switch), with the extras beside the button.
4. **Importing**: a progress bar, "x of N filed".
5. **All in.**: a summary row per group showing where it landed, Inbox count, "Sort the N in Inbox", and **one Undo for the whole import** (goes through Commands, returns an `Undo`).
6. Importing the same backup twice makes no doubles: store the Nebula `id` on each record, or keep a map, and skip what's already in.

## File format (Nebula's Settings backup, `version: 1`)
The top level holds a simple summary (areas, goals, tasks, events, habits, routines, people, vaults, notes). **Use `nebulaBackup`**, the full store. All times are **Unix seconds**. The ids are UUID strings, and the links use them.

| Nebula (`nebulaBackup.*`) | Fields that matter | Mira |
|---|---|---|
| areas | name (emoji in name), northStar, colorHex, order | Area (vision = northStar) |
| goals | title, area, targetDate, status, notes, order, pinned | Project in that area (deadline = targetDate) |
| milestones | goal, title, isDone, order, notes | Milestone on the project |
| tasks | title, area, goal, milestone, scheduledAt, durationMinutes, recurrenceRule, isDone, completedDates, excludedDates, notes, priority | Task filed (not Inbox): goal → project, else area, else its day / Anytime |
| events | title, startDate, endDate, isAllDay, recurrenceRule, excludedDates, notes, type (`event` / `important_date`) | Event; birthdays (`yearly`) repeat |
| habits | title, recurrenceRule, completedDates, notes | Habit + HabitLog per completed day |
| routines + routineSteps | routine.title, area, recurrenceRule; step.habit → habit id, order, completedDates | Routine with steps (steps link to habits) |
| people | name, relationship, checkInCadenceDays, lastContactDate, notes | Person with check-in rhythm |
| lists + listItems | list.title, area; item.title, isDone, order, noteText, linkURL | MasterList (or a collection if it's things like films or books) |
| cards + cardEntries | card.name, kindRaw (thing / check / number / words), sourceRaw (books, games, shows, health, faces, until, since, line, spotify), presetKey, configJSON; entries: date, title, subtitle, number, note, typeRaw | Tracker + logs; merge cards with the same name (two "Reading") |
| books | title, author, coverURL, statusRaw | Items in the Reading collection |
| notes | title, bodyRTF, drawingData (PencilKit, base64), templateType, journalDay | Handwritten → Notebook page; typed → Library note |
| conversations / messages / memories | | Skip by default (the "Old chats" switch) |
| preferences | weekStartDay, wakeTime, windDownTime, quietFrom/To, preferredName | Optional: offer to copy only if a matching Mira setting exists |

**recurrenceRule strings**: `""` none, `daily`, `weekly`, `monthly`, `yearly`, `monthdays:1,15`, `custom:<every>:<unit>:<weekdayMask>`. The unit is `week` or `month`. The mask is Mon=1, Tue=2, Wed=4, Thu=8, Fri=16, Sat=32, Sun=64 (checked: 74 = Tue+Thu+Sun, 127 = every day; `custom:3:month:0` = every 3 months).

## Counts in astrid's backup (for the test fixture and the mock)
8 areas · 21 goals · 74 milestones · 707 tasks (536 open: 488 under a goal, 10 area only, 38 neither; 171 done) · 40 events (23 ahead or repeating) · 47 habits (303 done days) · 15 routines / 60 steps · 32 people · 7 lists / 109 items · 10 cards / 30 entries (→ 8 trackers) · 4 books · 12 notes (6 with drawings) · 41 chats.
Expected Inbox: 2 (Listening: Spotify card; Days since: no Mira match yet).

## Privacy
astrid's backup is personal and **must not go in the repo**. Build a small made-up fixture with the same shape for tests. The real file lives only in this thread's container.
