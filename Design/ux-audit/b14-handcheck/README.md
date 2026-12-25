# Build 14 hand check (release gate item 7)

Dec 24 to 25. Every page build 14 changed, opened in the demo world (`-MiraPreviewWorld YES
-MiraStillMotion YES`) on the iPhone 17 Pro Max and iPad Pro 13 (portrait) simulators, at the usual
text size, plus Today and Calendar › Day at the largest accessibility size. The screenshots here
were taken on the build being archived, with the three fixes below in it.

The Mac app's check follows the Mac click tests, which wait for astrid to be away from the Mac.

## What I found and fixed (commit 9537a77, with UI tests)

1. **Settings › Planner and Notifications: each time sat on the line under its label, leaving a
   gap (5.54, not done).** It happened on both devices. The row that measures whether things fit
   on one line put Apple's time button underneath every time. Times now sit on their label's line,
   and a long label wraps beside the time. Test: `SettingsTimeRowTests` (iPhone and iPad).
   Shots: `*/22-settings-notifications.jpg`, `*/23-settings-planner.jpg`.
2. **iPad in portrait with the keyboard up (Search): a squeezed rail of place names down the left,
   cut to "Calen", "Visio", "Libra".** The keyboard made the window shorter than it was wide, so
   the app took it for landscape. The keyboard's height is now added back before deciding.
   Test: `PadKeyboardPortraitTests`. Shot: `ipad/19-search.jpg`.
3. **Today at the largest text on an iPhone: "‹ Wed  Fri ›" beside the date squeezed it to a word
   a line ("THURSDAY", "·", "DECEMBER", "17").** The links stay on the date's line where they fit,
   and go under the date where they don't. Test: `TodayDateLineTests` (both sizes, both devices).
   Shot: `iphone/26-today-largest-text.jpg`.

## Pages checked (iphone/ and ipad/, same names)

| # | Page | What I checked on it |
|---|---|---|
| 01 | Today | Day links level with the date (5.60), no "Today" card on iPad (5.59), the + clear of rows (5.81) |
| 02 | Calendar › Day, Schedule | "Schedule" heading (5.49), untimed tasks shown (5.73) |
| 03 | Calendar › Day, Agenda | "No set time" (5.38) |
| 04 | Calendar › Week, list | Boxes on untimed tasks (5.76) |
| 05 | Calendar › Month, Habits | Days only, no thin bar (5.77) |
| 06 | Calendar › Day, Pages | "Pages" name (5.78) |
| 07 | Ask | Words, What Mira did with "Undo" (5.64) |
| 08 | Vision › Projects | No repeated heading (5.50), no lone search (5.71) |
| 09 | Vision › Habits | Finished habits look finished (5.5) |
| 10 | Vision › Anytime | One flat list, one count (5.51) |
| 11 | Vision › Areas | "No area" only next to real areas (5.66) |
| 12 | A project (social club) | Next step words (5.79), deadline with year (5.20), area name by its dot (5.21) |
| 13 | Library › Collections | Lists first (5.80) |
| 14 | Library › Notes | Fits, nothing cut |
| 15 | Library › People | Fits, nothing cut |
| 16 | Library › Notebook | One + (5.47) |
| 17 | Notebook page | Toolbar (5.69) |
| 18 | Inbox | Waiting above done in portrait (5.74) |
| 19 | Search | No "0 people" (5.52); iPad portrait with the keyboard (fix 2) |
| 20 | Settings | The initial opens the list (5.67) |
| 21 | Settings › Data | Three cards in order (5.13 to 5.16) |
| 22 | Settings › Notifications | Times on their line (fix 1). The demo world has notifications allowed, so 5.53's "off" state isn't shown |
| 23 | Settings › Planner | Times on their line (fix 1) |
| 24 | Settings › AI | "Where Mira thinks" as a sentence (5.55) |
| 25 | Settings › Trash | No inner "Trash" card (5.56) |
| 26 | Today, largest text | Date line (5.60 and fix 3); bar words one size (5.60) |
| 27 | Calendar › Day, largest text | Fits, the + clear |

## Left as they are, for the reviewer to judge

- iPad Today at the largest text: Mira's handwritten notes in the schedule margin ("petco is on
  your walk", "3 venues already saved") run into each other. They're hard to read at that size,
  but nothing is lost or hidden.
- Calendar › Day at the largest text on the iPad cuts the heading to "Thursday, Dece…" between its
  two day links. The date shows in full on the page itself.
