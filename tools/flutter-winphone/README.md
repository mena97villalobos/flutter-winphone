# flutter-winphone

Runs a Flutter app on a Windows 10 Mobile phone (tested on a Lumia 920, build 10586) from a Windows PC. It wraps `tools/flutter-lumia/flutter-lumia.ps1` (docs/how-it-works.md); docs/how-it-works.md has the design and what is verified.

## Commands

From a Flutter project folder:

```powershell
flutter-winphone doctor          # what the PC and the phone have
flutter-winphone create          # once per project
flutter-winphone run             # release build, installed and started
flutter-winphone run -Debug      # debug build, then `flutter attach` for hot reload
```

`build`, `install`, `uninstall` and `devices` do one step each. `install` and `run` take `-Reinstall` to remove an installed copy that blocks the install first ("Version and capabilities" below). `icons` writes the app's tile icons ("App icons" below). `run -Debug -NoAttach` prints the VM service's address instead of attaching. `build` and `run` take `-Define NAME=value` for `bool.fromEnvironment` and `String.fromEnvironment`, as `--dart-define` does; `flutter.*` names are the tool's own and are refused. Give several as `-Define A=1,B=2`, from `cmd` or PowerShell. A comma starts a new value only when `NAME=` follows it, so `-Define LIST=a,b` keeps `a,b`. `run -Debug` passes the same values to `flutter attach`, so a hot restart keeps them.

The app's log, its `print` output and the engine's errors with their stack traces, shows in `run -Debug`, in `flutter run -d winphone` and in the IDE's console. A release build serves it only when asked: `run -Logs` builds one that does and prints its log until the app ends. `logs` prints the log of an app that is already running.

`create` writes:

- `winphone/main.dart`, the entry point. It wraps the app's `main` to swap in phone versions of some plugins, and every build rewrites it from the project's packages (it is gitignored).
- `.run/winphone.run.xml` for Android Studio and IntelliJ, and `.vscode/launch.json` for VS Code if the project has none. Both start `winphone/main.dart` on the device `winphone`.
- A `pubspec_overrides.yaml` line in `.gitignore`. With the `windowsPhone` platform patch applied to the Flutter SDK, each build writes that file to use patched copies of `material_ui`, `cupertino_ui` and `flutter_secure_storage` (patches/NOTES.md).

## App icons

Every app starts with the runner's placeholder icons, a square with a cross. To give it its own, name a square PNG of 300 px or larger in `pubspec.yaml`:

```yaml
flutter_winphone_icons:
  image_path: assets/icon.png
  padding: 0.2                   # optional: fraction of a tile's side left empty on each side
  background_color: "#1ba1e2"    # optional: fills the tiles and logos
```

then run

```powershell
flutter-winphone icons
```

It writes seven PNGs to `winphone\Assets`: the medium and wide Start tiles, the app list icon at two sizes, the store logo, the lock screen logo and the splash screen. They have the runner's own file names and sizes, so the manifest and resource index stay as they are. Commit them. Every build packs them in place of the placeholders and warns when the image is newer than the icons. You can edit any one of them by hand; `icons` overwrites all seven.

Each file gets the image scaled to fit and centered, keeping its proportions. Without `background_color` the tiles are transparent and the phone fills them with its accent color, as it does for the built-in apps' white glyphs. For a full-color icon, set `padding: 0` and a `background_color`. The splash screen, the lock screen logo and the small unplated icon stay transparent either way, since the phone draws them over its own background. A project with no `flutter_winphone_icons` section but a flutter_launcher_icons one gets that section's top-level `image_path`, with no padding.

On a Lumia 920 on 2026-12-12, Folio's icons (a white glyph with the default padding) showed in the app list and on a pinned Start tile. `background_color` and full-color icons have not been tried on a phone.

`test-icons.ps1` checks the sizes, the placement, the settings `icons` refuses and the build's warnings. It needs no phone.

## Version and capabilities

A release build takes the package version from `pubspec.yaml`: `version: 1.4.2+7` becomes `1.4.2.0`. The `+build` part is dropped, and each of the three numbers must be 0 to 999, or the build stops. Debug builds, and release builds of a project with no `version:`, get a version made from the time instead, `1.<days since 2026-01-01>.<seconds of the day / 2>.0`, so that every build can replace the last one.

Windows does not install a package older than the one on the phone (`0x80073D06`), or a different package with the same version (`0x80073CFB`). So:

- Raise `version:` for every release you install over an earlier one.
- An app installed before this rule, or by a debug build, has a time-based version such as `1.345.40000.0`, which is higher than any `0.x` release. `install` checks the phone's version first and stops with a message naming both versions.
- `install -Reinstall` (or `run -Reinstall`) removes the installed copy first when it is the same version or newer. That deletes the app's data on the phone, so the tool never does it on its own.

Restricted capabilities are asked for in `pubspec.yaml` too:

```yaml
flutter_winphone:
  capabilities: [packageManagement]
```

`packageManagement` is the only one the tool knows, and any other name stops the build. It lets the app install and find packages with `winphone_install` (its README). Both packaging paths add it to the manifest with the `rescap` namespace, and an app without the key gets no restricted capability, even when the runner template it is packed from had one. The `location` capability still comes from using `geolocator`. `test-manifest.ps1` checks the version rules, the key and both paths' manifests; it needs no phone.

