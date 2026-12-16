# winphone_install

Lets an app on Windows 10 Mobile install and update other app packages, update itself, and hand files to the user through Downloads and File Explorer. It talks to the flutter-winphone runner over the channels `lumia/install` and `lumia/install/progress`, so it works only in an app built with flutter-winphone. Elsewhere every call throws `WinPhoneInstallException` with the code `UNAVAILABLE`.

```yaml
dependencies:
  winphone_install:
    path: <flutter-winphone checkout>/tools/flutter-winphone/winphone_install

flutter_winphone:
  capabilities: [packageManagement]
```

```dart
import 'package:winphone_install/winphone_install.dart';

const installer = WinPhoneInstaller();
final result = await installer.install(pathInLocalFolder, timeout: const Duration(minutes: 2));
if (!result.isInstalled) print('${result.status} ${result.errorCode}: ${result.errorText}');
```

`install`, `selfUpdate`, `find` and `listSideloaded` need the restricted capability `packageManagement`, which the `flutter_winphone: capabilities:` key in `pubspec.yaml` adds to the app's manifest (tools/flutter-winphone/README.md, "Version and capabilities"). Without it they throw with the code `NO_CAPABILITY` and the runner does not touch the package manager. `launchFile`, `toDownloads` and `openFiles` work in every app.

It is a package of its own so that `winphone_ui` stays free of platform code, and an app that only wants the look does not ask for a restricted capability.

## Methods

| Method | Arguments | Answer |
|---|---|---|
| `install(path, timeout:)` | an `.appx` or `.appxbundle` in the app's local or temporary folder; timeout 1 s to 1 h, 5 min by default | `WinPhoneInstallResult`: `status` installed, failed or timeout; `errorCode` and `extendedErrorCode` as `0x%08X` strings; `errorText` |
| `selfUpdate(path, timeout:)` | as `install`, for a newer version of this app | as `install`, but see below |
| `find(names)` | package identity names | a `WinPhonePackage` for each one installed: name, full name, version, publisher, install folder |
| `listSideloaded()` | | `WinPhoneSideloaded`: `count` of sideloaded apps (null when the phone cannot tell) and the packages |
| `launchFile(path)` | a file in the local or temporary folder | whether the phone opened it |
| `toDownloads(path, fileName)` | a file in the local or temporary folder and a plain file name | the saved file's path |
| `openFiles()` | | whether File Explorer opened |
| `progress` | | a stream of `WinPhoneInstallProgress`: path, percent, `queued` or `processing` |

A path outside the two folders, with `..` in it, or (for an install) without a package extension throws `BAD_PATH`. Missing arguments throw `BAD_ARGS`.

## The channel

The runner answers `lumia/install` with the JSON method codec: a success is `[value]`, an error is `["CODE", "message", null]`, and an unknown method gets an empty reply, which Flutter turns into `MissingPluginException`.

- `install` and `selfUpdate` take `{"path", "timeoutSeconds"}` and answer `{"status", "errorCode", "extendedErrorCode", "errorText"}`. The runner calls `PackageManager.AddPackageAsync`, with `ForceApplicationShutdown` for `selfUpdate`. When the timeout passes first it answers `timeout` and cancels the operation.
- `find` takes `{"names": [...]}` and answers `[{"name", "fullName", "version", "publisher", "installedLocation"}]`, with the version as `a.b.c.d`.
- `listSideloaded` answers `{"count", "packages", "reason"}`. Each package also has its `origin`.
- `launchFile` takes `{"path"}` and answers a bool.
- `toDownloads` takes `{"path", "fileName"}` and answers `{"savedPath"}`.
- `openFiles` answers a bool.

`lumia/install/progress` is an event channel: `listen` and `cancel` get `[null]`, and while it is listened to every install sends `[{"path", "percent", "state"}]` when its progress changes. The last event of an install can arrive after its answer.

## On the phone

Checked on a Lumia 920 with Windows 10 Mobile build 10586 on 2026-12-12, from a release build:

- A new package installed in about 3.0 s, an update in 3.1 s, and the same version again in 2.6 s. Progress ran from 0 to 100 percent, all `processing`.
- An older version failed in 0.8 s with `0x80073D06`; a damaged file failed in 0.2 s with `0x80073CF0` (extended `0x8007000D`). Neither hung.
- With a 1 s timeout the answer was `timeout` after 1.4 s, and the next install of the same file went in normally.
- `find` took about 0.55 s and `listSideloaded` about 1.0 s. Its count matched Device Portal's (packages of origin 4 or 5) with 15 and 16 apps installed.
- Without the capability all four guarded methods threw `NO_CAPABILITY` within 15 ms.
- `toDownloads` saved to `C:\Data\Users\Public\Downloads\<package family>!App\<app name>\` in about 0.15 s. A name already there got a numbered copy.
- `openFiles` answered true in about 0.5 s and File Explorer was the phone's foreground app, in apps with and without the capability.

### Self-update

`selfUpdate` from version 0.1.0 to 0.1.1, with the screen kept on, watched through the app's log and Device Portal once a second:

- The app's process was gone within 3 s of the call, and Device Portal listed 0.1.1 about 6.5 s after it. The same run done earlier gave the same result.
- The app did not start again on its own: no process appeared in the next 100 s, and its launch history (a file in the local folder) showed no start until it was opened by hand.
- The local folder survived the update.

So a successful `selfUpdate` never answers. An app that updates itself should save what it was doing first and tell the user it will close.

### Files for the user

The app cannot open the folder it saves to by path (`0x80070005`), and its parent folder comes back empty. The runner therefore makes one folder named after the app under Downloads and keeps it in the future access list, and `openFiles` opens that folder with `Launcher.LaunchFolderAsync`. Before anything was saved it starts File Explorer through its app list entry, which needs the capability to find. After a reinstall the access list is empty and the next save makes a new folder with a number after the name; the old one stays in Downloads.

## Tests

```powershell
flutter test
flutter test --dart-define=flutter.windows_phone=true
```

They answer the channels with mock handlers and need no phone. `scripts/check.sh` runs them in CI.
