# Store screenshot generator: Renewal Guard

This builds the store set from the app's own captures. No screen is ever drawn
here: each frame is a real PNG from `store/captures` placed inside a frame with a
caption. If a capture is missing, the build stops and names the missing file.

`store/captures` is not a golden directory. The PNGs there are written by
`test/store_shots_test.dart`, which pumps the real app at phone size and writes
what it draws through a `RepaintBoundary`; nothing is compared. Re-run that test
after an app change, then re-run the build.

## Files

| File | What it is |
|------|------------|
| `render.py` | Entry point. Finds the repo, points the Arabic face at the app's own fonts, builds every frame and the two graphics. |
| `set_config.py` | The set: app name and palette, and one line per frame - which capture, where it starts, where it stops, and the caption in both languages. |
| `canvas2.py` | The frame itself: gradient, brand line, caption block, phone card, and the two store profiles (Apple 1290x2796, Play 1080x1920). |
| `framelib.py` | Palette maths, the SVG motif set, and the Arabic font-face block. |

## Run

```
cd <repo>
python3 store/screenshots/tools/render.py --out "$PWD/store/screenshots"
python3 store/screenshots/tools/render.py --profile play --out "$PWD/store/screenshots"
find store/screenshots -name '*.html' -delete
```

`--out` must be an absolute path: Chrome resolves its screenshot against its own
working directory, and a relative one writes nothing.

## Fonts: three ways this goes wrong

1. **Load them from disk, not from `rootBundle`.** This app ships its own capture
   harness in `tool/cap_en_test.dart`, and its loader reads the font files from
   the checkout. A `FontLoader` waiting on an asset that is not in the test
   bundle never completes, so the run hangs before the first frame with no error
   at all: no timeout message, no failed assertion, nothing written. It looks
   like a slow machine. Ours sat past 110 seconds until the loader was replaced;
   the same test then finished in three seconds.
2. **Use the app's own family name.** A theme that names its face (for example a
   theme family instead of `Almarai`) means a loader registered under the wrong
   name draws the fallback face, and the frame ships a font the app never shows.
3. **Check the icon font loaded.** A missing `MaterialIcons` file draws boxes
   where the icons are; it does not fail the render, so it has to be looked at.

## The frames

Each `APPLE` entry in `set_config.py` is:

```
("tab_records", (0, 0), "English caption", "التعليق العربي", (2044, 2044))
```

- the capture name in `store/captures` (the `_ar` file is picked automatically
  for Arabic)
- where the card starts, in rows of the capture, cropped with PIL before the card
  is built. A tuple is (English, Arabic) when the two languages lay out
  differently. Each number sits in a blank band measured on this app
- the two captions
- optional: where the card stops. A dict keyed by store gives each canvas its own
  cut, because Play is shorter and stops earlier on the same screen.

Current App Store set (four frames; Play carries the same four at 1080x1920):

| # | Capture | English caption |
|---|---------|-----------------|
| 01 | tab_signature | Charges as bars, so a renewal shows up before it lands |
| 02 | tab_records | Filter by cycle and the total follows |
| 03 | tab_library | What to check before a trial turns into a charge |
| 04 | tab_settings | Take the list out of the app whenever you want |

`search.png` and `feature.png` are built from the home capture into
`app-store/<lang>/`.

## Rules the set follows

- One language per image; a frame never mixes Arabic and English. The Setup
  frame's language picker is the one place a second script appears, because each
  language is named in its own script there.
- A caption states the app's promise and does not repeat a phrase printed on the
  card below it.
- Numbers on a card are the app's own seeded records, never invented.
- Captures are shot at 390x844, one real phone screenful. At 390x740 this app's
  tab bar labels are sliced in half by the screen edge ("Money going out" is a
  long tab name), and at 390x966 the sibling apps ended in blank paper above the
  tab bar.
- The card is exactly as tall as the capture it shows (`phone_h` from the image),
  so it ends where the screen ends instead of at the canvas floor.
- A cut lands in a band that holds nothing but paper: a card sliced through a
  button or a heading reads as breakage, and a frame is rejected for it.

## What this app does with the header

The signature screen's page header prints the app name in small caps above the
title, and the frame's brand line above the card already prints it, so the
signature card starts below the header at row 400. That is a workaround in the
frame, not a fix: the screen itself still prints the app name twice, which is a
defect in `lib/ui/home_page.dart` and belongs to the app, not to this set.

## Capturing: one test, two languages

`test/store_shots_test.dart` writes every capture in a single `testWidgets`: it
boots the app in English, shoots its four screens, then boots it again in Arabic
and shoots the same four. Keep it that way. Split into two tests, the second one
hangs: the prefs instance the first test completed never resolves again in the
same process.

Records are seeded through the same prefs keys the app reads (`records`,
`tasks`, `example_active`, `example_seeded`, `intro_seen`, `language`), so every
screen opens on filled data. Seven subscriptions, one under the app's eight-record
free limit, so no upsell banner sits on the list screen in a store frame.

## Before you report a defect from reading a file

Check the file is reachable from the app's navigation. A defect in dead code is
not a defect, and a frame of a dead screen is worse than no frame: it ships a
picture of a product that does not exist. Grep the router and the shell for the
page's widget, not only the page's own imports. In this batch that rule caught a
home screen with three real defects that no user can reach.
