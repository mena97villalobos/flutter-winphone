# A `windowsPhone` TargetPlatform: patches and what they cost

How the phone gets its own platform: a new `TargetPlatform.windowsPhone` in a patched Flutter framework, chosen at compile time by `--dart-define=flutter.windows_phone=true`. Written 2026-12-10 against Flutter 329a0a9f, material_ui 1.13.0 and cupertino_ui 1.1.8.

## Read this first

`flutter-winphone setup -WindowsPhonePlatform` applies the framework patch to the Flutter checkout it records. While it is applied, every app that uses `material_ui` or `cupertino_ui` from pub fails to compile, with or without the define. The unchanged `counter_app` built without the define gave 84 errors, all "TargetPlatform is not exhaustively matched" in `material_ui` and `cupertino_ui` [verified: build log, 2026-12-10]. This also hits `tools/flutter-lumia/flutter-lumia.ps1` builds on the same checkout. Such an app needs the patched copies (below) or the framework patch removed:

```sh
cd <flutter checkout>
git apply -R <this repository>/tools/flutter-winphone/patches/flutter-framework.patch
```

That command touches only `packages/`, so the engine changes in the checkout stay as they are.

## Files

| File | What it is |
|---|---|
| `flutter-framework.patch` | `git diff -- packages` on the release in `flutter.version` (3.50.3 since 2026-12-11; written against master 329a0a9f, where it applied unchanged): the framework, `flutter_test`, one line in `flutter_tools` plus a fix for an Android Studio folder without a `.home` file, which crashes 3.50.3's tool on Windows, one example in `integration_test`. No `engine/` files. |
| `material_ui-1.13.0.patch` | Diff against the pub release, paths relative to the package root |
| `cupertino_ui-1.1.8.patch` | The same for `cupertino_ui` |
| `../platform_check/` | A small app and widget test that print the platform an app sees |
| `../fix_switches.py` | Adds `windowsPhone` next to `android` in each switch an analyze log reports |
| `../cfe_to_analyze.py` | Turns frontend-server errors into that log, for packages the analyzer cannot open in place |

## Applying them

`flutter-winphone setup -WindowsPhonePlatform` does these steps. By hand, they are:

```sh
# Framework, from a clean checkout at flutter.version (engine changes may stay)
# Then delete bin/cache/flutter_tools.stamp, so the tool rebuilds with its patched files
cd <flutter checkout>
git apply <this repository>/tools/flutter-winphone/patches/flutter-framework.patch

# Material and Cupertino: copy the pub release, never edit the pub cache
cp -r <pub cache>/hosted/pub.dev/material_ui-1.13.0 <packages>/
cp -r <pub cache>/hosted/pub.dev/cupertino_ui-1.1.8 <packages>/
cd <packages>/material_ui-1.13.0 && patch -p1 < .../patches/material_ui-1.13.0.patch
cd <packages>/cupertino_ui-1.1.8 && patch -p1 < .../patches/cupertino_ui-1.1.8.patch
```

An app then points at the copies with a `pubspec_overrides.yaml` next to its `pubspec.yaml`:

```yaml
dependency_overrides:
  material_ui:
    path: <packages>/material_ui-1.13.0
  cupertino_ui:
    path: <packages>/cupertino_ui-1.1.8
```

and builds with `flutter build bundle --debug --dart-define=flutter.windows_phone=true`. The release step in `flutter-lumia.ps1` calls the frontend server itself, so it also needs `-Dflutter.windows_phone=true` among that call's arguments. Nobody has changed that script yet (another agent owns it).

## What changed

### Choosing the platform

- `foundation/platform.dart`: `TargetPlatform.windowsPhone`, last in the enum, with a doc comment.
- `foundation/_platform_io.dart`: `const bool _kIsWindowsPhone = bool.fromEnvironment('flutter.windows_phone')`. When `Platform.isWindows` is true, `defaultTargetPlatform` returns `windowsPhone` if the define is set and `windows` if not. `Platform.isWindows` stays true, so `dart:io`, Windows plugin code and the plugin registrant are unchanged. Under `flutter test` (the `FLUTTER_TEST` branch, which returns `android` today) it returns `windowsPhone` when the define is set.
- `_platform_web.dart` is unchanged: a web build never reports `windowsPhone`.

Release builds fold `defaultTargetPlatform` to a constant. The getter carries `@pragma('vm:platform-const-if', !kDebugMode)`; in an AOT build the VM's unreachable code pass evaluates it with `VMConstantEvaluator`, which knows `Platform.operatingSystem` from `--target-os` and reads `bool.fromEnvironment` from the `-D` defines, and it throws "cannot evaluate to a constant" if it fails (`pkg/vm/lib/transformations/unreachable_code_elimination.dart`, `vm_constant_evaluator.dart`, `pkg/vm/lib/modular/transformations/pragma.dart` in the Dart SDK under `engine/src/flutter/third_party/dart`) [verified: source read]. Checks run on the PC, 2026-12-10:

