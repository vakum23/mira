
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
