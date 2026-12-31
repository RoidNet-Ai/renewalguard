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
    "captures_dir_play": "store/captures_play",
    "captures_commit": "e656da7",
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
    ("tab_records", (400, 400),
     "Every subscription, its price and its next charge",
     "كل اشتراك وسعره وموعد الخصم التالي",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
    ("chapter_family", (400, 400),
     "Family and shared plans, kept clear",
     "خطط العائلة والمشتركة بوضوح",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
    ("chapter_trial", (400, 400),
     "Cancel a trial before it charges you",
     "ألغ التجربة قبل أن تخصم منك",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
    ("chapter_cancel", (400, 400),
     "Cancel properly, step by step",
     "ألغ الاشتراك بالطريقة الصحيحة خطوة بخطوة",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
    ("chapter_prices", (400, 400),
     "Notice price rises before they repeat",
     "انتبه لرفع الأسعار قبل أن يتكرر",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
    ("editor", (0, 0),
     "Add a subscription in simple steps",
     "أضف اشتراكا بخطوات بسيطة",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
    ("chapter_methods", (400, 400),
     "Where to cancel, by where you subscribed",
     "أين تلغي حسب مكان اشتراكك",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
]

# Play frames come from their own capture pass at 1170x1640, the viewport that
# fits the Play page whole: 1640 rows render to 1379px of card, inside the 1405px
# the page has under the card top, so no frame is cropped by the page edge. Each
# frame starts at row 0, the app's own top bar, and ends in a band with no card.
PLAY = [
    # signature: rows 0-1425 in both languages (card 1199px).
    ("tab_signature", (0, 0), "Charges as bars, so a renewal shows up before it lands",
                             "الخصومات أعمدة، فيظهر التجديد قبل أن يصل",
                             {"play": (1425, 1425)}),
    # library: en rows 0-1389 (1168px), ar 0-1248 (1050px).
    ("tab_library",   (0, 0), "What to check before a trial turns into a charge",
                              "ما يجب فحصه قبل أن تتحول التجربة إلى خصم",
                              {"play": (1389, 1248)}),
    # settings: rows 0-1561 in both languages (card 1313px).
    ("tab_settings",  (0, 0), "Take the list out of the app whenever you want",
                              "أخرج قائمتك من التطبيق وقتما تريد",
                              {"play": (1561, 1561)}),
    ("tab_records", (0, 0),
     "Every subscription, its price and its next charge",
     "كل اشتراك وسعره وموعد الخصم التالي",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
    ("chapter_family", (0, 0),
     "Family and shared plans, kept clear",
     "خطط العائلة والمشتركة بوضوح",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
    ("chapter_trial", (0, 0),
     "Cancel a trial before it charges you",
     "ألغ التجربة قبل أن تخصم منك",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
    ("chapter_cancel", (0, 0),
     "Cancel properly, step by step",
     "ألغ الاشتراك بالطريقة الصحيحة خطوة بخطوة",
     {"apple": (2100, 2100), "play": (1425, 1425)}),
    ("chapter_prices", (0, 0),
     "Notice price rises before they repeat",
     "انتبه لرفع الأسعار قبل أن يتكرر",
     {"play": (1425, 1425)}),

]

FEATURE = {
    "capture": "home",
    # The break is deliberate: on one line the block wraps where the browser
    # decides, and the second line ends up as one orphaned word.
    "promise_en": "Subscriptions and trials,\nand what the year actually costs",
    "promise_ar": "الاشتراكات والتجارب، وتكلفة السنة فعلاً",
}