- AOT: `platform_check` compiled with the same frontend server call as `flutter-lumia.ps1` (`--aot --tfa --target-os windows`), then the 920's `gen_snapshot` (`win_release_arm`). `platform_check` switches on `defaultTargetPlatform` and prints a different marker string in each case. With `-Dflutter.windows_phone=true` only `WPCHECK_WINDOWS_PHONE` is left in `app.so`; without it only `WPCHECK_WINDOWS` [verified: strings in the two `app.so` files]. The `.dill` files hold all three strings, since kernel keeps the source text, so only the `.so` shows the fold.
- Debug JIT: the debug `kernel_blob.bin` of `platform_check`, run in `flutter_tester.exe` without `FLUTTER_TEST`, printed `defaultTargetPlatform=windowsPhone` and `Theme.of(context).platform=windowsPhone` [verified: run output]. This goes through the `Platform.isWindows` branch.
- Widget test: `flutter test --dart-define=flutter.windows_phone=true` in `platform_check` passes and prints `windowsPhone` for both; without the define it prints `android` and passes [verified: test runs]. This goes through the `FLUTTER_TEST` branch.

### Behaviour

Every exhaustive switch on `TargetPlatform` now lists `windowsPhone` next to `android`, so the phone gets Android's scroll physics and overscroll, no desktop scrollbars, Material text selection controls and handles, the Android toolbar and magnifier, Android keyboard shortcuts, Android's page transition, haptics and click sounds, and Android typography. `fix_switches.py` added the case to each switch `flutter analyze` reported (for the two pub packages, each switch the frontend server reported), then `dart format` ran on the changed files.

| Where | Switches fixed |
|---|---|
| `packages/flutter/lib` | 152 reported by analyze |
| `packages/flutter/test` | 120 |
| `packages/flutter/examples/api` | 11 |
| `material_ui` 1.13.0 | 67 |
| `cupertino_ui` 1.1.8 | 17 |

Analyze finds only exhaustive switches. These sites compare with `==`, use a set, or have a default branch, and were changed by hand to act as on Android:

- `widgets/primary_scroll_controller.dart`: `windowsPhone` joins the mobile platforms, so a scroll view picks up the primary scroll controller as it does on Android.
- `widgets/editable_text.dart`: the obscured-text last-character preview, hiding the toolbar on rotation, and the share-before-select-all order of the toolbar.
- `widgets/selectable_region.dart`: hiding the toolbar on rotation, showing handles when a long press ends, and the toolbar order.
- `widgets/scrollbar.dart`: flinging the scrollbar thumb scrolls on, as on touch platforms.
- `material/page_transitions_theme.dart` (framework and `material_ui`): `windowsPhone` gets `PredictiveBackPageTransitionsBuilder` like Android. Without a back gesture it shows `FadeForwardsPageTransitionsBuilder`.
- `flutter_test`: `TargetPlatformVariant.mobile()` includes `windowsPhone`, and simulated key events use Windows key data, since the host is a Windows app.
- `flutter_tools/lib/src/resident_runner.dart`: `windowsPhone` joins the list the `o` key cycles through; `dev/bots/analyze.dart` checks that list against the enum. The tool snapshot does not rebuild on an uncommitted change, so this takes effect only after it is rebuilt.

These `== TargetPlatform.android` sites stay as they were, so the phone takes the non-Android path:

- `material/theme_data.dart` (framework and `material_ui`): the splash stays `InkRipple`. Android gets `InkSparkle`, which runs a fragment shader. Nobody has seen a runtime shader draw on the 920, and raster time already sets its frame rate (docs/how-it-works.md), so this is deliberate.
- `material/expansion_tile.dart`: the live-region announcement is a TalkBack workaround; the phone's host has no accessibility bridge yet.
- `rendering/view.dart` line 476: the system navigation bar colours are Android-only `SystemChrome` fields. The switch above it now also reads the bottom overlay style for `windowsPhone`; the navigation bar fields stay null.
- `widgets/editable_text.dart` line 5979 and `widgets/spell_check.dart`: composing-region handling for Android's `TextInputPlugin` and spell checker, which the phone's text input does not have.
- `widgets/semantics_debugger.dart`, `widgets/navigator.dart` (Android refocus delay) and `services/sensitive_content.dart` (Android 35 API): Android services.

