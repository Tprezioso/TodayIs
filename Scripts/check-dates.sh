#!/bin/sh
# Compares the app's holiday dates with Apple's US holiday calendar. Run it once a year.
#   Scripts/check-dates.sh
# Prints the result, and fails if there is a difference that isn't already explained.
set -e
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

curl -fsSL -m 30 -o "$work/apple.download" https://calendars.icloud.com/holidays/us_en-us.ics
# Apple sends the file compressed.
gunzip -c < "$work/apple.download" > "$work/apple.ics" 2>/dev/null || cp "$work/apple.download" "$work/apple.ics"

# Uses the app's own date code, so there is no second copy to keep up to date.
swiftc -parse-as-library -o "$work/check" Scripts/CheckDates.swift TodayIs/Model/Holiday.swift
"$work/check" "$work/apple.ics" TodayIs/Model/holidays.json
