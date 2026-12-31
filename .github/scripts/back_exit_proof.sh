#!/usr/bin/env bash
# Prove the two-press exit on the exact release APK, on a real emulator.
#
# The unit test proves the guard's logic; this proves the app on a device:
# one back press must leave the app in front of the user, and the second press
# inside two seconds must leave it. The focus check is the honest one - a
# process can linger after finishAffinity, so "is this app still the window the
# user is looking at" is the question, not "does a pid exist".
set -uo pipefail

PKG="$(grep -oE 'PKG=.*' apk/package.txt | cut -d= -f2)"
ACT="$(grep -oE 'ACT=.*' apk/package.txt | cut -d= -f2)"
echo "package=$PKG activity=$ACT"

fail() {
  echo "::error::$1"
  adb shell dumpsys window 2>/dev/null | grep -m2 'mCurrentFocus\|mFocusedApp' || true
  adb shell pidof "$PKG" || true
  exit 1
}

focus() {
  adb shell dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus' || true
}

echo "== install"
adb install -r -g apk/app-release.apk || fail "the release APK did not install"

echo "== launch"
adb shell am start -W -n "$PKG/$ACT" >/dev/null || fail "the app did not start"
sleep 6

# A fresh install opens on the first-run steps, and back there is a step back
# that never exits by design - which is why the first attempt at this proof
# failed with the app still in front after two presses. The steps are walked to
# the end first: three taps on the primary button at the bottom centre (Next,
# Next, Start), sized from the device's own screen so the tap lands on the
# button rather than at a guessed pixel.
SIZE="$(adb shell wm size | tr -d '\r' | awk -F'[: x]+' '{print $(NF-1)" "$NF}')"
W="$(echo "$SIZE" | cut -d' ' -f1)"
H="$(echo "$SIZE" | cut -d' ' -f2)"
DENSITY="$(adb shell wm density | tr -d '\r' | awk -F': *' '{print $NF}' | tr -dc '0-9')"
[ -n "$DENSITY" ] || DENSITY=160
# The primary button sits about 44dp above the bottom edge (20dp padding plus
# half a 48dp button). On a 320x640 mdpi emulator a fixed pixel offset landed
# in the page body instead of on the button, the steps never advanced, and the
# next back press left the app - so the offset is computed in dp, not pixels.
OFFSET=$((44 * DENSITY / 160))
X=$((W / 2))
Y=$((H - OFFSET))
echo "walking the first-run steps: taps at $X,$Y on ${W}x${H}"
for i in 1 2 3; do
  adb shell input tap "$X" "$Y"
  sleep 2
done
sleep 2
f="$(focus)"
echo "focus after the first-run steps: $f"
case "$f" in
  *"$PKG"*) ;;
  *) fail "the app is not in front after the first-run steps" ;;
esac
f="$(focus)"
echo "focus after launch: $f"
case "$f" in
  *"$PKG"*) ;;
  *) fail "the app is not the focused window after launch" ;;
esac

echo "== first back press: the app must stay in front"
adb shell input keyevent KEYCODE_BACK
sleep 1
f="$(focus)"
echo "focus after first back: $f"
case "$f" in
  *"$PKG"*) ;;
  *) fail "one back press left the app; the first press must only warn" ;;
esac

echo "== second back press inside two seconds: the app must leave"
adb shell input keyevent KEYCODE_BACK
sleep 3
f="$(focus)"
echo "focus after second back: $f"
case "$f" in
  *"$PKG"*) fail "two back presses did not leave the app" ;;
  *) echo "the app left after the second press" ;;
esac

echo "== relaunch: the warning must not be a one-way door"
adb shell am start -W -n "$PKG/$ACT" >/dev/null || fail "the app did not start again"
sleep 5
f="$(focus)"
echo "focus after relaunch: $f"
case "$f" in
  *"$PKG"*) echo "back-exit proof passed" ;;
  *) fail "the app did not come back after the exit" ;;
esac