### Android behaviour that may be wrong on a Windows Phone

Kept as Android, written down for later:

- Typography: `windowsPhone` gets Android's `blackMountainView` (Roboto). The phone has Segoe WP and no Roboto, so text falls back to the default font anyway. `Typography.blackRedmond` (Segoe UI) is the closer match.
- Overscroll: Android's stretch or glow. Windows Phone lists compress at the ends instead.
- Page transitions: Windows Phone's own is the turnstile.
- Platform calls Android makes and the phone's host does not answer yet: `SystemNavigator.setFrameworkHandlesBack`, `HapticFeedback.vibrate` and `selectionClick`, `SystemSound.play(click)`, and `Share.invoke` behind the toolbar's Share button, which is now shown for selected text. The host replies to unknown methods with an empty reply (docs/how-it-works.md), so none of these should hang, but none has run on the phone.

## Measurement: 16 apps compiled with the define

Copies of the 16 apps went to a scratch folder (`analysis_defaults` copied next to them for the path dependencies), and a script there ran `flutter pub get` and `flutter build bundle --debug --dart-define=flutter.windows_phone=true` in each, on the patched framework. Run (a) used `material_ui` and `cupertino_ui` from pub; every app resolved 1.13.0 and 1.1.8. Run (b) added the `pubspec_overrides.yaml` above. [verified: build logs, 2026-12-10]

| App | Stock (a) | Patched (b) | What broke in (a) | Other packages the app compiles (selection) |
|---|---|---|---|---|
| tour_app | fails | builds | material_ui 67, cupertino_ui 17 | shared_preferences, url_launcher |
| plugin_probe | builds | builds | nothing (no Material or Cupertino) | battery_plus, connectivity_plus, device_info_plus, flutter_secure_storage, geolocator, package_info_plus, share_plus 13, sqlite3, wakelock_plus |
| counter_app | fails | builds | material_ui 67, cupertino_ui 17 | cupertino_icons |
| animations | fails | builds | material_ui 67, cupertino_ui 17 | flutter_animate, go_router |
| asset_transformation | fails | builds | material_ui 67, cupertino_ui 17 | vector_graphics |
| background_isolate_channels | fails | builds | material_ui 67, cupertino_ui 17 | path_provider, shared_preferences, uuid |
| compass_app | fails | builds | material_ui 67, cupertino_ui 17 | cached_network_image, flutter_svg, go_router, google_fonts, provider, share_plus 10, shared_preferences |
| cupertino_gallery | fails | builds | material_ui 67, cupertino_ui 17 | |
| date_planner | fails | builds | cupertino_ui 17 | provider, uuid |
| form_app | fails | builds | material_ui 67, cupertino_ui 17 | go_router, http, english_words |
| material_3_demo | fails | builds | material_ui 67, cupertino_ui 17 | url_launcher |
| navigation_and_routing | fails | builds | material_ui 67, cupertino_ui 17 | adaptive_navigation, go_router, url_launcher |
| platform_design | fails | builds | material_ui 67, cupertino_ui 17 | english_words, flutter_lorem |
| simple_sdf | fails | builds | material_ui 67, cupertino_ui 17 | flutter_shaders |
| simple_shader | fails | builds | material_ui 67, cupertino_ui 17 | flutter_shaders |
| testing_app | fails | builds | material_ui 67, cupertino_ui 17 | go_router, provider |

Every error in (a) is "The type 'TargetPlatform' is not exhaustively matched by the switch cases since it doesn't match 'TargetPlatform.windowsPhone'", in `material_ui` or `cupertino_ui` and nowhere else. No app's own code and no other package failed to compile in either run. With the patched copies all 16 compile.

The default `build bundle` target is `android-arm`, but the Dart plugin registrant Flutter generates covers every platform, so each compile also took in the Windows Dart side of the plugins (`path_provider_windows`, `shared_preferences_windows`, `url_launcher_windows`, `flutter_secure_storage_windows`) [verified: `.dart_tool/flutter_build/dart_plugin_registrant.dart` of each app; inference from `flutter_tools/lib/src/compile.dart` L336-L342 that the debug compile includes it]. A second run of (b) with `--target-platform windows-x64` stopped before compiling, at "Unable to find suitable Visual Studio toolchain" in the build hooks step, which has nothing to do with the patch.

### Packages that compile but behave differently

