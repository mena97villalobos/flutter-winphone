# flutter-winphone

flutter-winphone runs Flutter apps on Windows 10 Mobile phones, built and installed from a Windows PC over USB. It adds the phone as a target to an existing Flutter project, the way Android or iOS are targets: release builds, debug builds with hot reload, and debug runs from an IDE through `flutter run -d winphone`. It is tested on a Lumia 920 with Windows 10 Mobile build 10586.

Apps run on Flutter's own engine, built for 32-bit ARM with the software renderer, inside a small C++ runner app. A patched Flutter framework lets them see the phone as `TargetPlatform.windowsPhone`.

## Quick start

Set up the PC once. It needs Git, the GitHub CLI (`gh`) signed in to an account that can read this repository, the Windows 10 SDK tools, `WinAppDeployCmd` 10.0.14393, and the phone on USB with Device Portal on; `tools/flutter-winphone/README.md` has the full list. Clone this repository at a release tag, put `tools\flutter-winphone` on PATH, then:

```powershell
flutter-winphone setup -FlutterRoot C:\src\flutter -WindowsPhonePlatform
flutter-winphone doctor
```

`setup` clones Flutter at the version in `flutter.version` when the folder is empty, fetches the phone's engines and the runner template from the matching GitHub release, applies the `windowsPhone` framework patch, patches the pub packages that need it and creates a signing certificate. `doctor` says what the PC and the phone still lack. Building the engines yourself is in docs/engine.md; releases and CI are in docs/releasing.md.

In a Flutter project:

```powershell
flutter-winphone create          # once: the phone's entry point and IDE run configurations
flutter-winphone run             # release build, installed and started
flutter-winphone run -Debug      # debug build, then flutter attach for hot reload
```

For IDEs, register the phone as a Flutter device once, then use the `winphone` run configuration that `create` wrote, or run:

```powershell
flutter-winphone ide-setup
flutter run -d winphone -t winphone/main.dart
```

The `-t` matters: the generated `winphone/main.dart` swaps in the phone versions of plugins before the app's own `main` runs. Custom devices run debug builds only. Debug runs and logs work over USB once the IP-over-USB mappings in `tools/flutter-winphone/README.md` are in place, or over the phone's Wi-Fi without them.

## Layout

- `apps/FlutterRunnerUwp`: the runner, the phone app every project becomes. It hosts `flutter_engine.dll`, presents frames, and handles touch, text input, platform messages, plugin channels and the log server.
- `apps/ThumbTestUwp` and `apps/a32-shared`: host files the runner compiles, kept at the paths it expects. `FlutterHost.cpp` runs the engine, `FramePresenter.cpp` owns the swap chain, `RemoteControl.cpp` is the test server, and `A32Jit.cpp` finds `kernelbase.dll` for calls the SDK does not declare.
- `tools/flutter-winphone`: the `flutter-winphone` command, its settings, and
  - `patches`: the `windowsPhone` framework patch and the patched `material_ui`, `cupertino_ui` and `flutter_secure_storage`, with `NOTES.md`;
  - `winphone_ui`: widgets with the Windows Phone look;
  - `winphone_install`: package installs, self-update, Downloads and File Explorer from the app, through the runner (a package of its own, so apps that only want the look ask for no restricted capability);
  - `platform_check`: a small app that prints the platform it sees;
  - `winphone-icons.ps1`: the app icons that `flutter-winphone icons` writes and the build packs;
  - `winphone-manifest.ps1`: the package version from `pubspec.yaml` and the capabilities both packaging paths write;
  - `winphone-deploy.ps1`: the install over USB, with the installed-version check and `-Reinstall`;
  - `test-setup-failures.ps1`: checks that `setup` removes a package copy whose patch failed;
  - `test-icons.ps1`: checks the icon sizes, placement and settings;
  - `test-manifest.ps1`: checks the version rules, the capabilities key, both paths' manifests and the install messages.
- `tools/flutter-lumia`: `flutter-lumia.ps1`, which builds, packages, signs and installs one project, the entry point template `lumia_main.dart.in`, and `smoke-check.ps1` for test-server builds.
- `tools/flutter-engine`: `build-engine.ps1`, the engine, Dart and BoringSSL patches, and the GN arguments for the debug and release engines.
- `flutter.version`: the Flutter release the patches and engines are made for.
- `scripts` and `.github`: the CI checks, the release build and the weekly Flutter update.
- `CHANGELOG.md`: what each release changed; each section is that release's notes.

## Docs

- [docs/engine.md](docs/engine.md): building the phone's engine on a new PC, or copying the builds from another.
- [docs/releasing.md](docs/releasing.md): CI, cutting a release, and the weekly move to a new Flutter stable.
- [docs/how-it-works.md](docs/how-it-works.md): the build pipeline, the runner, `TargetPlatform.windowsPhone`, debug runs, the plugins that work, performance and the known limits.
- [docs/design-language.md](docs/design-language.md): the Windows Phone design reference that `winphone_ui` follows.
- [tools/flutter-winphone/README.md](tools/flutter-winphone/README.md): every command, PC setup and what `doctor` checks.

The research behind the tool, the experiment logs and the open questions are in a separate research repository that is not public.

## License

BSD 3-Clause, in [LICENSE](LICENSE). The patches change other projects' code, which keeps its own license; [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) lists them. Windows Phone and Lumia are Microsoft trademarks, Flutter and Dart are Google's, and this project is not affiliated with either.
