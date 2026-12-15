#!/usr/bin/env bash
set -euo pipefail
app=com.mkolonias.league.hosttest
adb install "$RUNNER_TEMP/host/launcher/build/outputs/apk/debug/launcher-debug.apk"
adb logcat -c
adb shell am start -n "$app/com.mkolonias.league.LeagueActivity"
for tick in {1..75}; do
  sleep 1
  adb logcat -d > "$RUNNER_TEMP/host.log"
  if grep -q 'LEAGUE_HOST_VERIFIED' "$RUNNER_TEMP/host.log"; then
    grep -E 'LEAGUE_CHECK_STEP|LEAGUE_HOST_VERIFIED' "$RUNNER_TEMP/host.log"
    exit 0
  fi
  if grep -qE 'LEAGUE_CHECK_FAILED|FATAL EXCEPTION|Fatal signal' "$RUNNER_TEMP/host.log"; then break; fi
done
grep -Ei 'Godot|LEAGUE_|AndroidRuntime|EXCEPTION|caused by|libgodot|FATAL|UnsatisfiedLink|failed to' "$RUNNER_TEMP/host.log" | tail -100
exit 1
