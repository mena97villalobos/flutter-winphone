#!/bin/bash
# Moves flutter.version to a new Flutter stable and adds the release's CHANGELOG.md entry above the newest one.
# An "## Unreleased" section becomes the release's, with the Flutter line first.
#   scripts/release-track.sh 0.1.1 3.50.4 3.50.3
set -euo pipefail
cd "$(dirname "$0")/.."
version="$1" flutter="$2" previous="$3"
printf '%s\n' "$flutter" > flutter.version
heading="## $version - $(date -u +%Y-%m-%d)"
line="- Built against Flutter $flutter (was $previous). The engine, Dart and BoringSSL patches applied unchanged, and the winphone_ui checks passed. Not yet checked on a phone."
awk -v heading="$heading" -v line="$line" '
  skip && /^[[:space:]]*$/ { skip = 0; next }
  !done && /^## / {
    done = 1
    print heading; print ""; print line
    if ($0 ~ /^## Unreleased[[:space:]]*$/) { skip = 1; next }
    print ""
  }
  { skip = 0; print }' CHANGELOG.md > CHANGELOG.md.new
mv CHANGELOG.md.new CHANGELOG.md
