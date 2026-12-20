#!/usr/bin/env bash
# Boots an iPhone simulator, installs the app and captures one screenshot per screen.
# The app reads "-screenshot <screen>" (plus -dark / -english) and opens that screen with demo data.
set -uo pipefail
APP="$1"
OUT="$2"
BUNDLE="com.almalki.rased"
mkdir -p "$OUT"

UDID=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
data = json.load(sys.stdin)["devices"]
best = None
for runtime, devices in data.items():
    if "iOS" not in runtime:
        continue
    for d in devices:
        if d["name"].startswith("iPhone") and "Pro Max" not in d["name"] and "SE" not in d["name"] and "Plus" not in d["name"]:
            best = d["udid"]
print(best or "")
')
if [ -z "$UDID" ]; then echo "No iPhone simulator found"; xcrun simctl list devices available; exit 1; fi
echo "Using simulator $UDID"

xcrun simctl boot "$UDID" || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 || true
xcrun simctl install "$UDID" "$APP"

shoot () {
  local name="$1"; shift
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  xcrun simctl launch "$UDID" "$BUNDLE" "$@" >/dev/null
  sleep 6
  xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null && echo "captured $name"
}

# Debug run for the calendar screen: keep its console output.
xcrun simctl launch --terminate-running-process --stdout="$OUT/calendar-stdout.txt" --stderr="$OUT/calendar-stderr.txt" "$UDID" "$BUNDLE" -screenshot calendar -light >/dev/null 2>&1 || true
sleep 8
xcrun simctl io "$UDID" screenshot "$OUT/debug-calendar.png" >/dev/null || true

for s in home home2 activity calendar add plan commitments goals debts afford budgets insights insights2 settings guide playground inbox accounts widgets onboarding; do
  shoot "light-$s" -screenshot "$s" -light
done
for s in home home2 activity plan insights widgets; do
  shoot "dark-$s" -screenshot "$s" -dark
done
shoot "en-home" -screenshot home -light -english
shoot "en-insights" -screenshot insights -dark -english

# Crash reports (if any) for debugging.
for f in ~/Library/Logs/DiagnosticReports/*.ips; do
  [ -f "$f" ] && cp "$f" "$OUT/crash-$(basename "$f").png.txt" && echo "crash report: $f"
done
true
