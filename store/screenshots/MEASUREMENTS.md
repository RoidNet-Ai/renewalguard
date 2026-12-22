# Renewal Guard store set: the numbers, and the head they were measured on

All rows are rows of the capture itself, 1170x2532, shot from head
75ed7c7. A frame is a crop of that capture placed in the card; nothing is drawn
into the screen area. 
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

## The clock is pinned

The captures print renewal dates and countdowns, so a run on the wall clock
asserts the day it ran: the four captures shot at 03:51 differed from the
committed ones in 281 rows out of 2532, every one of them in the countdown band,
with no commit to blame. `store_shots_test.dart` now freezes the instant at
`kShotAt = 2026-12-22T09:30Z` with `withClock`, and `lib/` reads time through
`clock.now()`. `test/clock_seam_test.dart` holds both halves: no `lib/` file may
call `DateTime.now()`, and the capture test must still pin.

Proven, not asserted: two runs at the pin are byte-identical across all ten
captures, and moving the pin eight days changes 1295 rows of the signature
capture and 1462 of the home capture while leaving the library screen - which
carries no dates - byte-identical.

`_shoot` skips a frame whose file already exists, so a re-shoot into a populated
capture directory writes nothing at all. Delete `store/captures` and
`store/captures_play` before every shoot; that is not tidiness, it is the
difference between shooting and not shooting.

## The graphics slot

`graphics/<locale>/feature.png` is the 1024x500 feature graphic, built from the
home capture, and the slot holds nothing else. The set ships no search graphic:
the frames are what a search result shows.
