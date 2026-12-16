#!/bin/bash
# Puts the Flutter named in flutter.version into DIR with the framework patch applied, for the Dart checks.
# Prints FLUTTER=... and DART=... on stdout (CI appends them to $GITHUB_ENV); everything else goes to stderr.
# A folder already at that version is reused: its packages are reset and patched again.
#   scripts/flutter-checkout.sh "$RUNNER_TOOL_CACHE/flutter-winphone"
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
want="$(tr -d '[:space:]' < "$repo/flutter.version")"
dir="$1/$want"
patch="$repo/tools/flutter-winphone/patches/flutter-framework.patch"
{
  if [ ! -d "$dir/.git" ]; then
    rm -rf "$dir"
    if [[ "$want" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
      git -c core.longpaths=true clone --quiet --depth 1 --branch "$want" https://github.com/flutter/flutter.git "$dir"
    else
      # A commit needs the history around it, or the Flutter tool cannot tell its own version.
      git -c core.longpaths=true clone --quiet --filter=blob:none --no-checkout https://github.com/flutter/flutter.git "$dir"
      git -C "$dir" -c core.longpaths=true checkout --quiet "$want"
    fi
  fi
  git -C "$dir" checkout --quiet -- packages
  git -C "$dir" clean -fdq packages
  tr -d '\r' < "$patch" | git -C "$dir" apply -
  # The tool's snapshot is keyed on the git revision alone, so a changed patch to flutter_tools needs a rebuild.
  sum="$(tr -d '\r' < "$patch" | sha256sum | cut -d' ' -f1)"
  if [ "$(cat "$dir/bin/cache/winphone-patch.sha256" 2>/dev/null)" != "$sum" ]; then
    rm -f "$dir/bin/cache/flutter_tools.stamp"
    mkdir -p "$dir/bin/cache" && echo "$sum" > "$dir/bin/cache/winphone-patch.sha256"
  fi
  "$dir/bin/flutter" config --no-analytics --no-cli-animations >/dev/null
  "$dir/bin/dart" --disable-analytics >/dev/null
  echo "Flutter $want at $dir, framework patch applied"
} >&2
echo "FLUTTER=$dir/bin/flutter"
echo "DART=$dir/bin/dart"
