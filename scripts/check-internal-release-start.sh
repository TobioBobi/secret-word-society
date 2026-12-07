#!/usr/bin/env bash
set -euo pipefail

apk="${1:?Usage: check-internal-release-start.sh <internal-release.apk> [device]}"
device="${2:-emulator-5554}"
package="com.example.secret_word_society.internalads"
component="$package/com.example.secret_word_society.AdMobTestActivity"

adb -s "$device" shell svc wifi disable
adb -s "$device" shell svc data disable
adb -s "$device" install -r "$apk"
adb -s "$device" shell am force-stop "$package"
adb -s "$device" logcat -b main -b system -b crash -c
trap 'adb -s "$device" shell am force-stop "$package" >/dev/null || true' EXIT
adb -s "$device" shell am start -W -n "$component"

for ((attempt=0; attempt<12; attempt++)); do
  crash="$(adb -s "$device" logcat -b crash -d)"
  if [[ "$crash" == *"Process: $package,"* ]]; then
    printf '%s\n' "$crash" >&2
    exit 1
  fi

  # On API 29+, FlutterActivity calls reportFullyDrawn after Flutter renders its first frame.
  startup="$(adb -s "$device" logcat -b main -b system -d -s ActivityTaskManager)"
  if [[ "$startup" == *"Fully drawn $component:"* ]] &&
    adb -s "$device" shell pidof "$package" >/dev/null; then
    printf '%s\n' 'Internal release reached the start screen offline.'
    exit 0
  fi
  sleep 1
done

printf '%s\n' "$startup" "$crash" >&2
printf '%s\n' 'Internal release did not reach the start screen.' >&2
exit 1
