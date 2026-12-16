# How a Flutter project becomes a phone app

Each Flutter project becomes its own Windows 10 Mobile app. The app is a prebuilt C++ runner, `apps/FlutterRunnerUwp`, that hosts Flutter's engine (`flutter_engine.dll`, built for 32-bit ARM with the software renderer, see engine.md), plus the project's assets and its compiled Dart code. `flutter-winphone` runs `tools/flutter-lumia/flutter-lumia.ps1` for every build, and the runner does the rest on the phone. Everything below was checked on a Lumia 920 with Windows 10 Mobile build 10586 unless it says otherwise.

## The pipeline

`flutter-lumia.ps1 -Project <folder>` (or `flutter-winphone build` and `run`) writes its log to `<project>\build\lumia\build.log` and takes these steps:

1. `flutter pub get`. When the Flutter checkout has the `windowsPhone` patch, the script then writes `pubspec_overrides.yaml` to use the patched packages the project resolves ("TargetPlatform.windowsPhone" below) and runs `pub get` again. It refuses to change an overrides file it did not write.
2. The entry point: `winphone\main.dart` in a project set up with `flutter-winphone create`, otherwise `build\lumia\lumia_main.dart`. It is generated from `lumia_main.dart.in` and wraps the app's `main` to swap in phone versions of some plugins before the app runs. Each section of the template sits between `//@if <package>` and `//@end` (`<package>@<major>` also checks the major version) and is kept only when the project uses that package. After the build the script warns about every plugin with Windows code that no section covers.
3. `flutter build bundle --debug -t <entry point>` for the assets and, for the debug engine, the app's kernel. The bundle is built for the default target: a `windows-x64` bundle runs package build hooks that look for a Visual Studio C++ toolchain. The assets are the same either way, and the plugin registrant picks each plugin's Windows code at run time.
4. For the release engine, the frontend server call that `flutter assemble` makes for a Windows release build (`--aot --tfa --target-os windows`, with the plugin registrant passed through `--source`), then the engine build's ARM `gen_snapshot` with `--snapshot-kind=app-aot-elf`, which writes a 32-bit ARM ELF `app.so`.
5. The package's files: `flutter_assets` with the bundle, then `kernel_blob.bin` and `vmservice_snapshot.dill` for debug or `app.so` for release; `flutter_engine.dll` and `icudtl.dat`. A debug build also gets `winphone-vm-service.txt` (the VM service's auth code and route), and a debug build or a release build with `-Logs` gets `winphone-log.txt` (the log token and route).
6. The manifest: identity `FlutterLumia.<name>`, the project's name in the app list, a version, a product id hashed from the identity, and the signing certificate's subject as publisher. A release build's version is the pubspec's `MAJOR.MINOR.PATCH.0`; a debug build, or a project with no `version:`, gets `1.<days since 2026-01-01>.<seconds of the day / 2>.0`, which rises every 2 s so each build can replace the last. Only an app that uses `geolocator` gets the `location` capability, since the phone asks the user for it, and only an app whose pubspec has `flutter_winphone: capabilities: [packageManagement]` gets that restricted capability. `winphone-manifest.ps1` writes the version and the capabilities for both packaging paths.
7. Packaging. With a runner template (the default), the script copies the template (the runner's exe, winmd, compiled XAML pages, logos and manifest), adds the engine and assets, edits the manifest, and rebuilds `resources.pri` with `makepri` and the package with `makeappx`, so Visual Studio is not needed. `makepri` gets the qualifiers Visual Studio uses; with its own defaults the install fails with `0x80073B0C`. Without a template, or with `-Packager MSBuild` or `-Remote`, Visual Studio 2015's MSBuild builds the runner, and a plain build saves the template to `%LOCALAPPDATA%\flutter-winphone\runner`. The script warns when the runner's sources are newer than the template. Both ways, the PNGs in the project's `winphone\Assets` (written by `flutter-winphone icons`) replace the runner's placeholder logos of the same names. For MSBuild they are copied into `apps/FlutterRunnerUwp/Assets` for the build and the placeholders put back afterwards, and the saved template always gets the placeholders.
8. `signtool` with the certificate `flutter-winphone setup` made (`CN=flutter-winphone developer`, self-signed, in the current user's store). Developer mode installs it without a trusted root. A new certificate makes every app a new package.
9. `WinAppDeployCmd update` over USB, or `WinAppDeployCmd install` the first time (`winphone-deploy.ps1`). Only the 10.0.14393 `WinAppDeployCmd` works against the phone; the 10.0.26100 copies fail. Before deploying, the script reads the installed version from Device Portal and stops when it is higher than the build's, since Windows refuses a downgrade (`0x80073D06`, after about 20 s) and a different package of the same version (`0x80073CFB`). `-Reinstall` removes the installed copy first, with its data. `flutter-winphone install` passes the VCLibs 14.0 framework package as a dependency when the phone lacks it. `run` starts the app through Device Portal.

`flutter-winphone run` took 76 s for a release build of a new `flutter create` app and 90 s for a debug build.

`-RenderScale 0.25` to `1` has Flutter draw at that fraction of the screen's resolution. `-Remote` builds in a test server on port 8820 that `smoke-check.ps1 -Project <folder>` drives with taps, typing and back. Anyone on the phone's Wi-Fi can reach the port, so the server answers only paths that start with a token chosen for each build (`build\lumia\remote-token.txt`); it can still read the app's local files, so use it for test apps only.

## The runner

`apps/FlutterRunnerUwp` is a C++/CX XAML app whose page holds one full-screen `SwapChainPanel` over an `Image`. The swap chain has premultiplied alpha, so the image shows where the app leaves its frame clear. winphone_ui's panorama loads, places and hides the image on the `winphone/background` channel. It compiles host code shared with the test app: `apps/ThumbTestUwp/FlutterHost.cpp` (the engine), `FramePresenter.cpp` (the swap chain and touch scaling) and `RemoteControl.cpp` (the test server), and `apps/a32-shared/A32Jit.cpp`, whose `A32FindModule` finds `kernelbase.dll` so the host can call functions the 10586 SDK does not declare for store apps, such as `SetEnvironmentVariableW`.

### Engine and frames

`FlutterHost` loads `flutter_engine.dll` with `LoadPackagedLibrary`, gets its functions through `FlutterEngineGetProcAddresses` and runs it with the `kSoftware` renderer and a platform task runner of its own. A release build passes `app.so` through `FlutterEngineCreateAOTData`; a debug build runs `kernel_blob.bin` on the JIT.

Frames go through the embedder's compositor. Skia draws each frame into a backing store in the heap; the present callback copies it into a dynamic Direct3D 11 texture mapped with `WRITE_DISCARD` and has the GPU copy that to the back buffer. Drawing straight into the mapped texture saves the copy but made translucent layers far slower, since blending reads the frame back (docs/engine.md, "Skia's 8-bit pipeline"). The host sends no vsync callback, so the engine paces frames itself.

Before the engine starts, the runner sets `FLUTTER_LUMIA_LOCAL` and `FLUTTER_LUMIA_TEMP` (the app's local and temporary folders, for `path_provider`), `FLUTTER_WINDOWS_PHONE`, and in debug builds `DART_VM_SERVICE_AUTH_CODE`. Flutter runs until the app closes; the runner never calls `FlutterEngineShutdown`.

### View, rotation and touch

`TryEnterFullScreenMode` hides the status bar. The view size is the panel's size times `RawPixelsPerViewPixel`: 768x1280 at pixel ratio 2.25 on the 920. When the phone turns, the panel's new size goes to the engine as new window metrics and the swap chain takes the new frame size. Rotation was checked through the test server's orientation route. The runner sets no rotation lock of its own and clears any left from an earlier run at launch, and it maps `SystemChrome.setPreferredOrientations` to `AutoRotationPreferences`: on the 920 a landscape lock gave a 1280x768 view, a portrait lock 768x1280, and an empty list freed the screen [verified: probe app, 2026-12-11]. The owner turned the phone by hand once before that change and the tour app did not turn; nobody has tried since, and whether the phone's rotation lock was on is not known.

Touches on the panel are scaled to the engine's pixels and sent with `FlutterEngineSendPointerEvent` as touch events. One finger only: the presenter passes no finger ids, so a down while another finger is down is dropped.

### Platform messages

The host answers every platform message, since an unanswered one leaves a Dart future waiting forever.

| Channel | Direction | What the host does |
|---|---|---|
| `flutter/navigation` | to the app | `popRoute` when the back button is pressed |
| `flutter/platform` | from the app | `SystemNavigator.pop` closes the app; `Clipboard.setData`, `getData` and `hasStrings` use the Windows clipboard; `SystemChrome.setPreferredOrientations` sets the rotation preference; other methods get `[null]` |
| `flutter/lifecycle` | to the app | `resumed` and `paused` on start, suspend and resume |
| `flutter/settings` | to the app | text scale, 24-hour clock, light or dark theme |
| locales | to the app | `FlutterEngineUpdateLocales` with the phone's first language |
| `flutter/textinput` | both | text input, below |
| plugin channels | from the app | the runner's own answers ("Plugins") |
| `lumia/install`, `lumia/install/progress` | from the app | package installs, `find`, the sideloaded count, Downloads and File Explorer for `winphone_install` (its README has the contract and the phone results) |
| others | from the app | an empty reply |

Not done: haptics, hardware keys and accessibility. `SystemNavigator.setFrameworkHandlesBack`, `HapticFeedback`, `SystemSound.play` and `Share.invoke` are `flutter/platform` methods, so they get `[null]` and should not hang; none has been tried on the phone.

### Text input and the keyboard

A hidden XAML `TextBox` holds the text being edited. `TextInput.setClient` clears it and sets its input scope from the field's keyboard type (and `AcceptsReturn` for multiline fields), `setEditingState` copies the framework's text and selection into it, and `show` focuses it and calls `InputPane.TryShow`. The box's `TextChanged` and `SelectionChanged` events never fire on the 920, so a 50 ms timer compares the box with what was last sent and sends `updateEditingState` when it differs. Enter in a single-line field sends `performAction`.

When the on-screen keyboard shows, the runner reports its height to the engine as `physical_view_inset_bottom` and tells the OS not to move the page, so the app moves its own fields above the keyboard. Text put into the box reaches the Flutter field.

### The app's log (port 8182)

`apps/FlutterRunnerUwp/LogServer.cpp` serves the app's log over TCP: the lines of `flutter-log.txt` (Dart `print`) and `flutter-stderr.txt` (the engine's log), from the start of the run and then as they grow. A client must send the build's token first; any other client is closed. Debug builds always carry a token, release builds only with `-Logs`, and every build gets a new one. With an IP-over-USB mapping for 8182 the server listens on the phone's loopback, otherwise on its Wi-Fi address.

On the PC, `flutter-winphone` prints the `print` lines and, from the engine's log, `[ERROR` and `[FATAL` lines with the stack trace that follows. The VM service does not carry the log because release builds have none.

## TargetPlatform.windowsPhone

`tools/flutter-winphone/patches/flutter-framework.patch` (113 files under `packages/`, no engine files) adds `TargetPlatform.windowsPhone` to the framework. `flutter-winphone setup -WindowsPhonePlatform` applies it to the Flutter checkout, and the build turns it on by itself when it finds the patch.

- The value comes from the compile-time define `flutter.windows_phone=true`, which the build passes to both compile calls. `Platform.isWindows` stays true, so `dart:io`, plugins' Windows code and the plugin registrant work unchanged.
- A release build folds `defaultTargetPlatform` to a constant: only the `windowsPhone` branch of a switch is left in the AOT code.
- A debug build compiled without the define reads `FLUTTER_WINDOWS_PHONE`, which the runner sets, so a plain `flutter run -d winphone` still reports `windowsPhone`.
- `windowsPhone` behaves like `android` in about 300 switch cases: Android scroll physics and overscroll, no desktop scrollbars, Material text selection, Android page transitions and typography. The splash stays `InkRipple`, since Android's `InkSparkle` runs a fragment shader and raster time already limits the frame rate.

Three pub packages ship patched: `material_ui` 1.13.0 and `cupertino_ui` 1.1.8, whose exhaustive switches on `TargetPlatform` stop compiling (67 and 17 errors per app), and `flutter_secure_storage` 11.2.0, whose `if` chain over the platform ends in a throw. `setup` copies each from the pub cache to `%LOCALAPPDATA%\flutter-winphone\packages` and patches it. Each build's `pubspec_overrides.yaml` replaces `material_ui` and `cupertino_ui` at any version (with a warning when the version differs) and `flutter_secure_storage` only at 11.2.0. `create` adds the file to `.gitignore`, since it names paths on the PC.

With the patch and the patched copies, all 16 apps tried so far compile; with the stock packages 15 of 16 failed. A checkout with the patch no longer builds stock Material or Cupertino apps, so keep a Flutter checkout for the phone alone. Without the patch, apps see `TargetPlatform.windows` and get desktop behavior, and a release build cannot override it. `tools/flutter-winphone/patches/NOTES.md` lists every change.

## Debug runs and hot reload

Device Portal on 10586 cannot read an app's files, so the PC cannot learn the VM service's address from the phone. It chooses the address in advance:

- The port is always 8181.
- The auth code is 8 random bytes chosen by each debug build and stored in `flutter_assets/winphone-vm-service.txt`. The runner passes it in `DART_VM_SERVICE_AUTH_CODE`, and the patched VM service uses it in place of one of its own. Anything that can read the app's package on the phone can read the code.
- With an IP-over-USB mapping for 8181 (`tools/flutter-winphone/README.md`, "What it needs"), the service listens on the phone's loopback and the PC reaches it at `127.0.0.1:8181` over USB. Without one it listens on the phone's Wi-Fi address, because the service accepts only a `Host` header that names loopback or the address it is bound to.

`flutter-winphone run -Debug` builds, installs and starts the app, waits for the service, then runs `flutter attach --debug-url <address> -t winphone\main.dart -d windows --dart-define=flutter.windows_phone=true`, with a second process printing the app's log. A hot restart recompiles from the generated entry point; started from the app's own `main.dart` it would restart without the plugin swaps.

`flutter-winphone ide-setup` registers the phone as the Flutter custom device `winphone`. Its build step builds a debug package from the bundle the Flutter tool made, install updates the app in place (uninstall is a no-op, so the app keeps its data), and its run step starts the app, prints the VM service address and then the app's log. Start it from `winphone/main.dart`, as the run configurations `create` writes do (`flutter run -d winphone -t winphone/main.dart`); a run from `lib/main.dart` skips the plugin swaps. Flutter's custom devices run debug builds only, and Flutter shows the device's platform as `linux-arm64`, the only kind a custom device may claim. `flutter run --machine -d winphone`, the protocol IDEs drive, has run on the phone; nobody has checked the device list inside an IDE.

Measured: `flutter run --machine -d winphone` started a new app in 82-95 s, and a hot reload of an edited string took 6.4-7.1 s. A hot reload through `flutter attach` took 4.3 s ("Reloaded 1 of 1052 libraries"). A hot restart of a small app took 14 s.

## Plugins

Pure Dart packages work as they are. Dart plugins register through the plugin registrant, and their Windows Dart code runs on the phone. Code that calls desktop DLLs through FFI works when the patched Dart loader finds a stand-in (`ole32`, `kernel32`, `advapi32` and `version.dll`); `shell32.dll` does not load in a phone app. Plugins with C++ Windows code never run that code, since the runner does not have Flutter's Windows desktop C API, so they throw `MissingPluginException` unless the runner answers their channel itself.

| Plugin | How it works on the phone | Checked |
|---|---|---|
| `path_provider` | the entry point's subclass returns the app's local and temporary folders | yes |
| `shared_preferences` | the Windows implementation with that path provider; the JSON file lands in the local folder | values survive relaunch |
| `url_launcher` | `lumia/url_launcher` channel, answered with `Launcher.LaunchUriAsync` | `canLaunchUrl` true, Edge opens |
| `share_plus` 10, 11-13 | `lumia/share` channel; the runner calls `DataTransferManager.ShowShareUI` | share UI opens with 10 and 13; returns `unavailable`, since the phone does not report the choice |
| `device_info_plus` | Dart's DLL stand-ins | reports `MobileCoreProd`, build 10586 |
| `flutter_secure_storage` | DLL stand-ins, `CryptProtectData` from `crypt32.dll`; patched 11.2.0 with the `windowsPhone` platform | writes and reads a secret |
| `sqlite3` 2.x | opens the phone's `winsqlite3.dll` (3.8.8.3) | table created, row read back; 3.x not tried |
| `package_info_plus` | the entry point fills in the pubspec's name, version and build number | yes |
| `wakelock_plus` | `lumia/wakelock` channel, answered with `DisplayRequest` | both calls return; the screen staying on was not checked |
| `battery_plus` | the runner answers its method and event channels from `AggregateBattery` | level, state and the stream's first event |
| `connectivity_plus` | the runner answers from `NetworkInformation` | reads wifi, and the stream's first event |
| `geolocator` | the runner answers its channels from `Windows.Devices.Geolocation`; the build adds the `location` capability | a position once location is allowed for the app in Settings; the position stream not tried |

Clipboard calls go through `flutter/platform` (above). For any other plugin with Windows code, the build warns that calls into it may fail on the phone, unless `lumia_main.dart.in` has a section for it or lists it under `//@works`. Making it work takes a section there or an answer in the runner.

## Performance

Rendering runs on the CPU, so the time Skia takes to rasterize sets the frame rate of a full-screen app. Unless noted, the numbers are for release builds. The Cupertino figures come from the master engine before it kept Skia's 8-bit pipeline; the rest were measured on the 3.50.3 engine or on both, 2026-12-11.

- A full-screen list (768x1280) scrolls at a raster median of 44-57 ms on the 3.50.3 engine and 36-79 ms on the master engine, six runs each, alternated in one session (medians of the runs 50 and 44 ms; the difference is within the run-to-run spread). The worst frame of a run was 103-182 ms. Dart builds a frame in a median 4-8 ms.
- Fewer pixels help:

  | Render scale | Frame size | Raster median while scrolling | Worst raster |
  |---|---|---|---|
  | 1 | 768x1280 | 38-52 ms | 107-343 ms |
  | 0.75 | 576x960 | 28-37 ms | 75-102 ms |
  | 0.5 | 384x640 | 23-28 ms | 59-69 ms |

  Three runs at each scale on the 3.50.3 engine. A quarter of the pixels takes a bit more than half the time, so about 20 ms of each frame does not shrink with the pixel count. The default stays 1 until someone compares the softer picture on the screen.
- Cupertino apps are slow while something moves, probably because their bars and dialogs blur what lies behind them. Page pushes came a median 278 ms apart at scale 1, 92 ms at 0.5 and 30 ms at 0.25, so try `-RenderScale 0.5` for a Cupertino app.
- The Material 3 gallery scrolls at a median 26-28 ms between frames (83 ms before the 8-bit pipeline). In the winphone_ui gallery, pivot swipes come 19 ms apart, nearly every frame on the next vsync, and opening or closing a page from its list comes 44-45 ms apart (51-77 ms on the master engine, two runs each, not alternated).
- A full-screen translucent layer, such as a dialog's dimmed barrier or a fading page, costs about 15-35 ms of raster a frame on top of an opaque page (docs/engine.md).
- A small view animates smoothly: in a 720x720 view inside the test app, an animated app held 60 fps during a drag on the release engine and about 50 on the debug engine.
- Start-up: the counter app's first frame on the release engine came 360 ms after `FlutterEngineRun`. The debug engine compiles on the phone: 4.3 s to the first frame for a small app and 11.8 s for the counter app, both in the 720x720 test view.
- Memory: full-screen release apps peaked at 42-88 MB, a debug build of a test app at 130-135 MB. The phone allows an app 390 MB.

## Known limits

- Software rendering only: no GPU rendering, no Impeller, and no platform views (web views, maps, video).
- One finger at a time; no haptics, hardware keys or accessibility.
- The app is compiled with `--target-os windows`. Without the `windowsPhone` patch Flutter treats it as a Windows desktop app.
- The tool needs the Flutter release in `flutter.version` (stable 3.50.3, Dart 3.14.3, since 2026-12-11). Projects that need a newer Dart do not resolve, and at this release Material lives in `package:material_ui`.
- A patched checkout cannot build stock Material or Cupertino apps, and other packages whose `if` chain over `TargetPlatform` ends in a throw need a patch of their own.
- A release build installs only over an older version. Apps installed by debug builds or before 2026-12-12 have time-based versions such as `1.345.40000.0`, so the first pubspec-versioned release needs `-Reinstall`, which deletes the app's data.
- An app updated with `winphone_install`'s `selfUpdate` is closed and does not start again by itself.
- The phone takes at most 20 sideloaded apps and refuses the next install or update with `0x80073D11`; `doctor` shows the count.
- `WinAppDeployCmd` must be the 10.0.14393 copy. Installing on a phone without VCLibs 14.0 is untested.
- Debug runs and logs need the IP-over-USB mappings or the phone on the PC's Wi-Fi. The VM service code and the log token are in the app's package.
- Custom devices run debug builds only; use `flutter-winphone run` for release.
- Windows Phone 8.1 (the Lumia 1020) cannot run this engine.
- No second PC has been tried. A stand-in on the same PC, with the tool's files exported to a new folder, a new settings file and no certificate, passed `setup`, `doctor` (all but the runner template), `create`, `run` with an MSBuild rebuild of the runner, and `run -Debug` over USB. Visual Studio 2015, the SDKs, the Flutter checkout and the IP-over-USB mappings were the PC's own.

## winphone_ui on the phone

`tools/flutter-winphone/winphone_ui` gives apps the Windows Phone look (docs/design-language.md). Its gallery, in `example/`, ran on the 920:

- Text draws in the phone's system font, and the light weights of the type ramp come out lighter than regular.
- A drag moves the pivot, and a tap opens a page through the turnstile transition. A held list item tilts.
- `WinPhoneApp` lays pages out in a 480-wide design space and scales them to the screen, so a page sees a pixel ratio of 1.6 on the 920 (`designWidth: null` turns it off). The runner still reports 2.25, so Material apps keep Windows 10 Mobile's size.
- While the keyboard is up, `WinPhonePage` pans the whole page up until the focused text box shows above it.

The pivot wraps, the text box has selection handles, and the panorama and hub draw their background on the GPU (`tools/flutter-winphone/winphone_ui/README.md` lists what was checked on the 920). The owner used the gallery on the 920 on 2026-12-11 and found it working, with some lag and sluggish moments. Nobody has compared the type sizes with a built-in Windows Phone 8.1 app.
