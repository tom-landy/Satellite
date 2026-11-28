#!/bin/sh
# Bumps the minor version by one step (0.1 -> 0.2, 1.0 -> 1.1),
# and bumps CURRENT_PROJECT_VERSION by one. Run before each update:
#   tools/bump-version.sh
set -e
cd "$(dirname "$0")/.."
P=Satellite.xcodeproj/project.pbxproj
current=$(grep -m1 -o 'MARKETING_VERSION = [0-9][0-9]*\.[0-9][0-9]*;' "$P" | grep -o '[0-9][0-9]*\.[0-9][0-9]*')
major=${current%%.*}
minor=${current#*.}
next_minor=$((minor + 1))
build=$(grep -m1 -o 'CURRENT_PROJECT_VERSION = [0-9][0-9]*;' "$P" | grep -o '[0-9][0-9]*')
next_build=$((build + 1))
sed -i.bak "s/MARKETING_VERSION = $major\.$minor;/MARKETING_VERSION = $major.$next_minor;/g; s/CURRENT_PROJECT_VERSION = $build;/CURRENT_PROJECT_VERSION = $next_build;/g" "$P"
rm -f "$P.bak"
echo "$major.$minor ($build) -> $major.$next_minor ($next_build)"