Packages can also compile and then take a different path at run time. Of the 192 pub packages these apps resolve, four mention `TargetPlatform` in `lib/` [verified: script over each app's `package_config.json`]:

| Package | Use | Under `windowsPhone` |
|---|---|---|
| flutter_secure_storage 11.2.0 | an `if`/`else if` chain over `defaultTargetPlatform` picks the options, and the last branch throws | every read and write throws `UnsupportedError: unsupported_platform` before reaching the plugin. A test with the define shows it [verified: `flutter test`, 2026-12-10]. This plugin works on the 920 today (docs/how-it-works.md) |
| geolocator 14.2.0 | `== TargetPlatform.android` picks `AndroidSettings` | the generic `LocationSettings`, as on Windows today |
| flutter_secure_storage_platform_interface 2.1.1 | an iOS or macOS check | no change |
| url_launcher 6.3.3 | an iOS check | no change |

go_router, provider, adaptive_navigation, google_fonts, flutter_svg, cached_network_image and share_plus do not mention `TargetPlatform`. flutter_markdown is in none of the 16 apps, so it was not measured. Plugins pick their implementation with `Platform.isX`, which the define does not change.

Existing test suites change as well: `TargetPlatformVariant.all()` and `.mobile()` now add a `windowsPhone` variant.

## Fallback evaluation

The fallback, not built: leave the enum alone, have `defaultTargetPlatform` return `TargetPlatform.android` under the define, and export a `const bool kIsWindowsPhone = bool.fromEnvironment('flutter.windows_phone')` for apps and packages that want to differ.

For the fallback:

- No compile cost. In run (a) 15 of 16 apps failed, and all 1,193 of their errors (84 per app, 17 for date_planner) came from exhaustive switches in `material_ui` and `cupertino_ui`. With the fallback those switches stay exhaustive, so the pub releases work and nothing needs overrides.
- No package patches to keep up. `material_ui` and `cupertino_ui` now ship on pub apart from Flutter, so every release of either needs its patch redone and an app pinned to the patched version. `fix_switches.py` and `cfe_to_analyze.py` make that mechanical, but someone has to do it.
- The framework patch would touch 2 files instead of 113, and an SDK with it applied still builds every other app unchanged. The new enum breaks every Material or Cupertino app built from the patched SDK without the overrides, with or without the define.
- `flutter_secure_storage` would not throw, though it would hand Android options to its Windows implementation [inference: not tried].

Against the fallback:

- The owner chose a real platform (docs/how-it-works.md), and Flutter's own note on `defaultTargetPlatform` warns that a platform reported as another would be "stuck with that platform forever emulating the other" (packages/flutter/lib/src/foundation/platform.dart, at 329a0a9f).
- The phone would take every Android-only path this patch keeps it off: `InkSparkle` and its shader on a GPU whose raster time already sets the frame rate, the TalkBack workaround in `ExpansionTile`, `SensitiveContent.isSupported` calls, Android composing-region handling, the Android refocus delay in `Navigator`, Android options in `geolocator`.
- `dart:io` would say Windows while `TargetPlatform` says Android. Code that reads one and calls APIs for the other breaks in ways a compile does not show, and only packages that learn about `kIsWindowsPhone` can tell the phone apart.
- `ThemeData.platform` could not name the phone, so a Windows Phone style (now `winphone_ui`) needs its own switch outside the platform machinery.

Recommendation: keep the new enum value. The measured cost sits in exactly two packages, which the product has to ship patched anyway, and no other of the 192 packages failed to compile. The `flutter-winphone` CLI should pin the patched `material_ui` and `cupertino_ui` with an overrides file, and use its own Flutter SDK rather than one shared with ordinary builds, since a patched SDK cannot build stock Material apps. Expect a few runtime breaks like `flutter_secure_storage`, packages whose `if` chain over `TargetPlatform` ends in a throw; those need a small patch or an issue upstream each.

## Left to do

- `flutter-lumia.ps1`: pass `--dart-define=flutter.windows_phone=true` to the debug bundle, `-Dflutter.windows_phone=true` to the AOT frontend server call, and write the overrides file. Owned by another agent.
- Run any of this on the 920. Nothing here has run on the phone.
- Run the framework's own tests with the patch. Only `flutter analyze` ran (no issues in `flutter`, `flutter_test`, `flutter_driver`, `flutter_localizations`, `integration_test`). Tests that use `TargetPlatformVariant.all()` now also run as `windowsPhone` and some expectations will need it added.
- `flutter_secure_storage`: choose Windows options for `windowsPhone`.
- The host: answer `SystemNavigator.setFrameworkHandlesBack`, `HapticFeedback.*`, `SystemSound.play` and `Share.invoke`.
- Decide typography (Roboto now, Segoe closer), overscroll and the page transition for the phone.
- Rebuild the Flutter tool snapshot so the `o` key change takes effect.
- The doc comment on `PageTransitionsTheme`'s constructor was already out of date at 329a0a9f and still is.
