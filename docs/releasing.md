# CI and releases

The repository has two workflows. `ci.yml` checks winphone_ui on every push to `main` and every pull request that touches it. `release.yml` builds the phone engines and the runner template on a self-hosted Windows runner and publishes them as a GitHub release, either for a tag or on its own when Flutter ships a new stable release. `.github/RUNNERS.md` says where each job runs and why.

## What a release holds

Each release has two files:

- `flutter-winphone-<version>-engine.zip`: `engine/win_release_arm` (`flutter_engine.dll`, `icudtl.dat`, `clang_x86/gen_snapshot.exe`), `engine/win_debug_arm` (`flutter_engine.dll`, `icudtl.dat`), `runner/` (the runner template that builds repackage), `licenses/` (the engine's third-party license file, this repository's `LICENSE` and `THIRD_PARTY_NOTICES.md`) and a `manifest.json`.
- `manifest.json`: the release's version, the Flutter version and commit it was built from, the SHA-256 of the four patches, of every file in the zip and of the zip itself.

`flutter-winphone setup` downloads both with `gh`, checks the hashes, refuses a release built for a Flutter other than the one in `flutter.version`, and puts the engines into the Flutter checkout's `engine\src\out` and the runner template where builds look for it.

## Checks before a push

```sh
FLUTTER=D:/src/flutter/bin/flutter.bat DART=D:/src/flutter/bin/dart.bat scripts/check.sh
```

`scripts/check.sh` is what CI runs: `flutter analyze`, `dart format` at 120 columns, winphone_ui's tests plain and with `flutter.windows_phone=true`, and the gallery's tests. It needs a Flutter with the framework patch. `scripts/flutter-checkout.sh <folder>` makes one from `flutter.version`, as CI does. Run `actionlint` after changing a workflow.

## Cutting a release by hand

1. Add a `## <version> - <date>` section to `CHANGELOG.md` and push it to `main`. Versions follow `vMAJOR.MINOR.PATCH`, each part 0 to 999; major 0 means the tool is still being tested, and only the owner moves it to 1.0.0.
2. Make sure the commit's `ci.yml` run passed: `gh run list --commit <sha> --workflow ci.yml`.
3. Tag it and push the tag: `git tag -a v0.1.1 -m "Release 0.1.1"` then `git push origin v0.1.1`.

`release.yml` then checks that the tag is on `main` and has a CHANGELOG section, builds, and publishes the release with that section as its notes. It never moves a tag.

## The weekly Flutter update

Every Sunday at 08:00 UTC, and whenever it is started by hand from the Actions tab, `release.yml` asks GitHub for Flutter's newest stable tag. When it is newer than `flutter.version`:

1. `scripts/release-plan.sh` picks the next version: a new Flutter minor or major raises the minor (0.1.3 to 0.2.0), a Flutter patch raises the patch (0.1.0 to 0.1.1).
2. `scripts/release-track.sh` writes the new Flutter into `flutter.version` and adds a CHANGELOG section that says so.
3. `scripts/release-build.ps1` moves the runner's own Flutter checkout (`-FlutterRoot`) to that Flutter, syncs it, applies the engine, Dart, BoringSSL and framework patches unchanged, builds both engines, runs `scripts/check.sh`, builds the gallery to make the runner template, and zips the result.
4. If every step passed, the job commits, tags the new version on `main`, pushes both and publishes the release.

If any step fails, nothing is committed or released and the job opens an issue named "Moving to Flutter <version> failed" (one per Flutter version). The patches then need porting by hand (docs/engine.md), and the release goes out with a tag as above. Nobody checks a weekly release on a phone before it is published, and its CHANGELOG section says so.

The planner does nothing until a `v*` tag exists. Releases up to 0.1.1 were built before this repository went public, in the private repository that `release.yml` runs in (`.github/RUNNERS.md`).

## The public repository

Releases are built in the private repository `flutter-winphone-build`, which has the history and the Windows runner, and published in the public `flutter-winphone`. After a release is built, the `publish` job of `release.yml` runs `scripts/release-publish.sh`, which:

1. stops if the public repository already has the tag;
2. runs `scripts/public-check.sh`, which fails when a file names private machines, addresses or services;
3. makes the public tree the build repository's tree at the release commit, without `release.yml`, as one new commit;
4. tags it `v<version>`, pushes `main` and the tag, and creates the GitHub release with the zip, `manifest.json` and the CHANGELOG section.

The public repository never gets the private history, and it has no workflow that can reach a self-hosted runner. `flutter-winphone setup` fetches its engines from the public repository's releases.

## Time

A CI run takes a few minutes: cloning Flutter and building its tool take most of it, and the checks about a minute and a half. A release for a Flutter that is already built took 3 minutes (v0.1.1). One that moves to a new Flutter adds about 18 minutes of sync and about 40 of engine builds (docs/engine.md, "How long it takes"), inside the job's 120-minute limit.
