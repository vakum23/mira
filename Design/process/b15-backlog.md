
## From the build 14 freeze (Dec 25)

- Name rows at the largest text: Library's "New topic" field (Move here / Cancel) and Lists'
  "Name this list" field (Cancel / Add). The buttons squeeze the field; at accessibility sizes the
  field should take the line and the buttons go below it.
- Guard test: fail on an HStack holding two or more `MiraButtonStyle` buttons with no Spacer or
  FlowLayout escape. `KeepWords` keeps short labels whole, so such rows run off the screen at the
  largest text. Allow the drawing canvas's floating "Delete N strokes / Done".
- Drawing canvas "Delete N strokes / Done" capsule at the largest text: check it stays on screen.
- Mac: the Go › Back menu item's bare-Esc shortcut never fires (the window's onExitCommand does
  the work). Look for a menu-level fix so the shortcut shows and works.
- The reviewer's demo Mac copy is a locally signed Debug build under app.mira.Mira (Apple won't
  register that id for this team). Decide a proper demo id for the team.

### Seen in the build 14 speed check (Dec 25)
- Onboarding: on step 1, "Skip to Today" moves to the name step instead of Today; from step 3 it goes to Today. Check whether the name step is meant to be required when skipping.
- MiraWidgets writes a non-fatal EXC_GUARD user-fault report on the iPad simulator (since before build 14's fixes). Find what the widget does to trip it.
- ListReturnKeyTests.testReturnAddsTheLine: the check after Return reads the empty "Add a line" field by its placeholder, which it no longer has once the field holds the empty-line mark. The app works (the line is added); fix the test's query.

### Components not isolated enough to test alone
- The Today task card and its Edit form open only from a running app with a store; there is no way to load one task's card on its own in a test. Give them a preview entry point so a fix to the card is tested without launching the app.
- The list "Add a line" field's Return handling only shows on the iPhone's on-screen keyboard; the package test covers the text rule (TitleReturn) but not the field. Needs a small UI test target that opens one list directly.
