# Renewal Guard store set: the numbers, and the head they were measured on

All rows are rows of the capture itself, 1170x2532, shot from head
53cd59afc3063c4c4e82bf8b9f58f2731404c80e. A frame is a crop of that capture
placed in the card; nothing is drawn into the screen area.

## Canvas geometry (measured, not assumed)

- App Store canvas 1290x2796, card top y=660, card scale 1158/1170 = 0.9897,
  card may run 30px past the page bottom, so a frame shows at most 2188 capture
  rows before the page edge clips it.
- Play canvas 1080x1920, card top y=540, card scale 984/1170 = 0.8410, card may
  run 25px past the page bottom, so a Play frame shows only the top 1640 rows of
  a 2532-row capture. That is two thirds of the screen, and it is the number
  that decides which screens can be a Play frame at all.

## The cuts in this set

| screen | App Store en / ar | Play en / ar | ends in |
| --- | --- | --- | --- |
| tab_signature (offset 400) | 2100 / 2100 | — | gap 2061-2123, below the chart card |
| tab_library | 1911 / 1710 | — | gap 1893-1928 en, 1683-1718 ar |
| tab_settings | 1870 / 1700 | — | gap 1845-1880 en, 1677-1712 ar |

No Play frame is in this set, and PLAY in set_config.py is an empty list so the
config, the files and these notes say the same thing. The two screens that do
have a gap inside the 1640-row Play window (signature at 1416-1463, library at
1389-1424 en and 1248-1283 ar) both end with the card short of the 980px floor,
so they render a paper strip under the app's content, and a Play set needs two
screens.

The way out was a Play capture at a shorter viewport, so a whole screen fits the
page: 1170x1640 renders to 1379px of card, inside the 1405px the page has under
the card top. (1170x1940 does not work either: 1940 rows render 1632px of card,
which is past the page and still clipped.) The 1640 capture does not exist. At
that viewport the app's own capture test throws "an animation is still running
even after the widget tree was disposed" and writes nothing, with the viewport
set through a dart-define and a pump added to let the animation finish. So the
honest state is no Play set.

Page background is (244,246,248); the card paper is the same colour, so content
detection counts any pixel differing from it by more than 10 on one channel.

## Screens named missing, and why

- **tab_records, both stores.** Its list card runs from row 1049 to 2075 with no
  gap between rows, and the card clips the last row (Netflix) mid-glyph at its
  own bottom edge. Any frame of it ships a sliced word, so it is not in the set.
  That clip is the app's, not the crop's: it is in the capture.
- **tab_settings on Play.** English has a gap at 1110-1145 (crop 1140, card
  959px, just under the 980px floor, so a 21px paper strip). Arabic's first gap
  is at 942-977 (crop 960, card 807px, a 173px paper strip) and its next gap
  starts at 1677, past the 1640-row Play window. Neither language gives a
  clean Arabic frame, so the screen is left out of Play rather than shipped with
  a strip or a sliced card.
- **tab_signature on Play.** Its only gap inside the Play window is 1416-1463
  (crop 1460, card 891px, an 89px paper strip). The next gap, 2061-2123, is
  past the window.

## The Play lesson this app gave

The first Play pass used bottoms measured in real gaps (2065, 2100) and the
frames still came out cut: the page edge, not the crop, decided where the card
stopped. Measure the window first (1640 rows), then pick a gap inside it.
