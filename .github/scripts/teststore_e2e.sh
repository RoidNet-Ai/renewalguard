#!/usr/bin/env bash
KEY="$1"
# background helper: tap the native Test Store dialog
(
  for i in $(seq 1 400); do
    sleep 2
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 || continue
    adb pull /sdcard/ui.xml cur.xml >/dev/null 2>&1 || continue
    if grep -q "Test valid purchase" cur.xml; then
      cp cur.xml e2e_ui_dialog_$i.xml
      adb exec-out screencap -p > e2e_shot_dialog_$i.png
      python3 - <<'PY'
import re
x=open('cur.xml',encoding='utf-8').read()
m=re.search(r'text="Test valid purchase"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"',x)
if m:
    a,b,c,d=map(int,m.groups())
    open('tap.txt','w').write(f"{(a+c)//2} {(b+d)//2}")
PY
      [ -f tap.txt ] && adb shell input tap $(cat tap.txt) && rm -f tap.txt && sleep 5
    fi
  done
) &
HELPER=$!
flutter test integration_test/products_test.dart -d emulator-5554 --dart-define=RC_ANDROID_KEY="$KEY" 2>&1 | tee e2e_log.txt
RC=${PIPESTATUS[0]}
adb exec-out screencap -p > e2e_shot_end.png
kill $HELPER 2>/dev/null
grep E2E_ e2e_log.txt || true
exit $RC
