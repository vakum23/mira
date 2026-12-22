# Before a build goes out

Three reviews, each done separately on real, full-size data: the biggest and the smallest iPhone, iPad in both directions, and the Mac for the first one.

1. **UI:** every screen and sheet. Layout, type, spacing, cut-off words, emoji, light and dark, text sizes, crowding.
2. **UX:** everyday jobs from start to finish. Extra taps, dead ends, missing feedback or undo, unclear words, screens that work differently from each other, anything slow.
3. **QA:** the odd cases. Nothing there, hundreds of things, long text, already done, offline, turning the device, tapping twice, something it depends on deleted.

Each review lists what it found. Everything gets fixed, then the same review checks again. A build goes out when all three have nothing open.

Real data and pictures of it stay in a private folder outside this repo. Findings written in the repo describe the problem without her content.

## Component tests

Before the three reviews, `swift test` in `Packages/MiraKit` runs `MiraDesignTests`: every shared MiraDesign piece (task row, reorderable row, card and card header, fold section, page header and section tabs, segment switch, toast, back link, chips in a flow, tracker tile, button pills, the word bar) laid out on its own at 320, 375, 430, 744 and 1024 points wide, every text size from xSmall to AX5, light and dark, with long words, an emoji first, 12,345 and empty titles. Each case fails if the piece runs wider than its room, a trailing count or button is cut or hidden, a title is squeezed to make room for what is beside it, or a tap target loses its height. Breaks not fixed yet are listed in `Known` in `ComponentFitTests.swift` and show as known issues; one that stops happening fails until it is taken off the list.

The Mac does not grow custom fonts with Dynamic Type, so a text size is modelled by laying the piece out narrower by the same factor (see `Grid` in `Harness.swift`). Screen-level checks still belong to the UI review.
