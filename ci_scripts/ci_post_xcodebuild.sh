#!/bin/sh
# Runs in Xcode Cloud after archiving to populate TestFlight's "What to Test" notes
# from recent git commits automatically.
set -eu

if [ "${CI_XCODEBUILD_ACTION:-}" != "archive" ]; then
  exit 0
fi

REPO="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/.." && pwd)}"
NOTES_DIR="$REPO/TestFlight"
mkdir -p "$NOTES_DIR"

NOTES=$(git -C "$REPO" log -n 8 --no-merges --pretty=format:"• %s" 2>/dev/null || echo "Latest Satellite build.")
printf "Recent changes:\n\n%s\n" "$NOTES" > "$NOTES_DIR/WhatToTest.en-GB.txt"
cp "$NOTES_DIR/WhatToTest.en-GB.txt" "$NOTES_DIR/WhatToTest.en-US.txt"
echo "Wrote TestFlight release notes:"
cat "$NOTES_DIR/WhatToTest.en-GB.txt"
