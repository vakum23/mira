# The Mira file (format version 1)

A Mira file is one JSON file that holds your plans in Mira's own words. You can write it by
hand or with a Claude chat. Mira reads it in Settings › Data › Import a Mira file. You see the
same review screen as the Nebula import before anything is added, and one Undo takes it all
back. Settings › Data › Back up Mira writes this same format ("Mira backup 2026-12-21.json"),
so a backup can be imported back and gives the same things, ids included.

## Rules

- The top level is `{"mira": 1, ...}`, followed by the sections below. Every section is optional,
  and so is every field not in **bold**. `{"mira": 1}` alone is a Mira file with nothing in it.
- A file with `"mira"` higher than 1 is from a newer Mira: it isn't read, and Mira says so.
- **Dates** use ISO 8601. A plain date is `"2027-03-01"`. A time of day is `"19:30"` (or
  `"7:30 pm"`), written next to a date. A date and time together also read:
  `"2027-01-06 07:00"`. Times are local to the phone. Moments Mira writes (`created`,
  `doneAt`, `exported`…) are UTC: `"2026-12-21T09:40:12.25Z"`.
- **ids are optional.** Things link by name. A project's `"area": "Health"` means the area
  called Health. Give an `id` only when two things share a name, and then link by that id. Any
  short word works as an id (`"sam-2"`); Mira turns it into the same id every time. A link
  finds, in order: an id in the file, an id in Mira, a name in the file, a name in Mira, then a
  name without its leading emoji (`"Health"` finds `"🏃 Health"`) when only one fits.
- **A link that matches nothing** is shown in the review, and the thing still comes in without it.
- **Names match what you already have.** By id first, then by name ignoring case. Each thing
  already in Mira matches one thing in the file. Tasks, events and notes match on title + date +
  project; Inbox lines on their words. Importing twice adds nothing new.
- **Importing only adds.** Something already in Mira is never changed. A project, list,
  collection, habit or tracker you already have only gets the milestones, lines, things and
  logged days it lacks (a day you already logged keeps your log). Something in Trash with the same
  id comes back out of Trash.
- **Repeats** are an object:
  - `{"every": 1, "unit": "day"}` repeats daily.
  - `{"every": 1, "unit": "week", "days": ["sat", "sun"]}` repeats on those weekdays.
  - `{"every": 2, "unit": "week", "days": ["mon"]}` repeats every other Monday.
  - `{"every": 1, "unit": "month"}` repeats monthly on the start date's day of the month.
  - `{"every": 1, "unit": "year"}` repeats yearly.
  - `"weekdays"` repeats Monday to Friday. `"daily"`, `"weekly"`, `"monthly"` and `"yearly"` also read.
  - Optional `"until": "2027-12-31"`.
  - Day names are `mon tue wed thu fri sat sun` (full names read too).
  - A repeating task with no date starts on the first day it lands on, from the day it's imported.
- **Emoji** at the start of a title are kept as written.
- **Forgiving reading.** One thing Mira can't read (a bad date, a repeat it doesn't know, a
  missing title) is left out and listed in the review with the reason; the rest comes in.
  Unknown keys are left out too, and the review lists each one with where it was, so nothing
  disappears silently. A file that isn't JSON, isn't a Mira file, is a Nebula backup, or is an
  old Mira summary gets one plain sentence instead.

## Sections

