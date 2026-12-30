#!/usr/bin/env bash
# Checks that an APK is the app its flavor says it is, and above all that the
# test app can't reach the database with people's records.
# Usage: tool/check_apk.sh <uat|prod> <apk>
set -euo pipefail

production_database=habeat-mobile
case "$1" in
  uat) id=io.github.prokc.habeat.uat name='Habeat UAT' database=0 ;;
  prod) id=io.github.prokc.habeat name='Habeat' database=1 ;;
  *) echo "Unknown flavor: $1" >&2; exit 2 ;;
esac

aapt2=$(find "$ANDROID_HOME/build-tools" -name aapt2 | sort -V | tail -1)
about=$("$aapt2" dump badging "$2")
grep -E '^(package|application-label):' <<< "$about"
grep -qF "package: name='$id'" <<< "$about" || { echo "Wrong app ID" >&2; exit 1; }
grep -qxF "application-label:'$name'" <<< "$about" || { echo "Wrong name" >&2; exit 1; }

code=$(mktemp -d)
trap 'rm -rf "$code"' EXIT
unzip -q "$2" 'lib/*/libapp.so' -d "$code"
for file in "$code"/lib/*/libapp.so; do
  found=0
  if grep -qaF "$production_database" "$file"; then found=1; fi
  if [ "$found" != "$database" ]; then
    echo "$file: production database found=$found, expected $database" >&2
    exit 1
  fi
done
echo "This is $name, as it should be."
