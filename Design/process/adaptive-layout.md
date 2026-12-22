# Layout that fits every size

Rules for every screen, on every iPhone, iPad (full, Split View, Slide Over) and Mac window.

1. **The page is never wider than the screen.** No row, chip or picture may set the page's width. A view that needs its full width (`fixedSize`) must sit in something that scrolls or in `Fits` with a narrower way to draw it.
2. **Words never break.** Tabs, chips, buttons, counts and dates use `lineLimit(1)` with `fixedSize()`, inside a row that scrolls, wraps (`FlowRow`) or changes shape (`Fits`). Never leave a short label to be squeezed.
3. **Titles get the room.** In a row, the title comes first and may take two lines. Dates, counts and tags go under it when there isn't space beside it.
4. **No fixed widths for text.** Use `minWidth`, `maxWidth: .infinity`, `GridItem(.adaptive)` and `@ScaledMetric`. Fixed sizes are for icons, rings and hairlines.
5. **Two row sizes, from `RowDensity`.** Compact for Calendar and long lists, comfortable for Today and detail pages.
6. **Long lists fold.** Use `FoldSection`: a header with its count, closed to start, and it remembers. Previews of what's inside don't belong on a list of areas or projects.
7. **One thing on screen at a time.** Switching a tab, filter or sort swaps the content at once (`.transition(.identity)`), so two lists never show together.
8. **Emoji once.** A person's or area's emoji shows in the avatar or before the name, not both.
9. **Pop-up messages** stay inside the screen and above the word bar. The message shortens; Undo always shows.

Check every new screen with `-MiraBigWorld YES` (made-up, full-size data) as well as the demo day, at default, large and largest text.

## Rules

- Reorder anything she makes, by drag or Move up/down, with Undo. Use `reorderable` (MiraDesign) on the row and `Commands.reorder` (MiraDomain) for the order; a sorted list switches to "My order" when she drags.
