# Before a build goes out

Test the shared components, not items. Component tests are the main gate; using the app on real data is a short smoke check.

1. **Component tests (main gate).** Every shared MiraDesign piece is tested on its own at every width and text size (see "Component tests" below). A screen built from tested pieces is covered by them. When a break is found anywhere, the fix goes into the shared piece and gets a component test, so it is caught everywhere it is used.
2. **Package tests.** Every `swift test` on MiraKit: domain rules, parsing, counts and data consistency, layout and fit measurements, and the design-system guard that stops new one-off copies of shared pieces.
3. **UI tests** that walk the main journeys.
4. **Smoke check on real data, about 15 minutes.** Use the app on a full real planner the way its owner would: open the longest and fullest project, habit, collection, person and list; tick a repeating task; Undo; reorder; check Next step; add a new event. Fix only real breakages; small visual issues go to the next build. There is no item-by-item crawl and no second walk-through.

Every bug fixed gets an automated test (component, unit or UI), so the same break is caught next time without anyone walking the app.

Real data and pictures of it stay in a private folder outside this repo. Findings written in the repo describe the problem without anyone's content.

5. **Whole-screen check, for every screen the build changed (from build 10).** Not a comparison with the prototype: look at the screen as someone using it would and ask
   - Is any control doubled up: two + buttons, two filters, two back links?
   - Is it clear what every button does?
   - How many rows of controls come before the content? Three or more on iPhone is flagged.
   - Can everything be tapped comfortably (at least 44 points)?
   What can be automated is: the guard tests fail on a shared pill, switch or tab under 44 points, and the floating + is the one add button on a page. Anything flagged by eye is fixed in the build or named in the hand-off.

6. **Anything that looks like a checkbox, circle or ring responds when tapped, on every screen and device (from build 13).** A task box, a habit ring, a routine step, a tracker tick or a list line's box is a real button, at least 44 points, whose tap changes its state. A guard test finds every check-style control and fails on one that only looks tappable.

7. **No new or changed page ships on automated tests alone (from build 14).** Before upload: (1) every page has been used by hand on iPhone, iPad and Mac; (2) the findings are fixed; (3) the candidate build is installed and the changed pages are gone through again by hand by the reviewer, who clears them. Only then upload. The candidate is archived when the fixes are in and the tests pass, installed on both simulators and the Mac, and the upload waits for the reviewer's clearance.

8. **After a fix, test only what the fix touched (from build 15, astrid, Dec 25).** No more running the whole app's tests after every fix. A fix is checked by the tests of the components and screens it changed, plus a short look by hand at those screens, and then the work moves on. The full set runs once, on the candidate before it is archived. A component that can't be tested on its own is listed in `b15-backlog.md` to be split apart, not covered by re-running everything.

9. **Speed check on the finished build (from build 14).** The Release build, on a planner of a few hundred made-up items: the app opens to a usable Today without a blank or white screen, and a task's card and Edit open in about a second. Debug builds are not timed.

## Logic over prototype (from build 13)

The prototype sets Mira's look and style: colours, type, cards, feel. Where its behaviour and plain logic disagree, logic wins. Every such change is written in `Design/process/logic-over-prototype.md` in plain words, so astrid can read what changed and why.

House rules every screen follows:
1. Tapping a thing's circle or box ticks it. Tapping its name opens it. On every page and device.
2. Squares are tasks. Circles are habits. Bars are progress over a week, month or goal. Nothing else borrows those shapes.
3. If a thing exists, it can be found by search, moved, corrected, and brought back after deleting.
4. The same action has the same word everywhere, and a word has one meaning.
5. Nothing is left out silently. If a page can't show something, it says so in a line you can tap.
6. A control for a day acts on the day on screen, not on today.

## Component tests

Part of the package tests: `MiraDesignTests` lays out every shared MiraDesign piece (task row, reorderable row, card and card header, fold section, page header and section tabs, segment switch, toast, back link, chips in a flow, tracker tile, button pills, the word bar) on its own at 320, 375, 430, 768 and 1024 points wide, every text size from xSmall to AX5, light and dark, with long words, an emoji first, 12,345 and empty titles. Each case fails if the piece runs wider than its room, a trailing count or button is cut or hidden, a title is squeezed to make room for what is beside it, or a tap target loses its height. Breaks not fixed yet are listed in `Known` in `ComponentFitTests.swift` and show as known issues; one that stops happening fails until it is taken off the list.

The Mac does not grow custom fonts with Dynamic Type, so a text size is modelled by laying the piece out narrower by the same factor (see `Grid` in `Harness.swift`). Screen-level layout is covered by building screens from these pieces; the design guard keeps it that way.

Build 11 adds the shared pickers (date, month grid, birthday, `MiraTimePicker`, duration, repeat), the dropdown and the guess chip (`PickerFitTests`), the item editor, Move to and the event form (`SheetFitTests`), and the schedule (`ScheduleFitTests`), on the same grid. Every button is read from AppKit's focus rings and every hit area reports where it reaches, so each tap is checked at 44 points (30 for a dense pill). Content comes from the made-up test planners in `MiraPreviewData/TestPlanners.swift`: empty, light, very full, right to left (Arabic and Hebrew), Chinese, Japanese and Korean, emoji, long titles, nothing optional filled in, huge counts, and dates in 1970 and 2099. Every title is invented. `TestPlannerDataTests` loads each planner and checks the main queries agree with themselves; `ScreenPlannerTests` lays out Today, Calendar, Vision, Library, Inbox and Search over each one.
