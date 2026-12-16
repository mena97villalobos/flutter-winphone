# Third-party notices

The repository's own code is under the BSD 3-Clause license in `LICENSE`. The files below change or contain other projects' code, which stays under its own license.

## Patches

Each patch is a change to another project's source, and the patched lines keep that project's license.

| Patch | Upstream | License |
|---|---|---|
| `tools/flutter-engine/engine.patch` | Flutter engine, in the flutter/flutter repository | BSD 3-Clause, Copyright 2013 The Flutter Authors |
| `tools/flutter-engine/dart.patch` | Dart SDK, as the engine checks it out | BSD 3-Clause, Copyright 2012 the Dart project authors |
| `tools/flutter-engine/boringssl.patch` | BoringSSL, as the engine checks it out | Apache License 2.0 (see BoringSSL's `LICENSE` for files under older OpenSSL and ISC terms) |
| `tools/flutter-winphone/patches/flutter-framework.patch` | Flutter framework and tool, flutter/flutter | BSD 3-Clause, Copyright 2014 The Flutter Authors |
| `tools/flutter-winphone/patches/material_ui-1.13.0.patch` | `material_ui` 1.13.0 from pub.dev | BSD 3-Clause, Copyright 2013 The Flutter Authors |
| `tools/flutter-winphone/patches/cupertino_ui-1.1.8.patch` | `cupertino_ui` 1.1.8 from pub.dev | BSD 3-Clause, Copyright 2013 The Flutter Authors |
| `tools/flutter-winphone/patches/flutter_secure_storage-11.2.0.patch` | `flutter_secure_storage` 11.2.0 from pub.dev | BSD 3-Clause, Copyright 2017 German Saprykin |

## Release files

`flutter-winphone-<version>-engine.zip` holds Flutter engine builds (`flutter_engine.dll`, `icudtl.dat`, `gen_snapshot.exe`). They contain the Flutter engine, the Dart VM, Skia, ICU, BoringSSL and the other libraries the engine links. Their license texts are in `licenses/flutter-engine-LICENSE.txt` inside the zip, copied from the engine's `sky/packages/sky_engine/LICENSE` at the Flutter commit the manifest names. The runner template in `runner/` is this repository's code, under `LICENSE`.

## Design values

`winphone_ui` reproduces Windows Phone and Windows 10 Mobile metrics (sizes, timings, colors) and cites the source of each in `docs/design-language.md`. Those sources include the Windows Phone Toolkit (Ms-PL) and WinUI (MIT). Values are taken, not code.

## Trademarks

Windows, Windows Phone and Lumia are trademarks of Microsoft. Flutter and Dart are trademarks of Google LLC. This project is not affiliated with or endorsed by either company.
