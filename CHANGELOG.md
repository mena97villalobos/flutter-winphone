# Changelog

Each release's section is also its GitHub release notes. Versions follow `vMAJOR.MINOR.PATCH`; major 0 means the tool is still being tested. A release built by the weekly Flutter update says so and has not been checked on a phone.

## Unreleased

## 0.2.1 - 2026-12-16

The first release published in the public repository `mena97villalobos/flutter-winphone`. It holds everything in 0.2.0 (see that section of CHANGELOG.md) and fixes the step that publishes there, which stopped before pushing. The v0.2.0 release exists only in the private build repository.

## 0.2.0 - 2026-12-16

Built against Flutter 3.50.3 (stable). Not published in the public repository: its publish step failed.

- The repository has a license: BSD 3-Clause (`LICENSE`). `THIRD_PARTY_NOTICES.md` names the upstream project and license of each patch, and each release zip carries the engine's third-party license file under `licenses/`.
- `-Remote` test builds answer on port 8820 only to paths that start with a token chosen for each build. `smoke-check.ps1` now takes `-Project <folder>` and reads the token from `build\lumia\remote-token.txt`.
- `-Define` refuses values with `& | < > ^ % " !` or a line break, which `cmd.exe` would run or expand when it starts `flutter.bat`.
- `flutter-winphone setup` makes the signing certificate's private key non-exportable.
- `ci.yml` runs on GitHub's runners only, so a pull request from a fork never reaches a self-hosted machine.
- `flutter-winphone icons` makes an app's Start tiles, app list icon and splash screen from one image named in `pubspec.yaml`, and every build packs them in place of the placeholder icons (tools/flutter-winphone/README.md, "App icons").
- winphone_ui: a tilted list item no longer throws when it is removed while a finger is on it.
- Release builds take their package version from `pubspec.yaml`: `1.4.2+7` becomes `1.4.2.0`, each part 0 to 999. Debug builds and projects without `version:` keep the time-based `1.<day>.<seconds / 2>.0`. Windows does not install an older version over a newer one, and every app installed before this change has a time-based version such as `1.345.40000.0`, so its first versioned release needs `flutter-winphone install -Reinstall` (or `run -Reinstall`), which removes the app and its data first. Without it, `install` stops and names both versions (tools/flutter-winphone/README.md, "Version and capabilities").
- `flutter_winphone: capabilities: [packageManagement]` in `pubspec.yaml` adds that restricted capability to the manifest in both packaging paths. Apps without the key get none, even from a runner template that had it.
- `build` and `run` take `-Define NAME=value`, passed to the Dart compile like `--dart-define`. `-Define A=1,B=2` gives two values through `flutter-winphone.cmd` too, and `run -Debug` passes them to `flutter attach` so a hot restart keeps them.
- `FLUTTER_WINPHONE_CERTIFICATE` signs a build with another certificate from the current user's store without changing the saved one, so one app can have its own publisher.
- `winphone_install`, a new package: `install`, `selfUpdate`, `find`, `listSideloaded`, `launchFile`, `toDownloads`, `openFiles` and an install progress stream, over the runner's `lumia/install` channels. On a Lumia 920 an install took about 3 s, timeouts cancel the install, the sideloaded count matched Device Portal's, and `openFiles` opened File Explorer. `selfUpdate` installed the new version in about 6.5 s, but the app was closed and did not start again (its README).
- winphone_ui: `WinPhoneProgressBar` (4 px accent fill on a 10 percent foreground track) and `WinPhoneProgressDots` (five 4 px accent squares with the WP8.1 timing, one painter in a RepaintBoundary).
- winphone_ui: `WinPhoneMessageDialog` and `showWinPhoneMessageDialog`, message box content for `WinPhoneSwivelRoute`: title Semibold 32, body 20, one button at the left or several sharing the width.
- winphone_ui: `WinPhoneGlyph.settings` and `WinPhoneGlyph.download`, and `WinPhoneListItem.subtitleSpan` for a styled second line.
- winphone_ui: the light theme's subtle color is #99000000 instead of S31's #66000000, for 5.7:1 contrast on white instead of 2.8:1.

## 0.1.1 - 2026-12-12

The first published release. It holds everything in 0.1.0 (see that section of CHANGELOG.md for the features and known limits) and fixes the release workflow, which could not start its shell on the Windows runner. The v0.1.0 tag has no release files.

## 0.1.0 - 2026-12-12

Built against Flutter 3.50.3 (stable). Not published: its tag has no release files.

### Setup

- `flutter-winphone setup -FlutterRoot <folder> -WindowsPhonePlatform` clones Flutter at the pinned version when the folder is empty, and fetches the phone's release and debug engines and the runner template from this release, checked against its manifest. A PC no longer needs Visual Studio 2015 or an engine build to start.
- `flutter.version` names the Flutter the tool is made for.

### Building and running

- Release builds (Dart compiled ahead of time for 32-bit ARM) and debug builds with hot reload, installed over USB with `flutter-winphone run`, or from an IDE as the custom device `winphone`.
- `TargetPlatform.windowsPhone` through a patched framework and patched `material_ui`, `cupertino_ui` and `flutter_secure_storage`.
- The runner answers the clipboard, text input with the phone keyboard and `SystemChrome.setPreferredOrientations`.
- Plugins that work: `path_provider`, `shared_preferences`, `url_launcher`, `share_plus`, `device_info_plus`, `flutter_secure_storage`, `sqlite3`, `package_info_plus`, `wakelock_plus`, `battery_plus`, `connectivity_plus` and `geolocator` (docs/how-it-works.md, "Plugins").

### winphone_ui

- Widgets with the Windows Phone look, from primary sources: theme and accents, type ramp, tilt, buttons, check box, toggle switch, text box with selection handles and a copy and paste menu, list items, app bars (minimized and side), pivot (wrapping), panorama and hub with a native background, turnstile, feathered turnstile, swivel and slide transitions.

### Engine

- Skia's 8-bit raster pipeline stays on for 32-bit ARM Windows, and frames are drawn in the heap and copied to the GPU. On a Lumia 920 that halved the time to draw a frame under a full-screen translucent layer.
- The engine, Dart and BoringSSL patches are ported from Flutter master to 3.50.3. The debug engine starts its VM service from its own snapshot, so debug builds no longer ship `vmservice_snapshot.dill`.
- The Flutter tool's patch also stops 3.50.3 from crashing on Windows when an Android Studio settings folder has no `.home` file.

### Known limits

- Software rendering only: no GPU drawing, no Impeller, no platform views.
- One finger at a time; no haptics or accessibility.
- Windows 10 Mobile only. The Lumia 1020 on Windows Phone 8.1 cannot run the engine.
- The phone takes 20 sideloaded apps.
- HTTPS trusts the roots in the phone's certificate stores, through BoringSSL as Dart does on desktop. Dart 3.14 has no CryptoAPI chain check, so a server that leaves out an intermediate certificate fails, and the 920's stores hold 18 roots.
- Speed on a Lumia 920: a full-screen list scrolls at 44-57 ms of raster a frame, within the spread of the master engine the tool was first built on (36-79 ms in the same session). winphone_ui's pivot swipes keep up with the screen (19 ms between frames), but its page turns come about 45 ms apart.
