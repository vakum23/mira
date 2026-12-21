# The Mira file (format version 1)

A Mira file is one JSON file that holds your plans in Mira's own words. You can write it by
hand or with a Claude chat. Mira reads it in Settings > Data > Import a Mira file. You see the
same review screen as the Nebula import before anything is added, and you can undo right after.
Mira's Export writes this same format, so a file you export can be imported back.

## Rules

- The top level is `{"mira": 1, ...}`, followed by the sections below. Every section is optional.
- **Dates** use ISO 8601. A plain date is `"2027-03-01"`. A time of day is `"19:30"`, written
  next to a date. Times are local to the phone.
- **ids are optional.** Things link by name. A project's `"area": "Health"` means the area
  called Health. Give an `id` only when two things share a name, and then link by that id.
- **Names match what you already have.** An area, project, habit or person with the same name
  (ignoring case) is the same thing, so importing twice adds nothing new.
- **Repeats** are an object:
  - `{"every": 1, "unit": "day"}` repeats daily.
  - `{"every": 1, "unit": "week", "days": ["sat", "sun"]}` repeats on those weekdays.
  - `{"every": 2, "unit": "week", "days": ["mon"]}` repeats every other Monday.
  - `{"every": 1, "unit": "month"}` repeats monthly on the start date's day of the month.
  - `{"every": 1, "unit": "year"}` repeats yearly.
  - `"weekdays"` repeats Monday to Friday.
  - Optional `"until": "2027-12-31"`.
  - Day names are `mon tue wed thu fri sat sun`.
- **Emoji** at the start of a title are kept as written.
- Unknown keys are ignored, and the review lists each one so nothing disappears silently.

## Sections

| Section | Fields (required in **bold**) | Lands in |
|---|---|---|
| `areas` | **name**, vision\* | Vision › Areas |
| `projects` | **title**, area, why, doneMeans, deadline (date), deadlineKind (`soft`/`hard`), status (`active`/`paused`/`someday`/`done`), focus (true/false), links (list of URLs), milestones | Vision › Projects |
| `projects[].milestones` | **title**, date, done | the project's milestones |
| `tasks` | **title**, date, time, duration (minutes), repeat, project, milestone, area, people (names), notes, done | Today / Calendar on its date; Anytime if it has no date |
| `events` | **title**, **date**, time, end (time), allDay, repeat, area, people, notes | Calendar |
| `habits` | **title**, rhythm, start (date), routine | Vision › Habits |
| `routines` | **title**, time, habits (names, in order) | Habits › Routines |
| `people` | **name**, role, about, birthday (`"03-14"` or a full date), checkInEvery (days)\* | Library › People |
| `lists` | **title**, items (strings, or `{"title", "done", "link", "note"}`) | Library › Lists |
| `collections` | **title**, type (`books`/`films`/`shows`/`games`/`places`/`things`), tags, items (`{"title", "creator", "tags"}`) | Library › Collections |
| `trackers` | **name**, kind (`check`/`number`/`thing`), unit, goal, target (date, countdowns only), show (`today`/`library`) | Today › Trackers |
| `inbox` | strings | Inbox, read like handwriting |

\* `areas[].vision` and `people[].checkInEvery` are planned fields (the north star and check-in rhythm) and arrive in build 9. Until then they're kept as text: the vision goes in the area's first note, and the check-in goes in the person's About.

**Habit rhythm** is one of:
- `"daily"`
- `{"days": ["mon", "wed", "fri"]}`
- `{"timesPerWeek": 3}`
- `{"amountPerDay": 8, "unit": "glasses"}`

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

- **Build 8 (must-have):** the "Import a Mira file" screen and an Export that writes this format, so a backup can be restored. Exporting and importing back gives the same things.
- Areas' `vision` and people's `checkInEvery` are kept as text until build 9 adds proper fields for them.
