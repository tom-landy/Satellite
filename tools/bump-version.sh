#!/bin/sh
# Bumps the minor version by one step (0.4 -> 0.5, 1.0 -> 1.1, 1.0.1 -> 1.1)
# and bumps CURRENT_PROJECT_VERSION by one. Run before each update:
#   tools/bump-version.sh
# For a patch release (1.0 -> 1.0.1), edit MARKETING_VERSION by hand and still bump the build.
set -e
cd "$(dirname "$0")/.."
P=Satellite.xcodeproj/project.pbxproj
current=$(grep -m1 -o 'MARKETING_VERSION = [0-9][0-9.]*;' "$P" | grep -o '[0-9][0-9.]*[0-9]')
major=${current%%.*}
rest=${current#*.}
minor=${rest%%.*}
next="$major.$((minor + 1))"
build=$(grep -m1 -o 'CURRENT_PROJECT_VERSION = [0-9][0-9]*;' "$P" | grep -o '[0-9][0-9]*')
next_build=$((build + 1))
sed -i.bak "s/MARKETING_VERSION = $current;/MARKETING_VERSION = $next;/g; s/CURRENT_PROJECT_VERSION = $build;/CURRENT_PROJECT_VERSION = $next_build;/g" "$P"
rm -f "$P.bak"
echo "$current ($build) -> $next ($next_build)"