## In an IDE

```powershell
flutter-winphone ide-setup
```

registers the phone as the Flutter custom device `winphone` (in `%APPDATA%\.flutter_custom_devices.json`) and turns on `enable-custom-devices`. The phone then shows in the IDE's device list and in `flutter devices`, and the `winphone` run configuration starts a debug run with hot reload. Flutter's custom devices run debug builds only; use `flutter-winphone run` for release.

## Setting up a PC

```powershell
flutter-winphone setup -FlutterRoot C:\path\to\flutter -WindowsPhonePlatform
```

`setup` writes this user's settings to `%APPDATA%\flutter-winphone\config.json` and can run again at any time; each option it is given replaces the saved one. It:

- records where this tool lives and the Flutter checkout. A folder without Flutter gets a clone of the version in `flutter.version` at the repository root; a checkout at another version gets a warning;
- fetches the phone's release and debug engines into the checkout's `engine\src\out\win_release_arm` and `win_debug_arm`, and the runner template, from the GitHub release when any of them is missing. It takes this checkout's newest tag, or the latest release, checks the zip and every file against the release's `manifest.json`, and refuses a release built for another Flutter. `-Release <tag>` picks the release, `-Download` fetches again over what is there. This needs the GitHub CLI (`gh`), signed in. `tools\flutter-engine\build-engine.ps1` builds the engines instead (docs/engine.md);
- with `-WindowsPhonePlatform`, applies `patches/flutter-framework.patch` to that checkout and makes the Flutter tool rebuild on its next run, after which stock `material_ui` and `cupertino_ui` no longer compile there without the patched copies;
- copies each package named in `patches/` from the pub cache to `%LOCALAPPDATA%\flutter-winphone\packages` and patches it;
- creates a signing certificate, `CN=flutter-winphone developer`, in the current user's store, unless `-CertificateThumbprint` names one. Its subject is the publisher of every app built with it, so apps signed with another certificate install as separate apps;
- says whether the engines and the runner template (in `%LOCALAPPDATA%\flutter-winphone\runner`) are in place. With Visual Studio 2015, `flutter-lumia.ps1 -Packager MSBuild` rebuilds the template from `apps/FlutterRunnerUwp`.

`-PubCache`, `-PackagesDir` and `-RunnerTemplate` move those folders, and `-DepotTools` tells the engine build where depot_tools is. `FLUTTER_WINPHONE_CONFIG` points the tools at another settings file. `FLUTTER_WINPHONE_CERTIFICATE` set to a thumbprint in the current user's store signs builds with that certificate instead of the saved one, without changing the settings. Apps signed with it have its subject as publisher, so they install beside the ones signed with the usual certificate.

`test-setup-failures.ps1` checks that `setup` removes a package copy whose patch failed. It uses a scratch copy of the tool and its own settings file.

## What it needs

`flutter-winphone doctor` checks each of these:

- The settings `setup` writes, the Flutter checkout and its phone engine builds.
- The runner template. `setup` fetches it from the release; builds repackage it with the Windows SDK's `makepri`, `makeappx` and `signtool`, so no build needs Visual Studio 2015.
- The Windows 10 SDK's packaging tools, and `WinAppDeployCmd` 10.0.14393 in `Windows Kits\10\bin\x86` (from the Windows 10 SDK 10.0.14393). The 10.0.26100 copy fails against the phone.
- The VCLibs 14.0 ARM package that Visual Studio 2015's UWP tools install. `install` adds it to a phone that lacks it.
- The signing certificate from the settings.
- The phone on USB, unlocked, with Device Portal on.
- For debug runs and logs, either IP-over-USB mappings for ports 8181 (the VM service) and 8182 (the app's log) or the phone on the same Wi-Fi as the PC. The mappings are registry keys, so they need an administrator PowerShell once:

  ```powershell
  foreach ($m in @(@('FlutterVmService', 8181), @('FlutterWinPhoneLog', 8182))) {
    $key = "HKLM:\SOFTWARE\Microsoft\IpOverUsb\$($m[0])"
    New-Item $key -Force | Out-Null
    'LocalAddress', 'DestinationAddress' | ForEach-Object { New-ItemProperty $key -Name $_ -Value '127.0.0.1' -PropertyType String -Force | Out-Null }
    'LocalPort', 'DestinationPort' | ForEach-Object { New-ItemProperty $key -Name $_ -Value $m[1] -PropertyType DWord -Force | Out-Null }
  }
  Restart-Service IpOverUsbSvc -Force
  ```

  Builds made after that listen on the phone's loopback and the PC reaches them over USB.

## Limits

- An installed copy with a higher version, or with the same version and other contents, blocks the install until it is removed (`-Reinstall`), which deletes the app's data.
- The phone takes at most 20 sideloaded apps; `doctor` shows how many it holds.
- Debug runs reach the VM service on port 8181, over USB with the mapping above or over Wi-Fi without it. The build carries the service's auth code, so anything that can read the app's package on the phone can read it.
- The log goes to anyone who has the build's token, which is in the app's package like the VM service code. A release build without `-Logs` has no log server.
- Only one PC has run the whole setup so far. A stand-in test on that PC used a separate copy of the tool, settings and certificate.