| Section | Fields (required in **bold**) | Lands in |
|---|---|---|
| `areas` | **name**, vision\* | Vision › Areas |
| `projects` | **title**, area, why, doneMeans, deadline (date), deadlineKind (`soft`/`hard`), status (`active`/`paused`/`someday`/`done`), focus (true/false), links (list of URLs), milestones | Vision › Projects |
| `projects[].milestones` | **title**, date, done | the project's milestones |
| `tasks` | **title**, date, time, duration (minutes), repeat, project, milestone, area, people (names), notes, done, subtasks (strings, or `{"title", "done"}`) | Today / Calendar on its date; Anytime if it has no date |
| `events` | **title**, **date**, time, end (time), allDay, repeat, area, people, notes | Calendar |
| `notes` | **title** (or `text`, whose first line names it), text, topic, pinned, area, project, people | Library › Notes |
| `habits` | **title**, rhythm, start (date), routine, paused, log (dates, or `{"date", "value"}`) | Vision › Habits |
| `routines` | **title**, time, habits (names, in order), steps (strings, or `{"title", "habit"}`) | Habits › Routines |
| `people` | **name**, role, about, birthday (`"03-14"` or a full date), checkInEvery (days)\* | Library › People |
| `lists` | **title**, items (strings, or `{"title", "done", "link", "note"}`; a line with `"done": true` comes in ticked, a string unticked) | Library › Collections › Lists |
| `collections` | **title**, type (`books`/`films`/`shows`/`games`/`places`/`things`), tags, startTag, finishTag, items (strings, or `{"title", "creator", "tags", "note", "rating", "started", "finished"}`) | Library › Collections |
| `trackers` | **name**, kind (`check`/`number`/`thing`), unit, goal, target (date, countdowns only), item (a collection thing, for `thing`), show (`today`/`library`), log (`{"date", "value", "label", "note"}`) | Today › Trackers |
| `inbox` | strings, or tasks written in full | Inbox, read like handwriting |
| `pages` | **date**, text, paper, drawing (base64), lines | Notebook |
| `days` | **date**, intention, closeNote | Today's start and Close out |
| `calendars` | **calendar** (this device's calendar id), name, account, shown | Settings › Calendars |
| `learned` | **words**, example, becomes (`task`/`event`/`note`), project, topic, uses | How Mira files your Inbox |
| `miraDid` | what, why, at, kind, target | Mira's own history, for Undo |

\* `areas[].vision` and `people[].checkInEvery` are planned fields (the north star and check-in rhythm) and arrive in build 9. Until then they're kept as text: the vision becomes a note in that area titled "<area> vision" (once: not if a note in the area already says the same), and the check-in is added to the person's About as "Check in every N days." (not if About already mentions a check-in). A backup doesn't write them again, so they never double up.

`pages`, `days`, `calendars`, `learned` and `miraDid` are written by Back up Mira; you rarely
write them by hand. `show: "library"` lands on Today, where Mira shows every tracker for now.

**Habit rhythm** is one of:
- `"daily"`
- `{"days": ["mon", "wed", "fri"]}`
- `{"timesPerWeek": 3}`
- `{"amountPerDay": 8, "unit": "glasses"}`
- `{"unit": "minutes"}` alone is daily, counted in minutes.

## What a backup adds

A file with `"exported"` at the top was written by Back up Mira. In it, everything carries its
`id`, and a thing with an id is taken exactly as written: a missing field means empty or none,
not "the usual" (no date stays no date, no start stays no start). A backup also writes, where
they're set:

- On everything: `id`, `order`, `created`, `updated`, `nebula` (the Nebula id it came from).
- `areas`: archived. `projects`: finished. `milestones`: id, order.
- `tasks`, `events`, `notes`, `inbox`: kind, anytime, doneAt, letGo, topic, pinned, suggestion,
  calendarEvent (the device event it mirrors), and `history`: one per changed day of a repeat
  (`{"date", "done", "doneAt", "letGo", "skipped", "title", "time", "duration", "movedTo"}`).
- `habits`: archived, paused, source (`manual`/`health`), healthType, and `log` with values
  other than 1.
- `routines`: steps with their ids and habits.
- `people`: contact (the Contacts card it's linked to).
- `collections`: style, source (its catalogue). Things: year, link, type, length, minutes,
  cover, catalogueID, photo (base64).
- `trackers`: preset (`mood`, `water`, `steps`, `sleep`, `mindful`, `reading`, `watching`,
  `countdown`, `custom`), style, readsHealth, settings (everything the tracker's sheet sets),
  and each log's id.
- `pages`: parsed, and each line's text, bounds, confidence, mark and `became` (the task it
  turned into).
- `days`: started, closed, startDismissed, stepsDone, hiddenCards.

**Left out of a backup, on purpose:**

- Anything in Trash, and links to things in Trash.
- Settings that belong to the device (Preferences, nudges, what's shown where): they stay on
  this phone.
- API keys, tokens and anything in the Keychain or in shared settings: never written.
- A collection's old `statuses` and a thing's old `status`: older builds turned them into tags,
  which are written.
- A calendar's old `isHidden`: it's the opposite of `shown`, which is written.

A calendar you already have keeps its own shown or hidden choice when a backup comes in.

## Full example

```json
{
  "mira": 1,
  "areas": [
    { "name": "🏃 Health", "vision": "Strong, rested, and running for fun" },
    { "name": "💼 Career" }
  ],
  "projects": [
    {
      "title": "Run a half marathon",
      "area": "🏃 Health",
      "why": "Prove to myself I can train for something long",
      "doneMeans": "I cross the finish line of the June race",
      "deadline": "2027-06-30", "deadlineKind": "hard",
      "status": "active", "focus": true,
      "links": ["https://example.com/training-plan"],
      "milestones": [
        { "title": "Run a 10k", "date": "2027-03-01" },
        { "title": "Run 18k", "date": "2027-05-15" }
      ]
    },
    { "title": "Update my portfolio", "area": "💼 Career", "status": "someday" }
  ],
  "tasks": [
    { "title": "Buy running shoes", "date": "2027-01-04", "project": "Run a half marathon", "milestone": "Run a 10k" },
    { "title": "Long run", "date": "2027-01-09", "time": "08:00", "duration": 90,
      "repeat": { "every": 1, "unit": "week", "days": ["sat"] }, "project": "Run a half marathon" },
    { "title": "Rewrite my CV", "area": "💼 Career" },
    { "title": "Call Sam about the trip", "date": "2027-01-06", "people": ["Sam"] }
  ],
  "events": [
    { "title": "Dinner with Sam", "date": "2027-01-08", "time": "19:00", "end": "21:00", "people": ["Sam"] },
    { "title": "Race day", "date": "2027-06-30", "allDay": true, "area": "🏃 Health" }
  ],
  "habits": [
    { "title": "Stretch", "rhythm": "daily", "start": "2027-01-01" },
    { "title": "Strength training", "rhythm": { "days": ["tue", "thu"] } },
    { "title": "Drink water", "rhythm": { "amountPerDay": 8, "unit": "glasses" } }
  ],
  "routines": [
    { "title": "Morning", "time": "07:00", "habits": ["Stretch", "Drink water"] }
  ],
  "people": [
    { "name": "Sam", "role": "friend", "checkInEvery": 14, "birthday": "03-14" }
  ],
  "lists": [
    { "title": "Packing list", "items": ["Charger", "Passport", { "title": "Running shoes", "done": true }] }
  ],
  "collections": [
    { "title": "Books for 2027", "type": "books", "tags": ["want", "reading"],
      "items": [ { "title": "Atomic Habits", "creator": "James Clear", "tags": ["want"] } ] }
  ],
  "trackers": [
    { "name": "Weight", "kind": "number", "unit": "lbs", "goal": 150, "show": "today" },
    { "name": "Race countdown", "kind": "number", "target": "2027-06-30", "show": "today" }
  ],
  "inbox": ["look into a running club", "plan a spring trip"]
}
```

## Status

- **Build 8:** Settings › Data has Import a Mira file and Back up Mira, which writes this format. Backing up, deleting everything and importing the backup gives the same file back, ids included (tested on the demo and big worlds).
- Areas' `vision` and people's `checkInEvery` are kept as text until build 9 adds proper fields for them.
