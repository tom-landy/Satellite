#!/bin/sh
# Runs in Xcode Cloud right after cloning the repo, before building or archiving.
# Fails fast if any FeedKit offline test breaks.
set -eu

REPO="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/.." && pwd)}"
BIN="${TMPDIR:-/tmp}/feedtest"

echo "Running FeedKit offline tests..."
swiftc "$REPO"/Satellite/FeedKit/*.swift "$REPO/tools/feedtest/main.swift" -o "$BIN"
"$BIN" "$REPO/tools/feedtest/fixtures"
