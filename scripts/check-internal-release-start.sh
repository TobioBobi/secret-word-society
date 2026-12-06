#!/usr/bin/env bash
set -euo pipefail

apk="${1:?Usage: check-internal-release-start.sh <internal-release.apk> [device]}"
device="${2:-emulator-5554}"
package="com.example.secret_word_society.internalads"
activity="com.example.secret_word_society.AdMobTestActivity"
hierarchy="/data/local/tmp/sws-internal-release-window.xml"

adb -s "$device" shell svc wifi disable
adb -s "$device" shell svc data disable
adb -s "$device" install -r "$apk"
adb -s "$device" shell am force-stop "$package"
adb -s "$device" logcat -b crash -c
trap 'adb -s "$device" shell rm -f "$hierarchy" >/dev/null || true; adb -s "$device" shell am force-stop "$package" >/dev/null || true' EXIT
adb -s "$device" shell am start -W -n "$package/$activity"

for ((attempt=0; attempt<12; attempt++)); do
  crash="$(adb -s "$device" logcat -b crash -d)"
  if [[ "$crash" == *"Process: $package,"* ]]; then
    printf '%s\n' "$crash" >&2
    exit 1
  fi

  adb -s "$device" shell rm -f "$hierarchy"
  if timeout 5s adb -s "$device" shell uiautomator dump "$hierarchy" >/dev/null 2>&1 &&
    window="$(adb -s "$device" exec-out cat "$hierarchy" 2>/dev/null)" &&
    [[ "$window" == *"package=\"$package\""* && "$window" == *'content-desc="Spielen"'* ]]; then
    printf '%s\n' 'Internal release reached the start screen offline.'
    exit 0
  fi
  sleep 1
done

adb -s "$device" logcat -b crash -d >&2
printf '%s\n' 'Internal release did not reach the start screen.' >&2
exit 1
