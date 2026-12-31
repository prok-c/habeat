#!/usr/bin/env bash
# Opens the app on a simulated iPhone, on a Mac, and saves a picture of it.
# Usage: tool/open_on_iphone.sh <Runner.app> <picture.png>
set -euo pipefail

id=io.github.prokc.habeat
phone=$(xcrun simctl list devices available --json |
  jq -r '[.devices | to_entries[] | select(.key | contains("iOS")) | .value[]
          | select(.name | startswith("iPhone"))] | last | .udid')
xcrun simctl bootstatus "$phone" -b
xcrun simctl install "$phone" "$1"
xcrun simctl launch "$phone" "$id"
sleep 30
xcrun simctl io "$phone" screenshot "$2"
# Into a variable first: a pipe into "grep -q" fails when grep is done early.
running=$(xcrun simctl spawn "$phone" launchctl list)
if [[ $running != *"$id"* ]]; then
  echo "::error::The app closed by itself."
  find ~/Library/Logs/DiagnosticReports -name 'Runner*' -exec head -c 6000 {} \;
  exit 1
fi
xcrun simctl shutdown "$phone"
