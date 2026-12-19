# QA log

astrid, Dec 19: "QA everything and try every use case and make sure things work; if they don't, fix
them; if you've already done this, let me know and don't do them again."

One line per use case: what was tried, on which screen size, the result, and the fix commit. A
use case listed here is done: don't run it again unless its code changes.

## Today and trackers (done: build 202612181810)

| Use case | Where | Result | Fix |
|---|---|---|---|
| Swap the film on a tracker, then "Watched it" | iPad sim, UI test | works | 55402df |
| Swap the game, "Played today", then "I finished it" | iPad sim, UI test | works | 55402df |
| Reading tracker: log pages, swap the book, remove the book | iPad sim, UI tests | works | 49e5e66 |
| New countdown from the trackers list, pick a date, see the tile | iPad sim, UI test | works; tile says "29 days to go" | 75ebc1c |
| Long titles on the schedule, portrait and landscape | iPad sim, UI test + shots | no overlap, nothing over the margin | 75ebc1c |
| Log an amount habit twice | unit test | adds up | 75ebc1c |
| Habits due today on Today, Close out, Vision | unit test | same count | 75ebc1c |
| Carry a task to today, undo, move back | unit test | chip only while carried | (this batch) |
| Change the accent quickly | iPad sim, UI test | no crash | earlier |

## Settings, connections and Calendar

| Use case | Where | Result | Fix |
|---|---|---|---|
| Open every Settings page, scroll top to bottom, nothing past the edge | iPhone sim, SettingsQATests | passes after the reset days moved under their label | this batch |
| Weekly reset: reach every day, tap the day already picked | iPhone sim + code | all reachable; same day no longer reopens a finished reset | this batch |
| Proactivity: Quiet, Helpful, Hands-on | iPhone sim + unit test | Quiet sends reminders only; Hands-on says what it does | this batch |
| Notifications: real state (not asked / on / off) | iPhone sim | shows the real state; no "Asked" | this batch |
| Calendar refused: Connect does nothing | code (needs a real "no") | now says where to turn it on, with Open Settings | this batch |
| Access changed in iOS Settings, events added in Apple Calendar | code | Mira reads again when it comes back and when Calendar changes | this batch |
| Welcome with calendar/Health already on, and after a "no" | iPad sim, UI test | says Continue; Health "on" only when it really is | this batch |
| Welcome: Back, then Show me again | code | no double filing | this batch |
| iPhone month + adds to that day | iPhone sim, UI test | works | a6f24b3 |
| Settings › Connections on iPhone: "‹ Today" and "‹ Settings" stacked | iPhone sim shot | open: two back links, confusing | next |
