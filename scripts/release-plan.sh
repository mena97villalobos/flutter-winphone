#!/bin/bash
# Decides what one release.yml run does, and prints key=value lines for $GITHUB_OUTPUT:
#   mode     tag (build and publish the pushed tag), track (a newer Flutter stable: move to it, build, test,
#            commit, tag and publish), or none
#   version  the release's version name (1.2.3), empty for none
#   flutter  the Flutter to build against
#   previous the Flutter in flutter.version before a track run
# Reads EVENT, REF_TYPE and REF_NAME from the environment (release.yml sets them).
# A track run's version: a new Flutter minor or major raises the minor, a Flutter patch raises the patch.
# Try it locally: EVENT=schedule scripts/release-plan.sh
set -euo pipefail
cd "$(dirname "$0")/.."

part='(0|[1-9][0-9]{0,2})'
current="$(tr -d '[:space:]' < flutter.version)"
say() { printf 'mode=%s\nversion=%s\nflutter=%s\nprevious=%s\n' "$1" "$2" "$3" "$current"; exit 0; }

if [ "${EVENT:-}" = push ]; then
  if [ "${REF_TYPE:-}" != tag ] || ! printf '%s\n' "${REF_NAME:-}" | grep -qE "^v$part\.$part\.$part$"; then
    echo "::error::Release from a tag like v1.2.3 (each part 0 to 999, nothing else), not the ${REF_TYPE:-} ${REF_NAME:-}." >&2
    exit 1
  fi
  say tag "${REF_NAME#v}" "$current"
fi

latest="$(git ls-remote --tags --refs https://github.com/flutter/flutter.git 'refs/tags/*' |
  sed 's#.*refs/tags/##' | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1)"
[ -n "$latest" ] || { echo "::error::No Flutter stable tag found." >&2; exit 1; }
if [ "$latest" = "$current" ]; then echo "Flutter $current is the newest stable; nothing to do." >&2; say none "" "$current"; fi

newest="$(git tag --list 'v*' --sort=-v:refname | grep -E "^v$part\.$part\.$part$" | head -1 || true)"
if [ -z "$newest" ]; then echo "No release tag yet; the first release is tagged by hand." >&2; say none "" "$latest"; fi

v="${newest#v}"; major="${v%%.*}"; rest="${v#*.}"; minor="${rest%%.*}"; patch="${rest#*.}"
if [[ "$current" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && [ "${current%.*}" = "${latest%.*}" ]; then
  next="$major.$minor.$((patch + 1))"
else
  next="$major.$((minor + 1)).0"
fi
echo "Flutter $latest is out (pinned: $current); next release $next." >&2
say track "$next" "$latest"
