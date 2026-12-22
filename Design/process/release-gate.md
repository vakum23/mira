# Before a build goes out

One full audit, one full fix, then automated checks. No second walk-through.

1. **One full audit, on real data.** An automated crawl (`RealDataCrawlTests`) loads a full real planner on the biggest iPhone and an iPad. It opens every top tab and sub-tab, every area, project, habit, collection, person, list and tracker, and the main sheets, in light and dark, at default and large text. On every screen it checks for anything off the edge, cut off, squeezed or too small to tap. On every kind of row it tries check off, Undo, reorder, edit and delete. A designer reads the pictures. Findings go straight to the engineer for that area as they come in.
2. **One full fix.** Every finding is fixed. Every bug fixed gets an automated test (unit, component or UI), so the same break is caught next time without anyone walking the app.
3. **Automated gate, then upload.** The build goes out when all of these pass:
   - every package test (`swift test` on MiraKit): domain rules, parsing, layout and fit measurements, component tests, and the design-system guard;
   - the UI tests that walk the main journeys;
   - a few minutes of smoke checks on the key flows: check off a repeating task, next step, reorder, the new event form, and Mira file backup and restore.

   There is no manual re-walk and no second review pass.

Real data and pictures of it stay in a private folder outside this repo. Findings written in the repo describe the problem without anyone's content.

## Component tests

Part of the package tests: `MiraDesignTests` lays out every shared MiraDesign piece (task row, reorderable row, card and card header, fold section, page header and section tabs, segment switch, toast, back link, chips in a flow, tracker tile, button pills, the word bar) on its own at 320, 375, 430, 744 and 1024 points wide, every text size from xSmall to AX5, light and dark, with long words, an emoji first, 12,345 and empty titles. Each case fails if the piece runs wider than its room, a trailing count or button is cut or hidden, a title is squeezed to make room for what is beside it, or a tap target loses its height. Breaks not fixed yet are listed in `Known` in `ComponentFitTests.swift` and show as known issues; one that stops happening fails until it is taken off the list.

The Mac does not grow custom fonts with Dynamic Type, so a text size is modelled by laying the piece out narrower by the same factor (see `Grid` in `Harness.swift`). Screen-level checks still belong to the real-data crawl.
