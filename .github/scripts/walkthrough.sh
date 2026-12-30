#!/usr/bin/env bash
# The device half of the walkthrough: drive the app with integration_test, then
# do what a test cannot - rotate, background, and cut the network - with a
# screenshot of each.
set -uo pipefail

PKG="$(grep -oE 'PKG=.*' apk/package.txt | cut -d= -f2)"
echo "package=$PKG"
mkdir -p screenshots

shot() {
  adb exec-out screencap -p > "screenshots/$1.png" || echo "screencap failed for $1"
  echo "shot $1"
}

echo "== integration walk"
flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/walkthrough_test.dart \
  -d emulator-5554 2>&1 | tee walk.log
WALK_STATUS=${PIPESTATUS[0]}
echo "walk exit=$WALK_STATUS"

echo "== install the release APK for the device checks"
adb install -r -g apk/app-release.apk >/dev/null || echo "install failed"

echo "== rotate"
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 1
sleep 3
adb shell am start -W -n "$PKG/.MainActivity" >/dev/null 2>&1 || true
sleep 6
shot "20_rotated"
adb shell settings put system user_rotation 0
sleep 2

echo "== background and return"
adb shell input keyevent KEYCODE_HOME
sleep 4
adb shell am start -W -n "$PKG/.MainActivity" >/dev/null 2>&1 || true
sleep 5
shot "21_back_from_background"

echo "== network off"
adb shell svc wifi disable || true
adb shell svc data disable || true
sleep 3
shot "22_network_off"
adb shell am start -W -n "$PKG/.MainActivity" >/dev/null 2>&1 || true
sleep 6
shot "23_network_off_relaunch"
adb shell svc wifi enable || true

echo "== crash log"
adb logcat -d -b crash | tail -50 > crash.log || true
cat crash.log || true

exit "$WALK_STATUS"
