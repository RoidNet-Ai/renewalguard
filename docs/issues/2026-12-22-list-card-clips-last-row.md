# The records list card clips its own last row

Found while shooting the store set on 2026-12-21/22, at head 53cd59a.

`tab_records` draws its records inside one card that runs from capture row 1049 to
row 2075 in a 1170x2532 capture, with no band between the rows. The card ends
mid-row: the last row, "Netflix", is cut horizontally at the card's own bottom
edge, so a user scrolling to the end of that list sees half a word.

The art pass found it because every frame of that screen shipped a sliced word,
whichever band the crop ended in, so the screen is named missing in
`store/screenshots/MEASUREMENTS.md` and is in neither the App Store nor the Play
set.

What to fix: the list card should either size itself to its rows or scroll with a
fade or a scrollbar, rather than cutting a row at a fixed height.

## Not a second symptom: the capture test at a short viewport

An earlier version of this note blamed the same card for the capture test failing
at 1170x1640 with "An animation is still running even after the widget tree was
disposed". That was wrong, and it is corrected here so nobody chases the card for
it.

The leftover callback is the framework's own system-fonts relayout
(PaintingBinding.handleSystemMessage -> RelayoutWhenSystemFontsChangeMixin
._scheduleSystemFontsUpdate), queued when the test loads Almarai at runtime. The
test disposed the widget tree before that callback ran, so the binding found a
transient callback with no tree. The app has no animation defect in that path:
`HeroArt`'s repeating controller is disposed in `_HeroArtState.dispose`, and the
tree that leaked the callback was the harness's own.

The harness now keeps the tree mounted until the test ends instead of pumping
`SizedBox.shrink()` after the last capture, and the 1170x1640 pass writes all ten
captures. No app code changed.
