# -*- coding: utf-8 -*-
"""The Renewal Guard store set, frame by frame.

Every frame is a real capture from store/captures, rendered by the app's own
widget tests (test/store_shots_test.dart). Nothing here draws an app screen: if
a capture is missing the frame cannot be built, which is the point.

`offset` moves the capture up inside the card, in rows of the capture itself,
and the optional fifth value cuts the bottom off the same way. A tuple is
(en, ar) when the two languages lay out differently; a dict keyed by store is
for a cut that differs between the App Store and Play canvases. Every number
here was measured on this app: a config copied from another app crops the wrong
band.
"""

APP = {
    "name_en": "Renewal Guard: Subscriptions",
    "name_ar": "حارس التجديد: الاشتراكات",
    "palette": dict(primary="#1F4E79", paper="#F4F6F8", accent="#C4703A", ink="#14181D"),
    "motif": "repeat",
    # Captures live here, not in test/goldens: they are store art, not
    # regression goldens.
    "captures_dir": "store/captures",
    "captures_commit": "53cd59afc3063c4c4e82bf8b9f58f2731404c80e",
}

# capture, offset, caption en, caption ar, optional bottom cut
APPLE = [
    # The page's own kicker is the app name in small caps, and the brand line
    # above the card already says it. The card starts below the header, in the
    # gap above the first tile, so the app name is printed once.
    # Cut above the tab bar: the screen's own nav bar is not part of this frame.
    ("tab_signature", (400, 400), "Charges as bars, so a renewal shows up before it lands",
                                 "الخصومات أعمدة، فيظهر التجديد قبل أن يصل",
                                 {"apple": (2100, 2100), "play": (2065, 2065)}),
    # Cut in the gap after the fourth chapter card in English and the fifth in
    # Arabic: the next card would be sliced by the tab bar.
    ("tab_library",   (0, 0), "What to check before a trial turns into a charge",
                              "ما يجب فحصه قبل أن تتحول التجربة إلى خصم",
                              {"apple": (1911, 1710), "play": (1420, 1280)}),
    # Not a filler tab: this is the export and backup card, the reason the list
    # can leave the app. Cut above the unlock card, whose button would otherwise
    # be sliced by the tab bar.
    ("tab_settings",  (0, 0), "Take the list out of the app whenever you want",
                              "أخرج قائمتك من التطبيق وقتما تريد",
                              {"apple": (1870, 1700), "play": (1140, 960)}),
]

# No Play frame belongs in this set, and this is the only assignment of PLAY in
# this file. The Play page shows the top 1640 rows of a 1170x2532 screen, and no
# screen of this app ends in a card gap inside that window that leaves the card
# at or above the 980px floor: signature's only gap there is 1416-1463 (card
# 891px), library's is 1389-1424 en and 1248-1283 ar (card 1194 and 1076px), and
# records has none at all. The way out was a Play capture at a shorter viewport
# so a whole screen fits: 1170x1640 renders to 1379px of card, inside the 1405px
# the page has under the card top. That capture does not exist - at that viewport
# the app's own capture test throws "an animation is still running even after the
# widget tree was disposed" and writes nothing - so there is no Play frame to
# render and the list is empty on purpose.
PLAY = []

SEARCH = {
    "capture": "home",
    "claim_en": "Every subscription and every renewal, with the date it charges",
    "claim_ar": "كل اشتراك وكل تجديد، مع تاريخ الخصم",
    "phone_top": 1080,
    "headline_size": 124,
}

FEATURE = {
    "capture": "home",
    "promise_en": "Subscriptions and trials, and what the year actually costs",
    "promise_ar": "الاشتراكات والتجارب، وتكلفة السنة فعلاً",
}
