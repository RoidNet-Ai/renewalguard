# Frame reads

One line per committed frame: path, who read it, the date, a one-word verdict, and the reason
where the verdict is not clean. A frame with no line here is UNREAD, not passed.

Verdicts: **clean** (both bands whole: the card's first row of text is whole and its last row is
whole with the surface closing), **continuing** (both bands whole, the surface running past the
bottom edge - a legitimate end, rule 15), **sliced** (a row, glyph or control with its bottom or
top taken off - a defect), **unread**.

Coverage: the two bands named in the `read` column, cut from the committed png and shown as a crop
scaled to 860px wide (0.65x for a phone frame) - enough to see a glyph or a control with its edge
taken off, not a 1:1 pixel read. The band between them was not read frame by frame; it is app
content between the composer's headline and the card's last row, and the gate measures its size. A
frame is clean *of the bands read*, which is what the column is for, so a later reader can audit
the claim rather than trust it.

Read against the committed files at 7c1055b (main, 26 Dec 08:56).

| frame | reader | date | read | verdict | note |
|---|---|---|---|---|---|
| app-store/ar/01.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | card closes above the edge, canvas under it |
| app-store/ar/02.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | card closes above the edge, canvas under it |
| app-store/ar/03.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | card closes above the edge, canvas under it |
| app-store/en/01.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | card closes above the edge, canvas under it |
| app-store/en/02.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | card closes above the edge, canvas under it |
| app-store/en/03.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | card closes above the edge, canvas under it |
| google-play/ar/01.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | card closes above the edge, canvas under it |
| google-play/ar/02.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | card closes above the edge, canvas under it |
| google-play/ar/03.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | tab bar whole with the selected pill, card closes above the edge |
| google-play/en/01.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | card closes above the edge, canvas under it |
| google-play/en/02.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | card closes above the edge, canvas under it |
| google-play/en/03.png | Instinct Agent | 2026-12-26 | card top 200px + card bottom 200px | clean | tab bar whole with the selected pill, card closes above the edge |

Counts: 12 frames, 12 read, 12 clean, 0 continuing, 0 sliced, 0 unread.

Every frame ends inside the app's own navy canvas: the card or tab bar closes above the bottom edge.
Nothing in this set runs past the edge, which is why there is no continuing row.
