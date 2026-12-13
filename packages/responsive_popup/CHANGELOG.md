## 0.1.0

* Initial release, moved out of employeeOS.
* `maxHeight` caps a popup's height; longer content scrolls.
* `ResponsivePopupStyle.foregroundColor` sets text and icon color inside.
* `ResponsivePopup`: a popup with an arrow anchored to any widget. Measures
  itself, opens on the side asked for or flips to the opposite one, and
  clamps and scrolls when neither fits. Keeps clear of the screen edges,
  safe area and keyboard, and places itself again on rotation, keyboard
  changes and anchor moves.
* Opens and closes with one scale-and-fade from the arrow tip, the same
  duration and curve both ways. Closes on tap outside, item tap, back, when
  its page is popped or covered, and when its anchor leaves the screen.
* `ResponsivePopupMenu`: icon or text button with a list of rows.
* `PopupItem`: a row that closes its popup when tapped.
* `ResponsivePopupStyle`: theme extension for fill, gradient, radius,
  padding, shadow, arrow, gaps and motion.
* `computePopupPlacement`: the placement rules as a pure function.
