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

## The Play set: its own capture pass

Play frames come from a second capture pass at 1170x1640, the viewport that fits
the Play page whole: 1640 rows render to 1379px of card, inside the 1405px the
page has under the card top, so no frame is cropped by the page edge. The pass
runs through the same widget test with --dart-define=SHOT_SIZE=1170x1640
--dart-define=CAPTURE_SUBDIR=captures_play, and set_config points Play at
store/captures_play through captures_dir_play.

Each frame starts at row 0, the app's own top bar, and ends in a band with no
card:

| frame | en rows / card | ar rows / card | caption |
| --- | --- | --- | --- |
| tab_signature | 0-1425 / 1199px | 0-1425 / 1199px | charges as bars, so a renewal shows up before it lands |
| tab_library | 0-1389 / 1168px | 0-1248 / 1050px | what to check before a trial turns into a charge |
| tab_settings | 0-1561 / 1313px | 0-1561 / 1313px | take the list out of the app whenever you want |

tab_records is not in either set: its list card clips its own last row mid-glyph
at the card's bottom edge, so any frame of it ships a sliced word. That is an app
bug, recorded in docs/issues/2026-12-22-list-card-clips-last-row.md.

The settings frames carry the app's own tab bar at the bottom of the card, because
the band this screen ends in sits below it. That is the app's screen, not a crop
artefact.

## The Play lesson this app gave

The first Play pass used bottoms measured in real gaps (2065, 2100) and the
frames still came out cut: the page edge, not the crop, decided where the card
stopped. Measure the window first (1640 rows), then pick a gap inside it.
