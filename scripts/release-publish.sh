#!/bin/bash
# Publishes one release in the public repository: its tree becomes the build repository's tree at the release
# commit (one new commit, nothing of the private history), tagged vVERSION, with the release files attached.
#   scripts/release-publish.sh 0.2.0 <build checkout> <folder with the zip, manifest.json and notes.md> owner/repo
# GH_TOKEN must be allowed to push contents and workflows to owner/repo. It never moves or replaces a tag.
set -euo pipefail
version="$1" build="$(cd "$2" && pwd)" dist="$(cd "$3" && pwd)" repo="$4"
: "${GH_TOKEN:?GH_TOKEN must be set}"
tag="v$version"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

if gh api "repos/$repo/git/ref/tags/$tag" > /dev/null 2>&1; then
    echo "::error::$repo already has $tag; tags are never moved." >&2
    exit 1
fi

"$build/scripts/public-check.sh" "$build"

auth="$(printf 'x-access-token:%s' "$GH_TOKEN" | base64 -w0)"
git -c http.extraheader="AUTHORIZATION: basic $auth" clone -q "https://github.com/$repo.git" "$work/public"
cd "$work/public"
git rm -rq --ignore-unmatch .
# git archive keeps the executable bits. release.yml and the check's list of private names stay in the build
# repository.
git -C "$build" archive HEAD | tar -x -C .
rm -f .github/workflows/release.yml scripts/public-check.sh
git add -A
git -C "$build" ls-files -s | awk '$1 == "100755" { print $4 }' | while read -r file; do
    [ -e "$file" ] && git update-index --chmod=+x "$file"
done
export GIT_AUTHOR_NAME=mena97villalobos GIT_COMMITTER_NAME=mena97villalobos
export GIT_AUTHOR_EMAIL=23484780+mena97villalobos@users.noreply.github.com
export GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"
export TZ=UTC
if git diff --cached --quiet; then
    echo "The public tree already matches the release."
else
    git commit -q -m "Release $version"
fi
git tag -a "$tag" -m "Release $version"
git -c http.extraheader="AUTHORIZATION: basic $auth" push -q origin HEAD:main "$tag"

gh release create "$tag" -R "$repo" --verify-tag --title "flutter-winphone $version" --notes-file "$dist/notes.md" \
    "$dist/flutter-winphone-$version-engine.zip" "$dist/manifest.json"
echo "Published $tag in $repo."
