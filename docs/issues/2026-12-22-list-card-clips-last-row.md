# The records list card clips its own last row, and the capture test refuses a short viewport

Found while shooting the store set on 2026-12-21/22, at head 53cd59a.

## The clip

`tab_records` draws its records inside one card that runs from capture row 1049 to
row 2075 in a 1170x2532 capture, with no band between the rows. The card ends
mid-row: the last row, "Netflix", is cut horizontally at the card's own bottom
edge, so a user scrolling to the end of that list sees half a word.

The art pass found it because every frame of that screen shipped a sliced word,
whichever band the crop ended in, so the screen is named missing in
`store/screenshots/MEASUREMENTS.md`.

## Second symptom: the capture test refuses a shorter viewport

Play needs a capture at 1170x1640, the viewport that fits the Play page whole.
This app's capture test fails at that size before it writes a single file:

    An animation is still running even after the widget tree was disposed.

It passes at 1170x2532. A two second pump added at the end of the test to let the
animation finish does not change it. Both symptoms are the same list card: a card
whose height does not come from its content is also the card that leaves an
animation running past the end of the test.

What to fix: the list card should size itself to its rows, or scroll with its own
controller that the page disposes, so that neither the clip nor the leftover
animation exists.
