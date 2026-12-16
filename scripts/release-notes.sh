#!/bin/bash
# Prints the CHANGELOG.md section of one version (the lines under "## 1.2.3 ..." up to the next "## "),
# and fails when there is none, so no release goes out without notes.
#   scripts/release-notes.sh 0.1.0
set -euo pipefail
cd "$(dirname "$0")/.."
notes="$(awk -v v="$1" '
  /^## / { if (found) exit; split($0, w, " "); if (w[2] == v || w[2] == "[" v "]") { found = 1; next } }
  found { print }
' CHANGELOG.md)"
[ -n "$(printf '%s' "$notes" | tr -d '[:space:]')" ] || { echo "::error::CHANGELOG.md has no section for $1." >&2; exit 1; }
printf '%s\n' "$notes"
