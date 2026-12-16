# Building the phone's Flutter engine

flutter-winphone runs apps on two builds of Flutter's engine for 32-bit ARM Windows: a debug engine (JIT, hot reload) and a release engine (AOT). Both are `flutter_engine.dll`, Flutter's custom embedder library, built with the software renderer only. `tools/flutter-engine/build-engine.ps1` patches a Flutter checkout and builds them. A PC that cannot build can copy the finished folders from one that has ("Using engine builds from another PC").

## What the PC needs

`build-engine.ps1 -Check` tests each of these:

- Git.
- depot_tools, on PATH, passed with `-DepotTools`, or saved with `flutter-winphone setup -DepotTools`.
- Visual Studio 2022 Build Tools with "Desktop development with C++". The script finds it with `vswhere`; `-VsBuildTools` names another folder.
- Windows SDK 10.0.26100.0. `engine.patch` points Flutter's build scripts at it in place of 10.0.22621.0.
- The Windows 10 SDK 10.0.10586 ARM libraries, which Visual Studio 2015's Universal Windows App tools install, and an ARM `ucrt.lib` from that SDK or 10.0.14393. SDKs from 10.0.22000 on have no 32-bit ARM libraries. The script checks both.
- Developer Mode, so that `gclient` can make symbolic links. With it on, the sync needed no administrator prompt.

The script sets `DEPOT_TOOLS_WIN_TOOLCHAIN=0`, so the build uses the local Visual Studio in place of Google's packaged toolchain, and it turns off depot_tools metrics.

On the PC that made the current builds, the ARM link took its UCRT headers and library from SDK 10.0.14393 (installed there for `WinAppDeployCmd`) and the other ARM libraries from 10.0.10586, according to the build log. A PC with only 10586 has not been tried.

Disk: the clone, the sync and the Flutter tool's first run took about 10 GB of D: on that PC (16 cores). Community reports for Linux hosts give 24-29 GB for a sync and advise 60 GB free with build output; a Windows host skips the Android dependencies.

## The pinned Flutter release

`flutter.version` at the repository's root names the Flutter release everything targets: stable 3.50.3 (commit 493b58a7) since 2026-12-11, with Dart 3.14.3 (commit a1c36d80). The script refuses a checkout at any other commit. The framework patch and the patched packages in `tools/flutter-winphone/patches` target the same release, and the weekly release job moves all of them to a newer stable when the patches still apply (docs/releasing.md).

The patches were first written against Flutter master 329a0a9f (Dart 3.15.0-240.0.dev) and ported to 3.50.3 on 2026-12-11. What the port changed is under each patch below.

The pin also keeps Skia's software renderer, which the phone needs. Impeller is Flutter's default on Windows, and Flutter has said the Impeller opt-out will be removed.

## Commands

```powershell
tools\flutter-engine\build-engine.ps1 -FlutterRoot C:\src\flutter -Check
tools\flutter-engine\build-engine.ps1 -FlutterRoot C:\src\flutter -Checkout
tools\flutter-engine\build-engine.ps1
tools\flutter-engine\build-engine.ps1 -Mode Release
```

The checkout folder is the `flutterRoot` in flutter-winphone's settings, or `-FlutterRoot`. `flutter-winphone setup -FlutterRoot` accepts only a folder that already holds Flutter, so on a new PC pass `-FlutterRoot` here until `-Checkout` has made it, then run `setup`. Without either, even `-Check` stops with an error.

- `-Check` prints the prerequisites and the state of the checkout and changes nothing:

  ```
  Prerequisites:
  [ok]      Git
  [ok]      depot_tools (C:\src\depot_tools)
  [ok]      Visual Studio 2022 C++ build tools (D:\VS\2022\BuildTools)
  [ok]      Windows SDK 10.0.26100.0
  [ok]      Windows SDK 10.0.10586.0 ARM libraries
  [ok]      Developer Mode (symbolic links for gclient)
  Flutter checkout: C:\src\flutter, at 493b58a7f9
  ```

- `-Checkout` clones github.com/flutter/flutter (blobless) if the folder has no clone, checks out the pinned commit, copies `engine\scripts\standard.gclient` to `.gclient` and runs `gclient sync --no-history --reset`, which drops the patches in the synced repositories before they are applied again. It records the synced commit in `engine\src\out\winphone-synced.txt` and skips the sync while the checkout stays at that commit, since gclient refuses to sync over patched files. It then goes on as a plain run: it patches and builds. The 3.50.3 port used this path on a fresh folder (`D:\ci\flutter` on the build PC); the sync took 18 minutes.
- A plain run reads the version stamps from the checkout (the commit, the content hash in `bin\internal\engine.version`, and the Skia and Dart revisions in `DEPS`) and writes them into `args.gn`, so the debug VM accepts kernels from that release's frontend server. It applies the three patches, skipping any that is already applied and stopping if one neither applies nor is applied. It writes `args.gn` into `engine\src\out\win_debug_arm` and `win_release_arm` (an unchanged file is left alone, so ninja does not regenerate every build file), runs `gn gen` and ninja, and checks that each expected file exists.
- `-Mode Debug` or `-Mode Release` builds one engine; the default builds both.
- `-Jobs` sets the parallel jobs of `gclient sync` and `concurrent_toolchain_jobs` in `args.gn`; the default is the processor count. Ninja picks its own.

## How long it takes

Times on the 16-core PC that made the current builds:

| Step | Time |
|---|---|
| Clone and `gclient sync` (3.50.3) | 18 minutes; about 10 GB of disk |
| Debug engine, first build (3.50.3) | 4,065 steps, about 20 minutes |
| Release engine, `flutter_engine` and `gen_snapshot` (3.50.3) | 3,900 steps, 17.5 minutes |
| A run with nothing to rebuild | 34 s |

Later runs rebuild only what a patch change touches.

## The patches

### engine.patch (17 files of the Flutter repository)

At 3.50.3 the toolchain links with `link.exe` and `lib.exe` where master used `lld-link`. The port added `/NODEFAULTLIB:kernel32.lib` for `arm` (Abseil names `kernel32.lib`, and `link.exe` then imported three functions from it), wraps the four desktop `/DELAYLOAD`s, which 3.50.3 lists inline, in a non-`arm` condition, and keeps the intrinsics header away from assembly files, which now get the C flags.

Paths are under `engine/src`.

| File | Change |
|---|---|
| `build/toolchain/win/BUILD.gn`, `win_toolchain_data.gni` | an `arm` toolchain beside the x86 host toolchain (Flutter mapped `target_cpu = "arm"` to x86 only), and `clang-cl --target=thumbv7-windows` for assembly |
| `build/config/compiler/BUILD.gn` | `--target=thumbv7-windows`, the UCRT desktop-partition define, the intrinsics header and `/MD` for `arm`; `/guard:cf` left out for `arm`, where the DLL is not marked CFG-aware and the checks protected nothing |
| `build/config/win/arm_msvc_intrinsics.h` | new, copied from the Dart port |
| `build/config/win/BUILD.gn` | `PSAPI_VERSION=2`, `/MACHINE:ARM`, and no `/DELAYLOAD` of desktop DLLs for `arm` |
| `build/config/BUILD.gn` | for `arm`, no `kernel32.lib`; the default libraries are `onecore.lib`, `ntdll.lib` and six DLLs that load on the 920 (`bcrypt`, `crypt32`, `iphlpapi`, `rpcrt4`, `shlwapi`, `ws2_32`), and every link gets `/APPCONTAINER` |
| `build/toolchain/win/setup_toolchain.py` | SDK 10.0.26100.0 in place of 10.0.22621.0; for `arm`, the store libraries and the 10.0.10586 ARM import libraries |
| `build/vs_toolchain.py` | `dbghelp.dll` from the SDK's Debugging Tools is optional; no C runtime copy for `arm` |
| `flutter/build/secondary/flutter/third_party/libwebp/BUILD.gn` | no debug info on Windows ARM: clang crashed on libwebp's NEON files ("unknown codeview register D7_D8") |
| `flutter/fml/string_conversion.cc` | the `std::codecvt` id definition is skipped under `/MD`, where it is imported from `msvcp140` |
| `flutter/fml/platform/win/command_line_win.cc` | no `CommandLineToArgvW` on ARM, since `shell32.dll` does not load in a phone app |
| `flutter/fml/platform/win/message_loop_win.cc` | the Windows 10 path on ARM, without `VerifyVersionInfoW` from `kernel32.dll` |
| `flutter/fml/platform/win/file_win.cc` | remembers each folder's path when it opens the folder, for when `GetFinalPathNameByHandleW` fails; on the 920 it fails with access denied for the install and local folders, and the engine then found no kernel |
| `flutter/skia/BUILD.gn` | `skia_enable_winuwp` also defines `SK_WINUWP`, which leaves out Skia's `SystemParametersInfoW` call (`user32.dll`) |
| `flutter/skia/flutter_defines.gni` | for 32-bit ARM Windows, leaves out `SK_DISABLE_LOWP_RASTER_PIPELINE` and `SK_FORCE_RASTER_PIPELINE_BLITTER`, so Skia keeps its 8-bit raster pipeline and legacy blitters; see "Skia's 8-bit pipeline" below |
| `flutter/runtime/dart_vm.cc` | on ARM, Dart's code write protection stays on in debug mode; a phone app cannot have a page writable and executable at once, and the JIT faulted without it |
| `flutter/lib/ui/dart_ui.cc` | on ARM, plain forwarders for `Codec`'s natives; clang's 32-bit ARM thunk for a pointer to a virtual method lost the first argument, and decoding an image crashed |

### dart.patch (28 files of `engine/src/flutter/third_party/dart`)

The 3.50.3 port dropped the `pkg/dart_runtime_service` changes, since Dart 3.14 starts the VM service from `sdk/lib/vmservice`, and dropped the `NumberOfProcessors` change, which Dart 3.14 already has. `vm/virtual_memory_win.cc` keeps master's ARM block, because Dart 3.14's fallback when `VirtualAlloc2` is missing reserves the same range twice.

| Change | Why |
|---|---|
| the `runtime/` part of the Dart SDK's 32-bit ARM Windows port (20 files) | the VM on Windows 10 Mobile, including the app-container path that allocates the JIT's code pages read-write and makes them executable after writing |
| `vm/longjump.cc` clears the jump buffer's `Frame` field on Windows ARM before `longjmp` | with Flutter's pinned clang, the CRT `longjmp` unwound toward a frame it never found, and the app closed with `STATUS_BAD_STACK`. x64 builds are unchanged |
| `bin/security_context.h`, `security_context_win.cc`: on 32-bit ARM, BoringSSL trusts the roots it copies from the Windows certificate stores, as Dart does on desktop | the UWP build trusted no roots. Dart 3.14 has no CryptoAPI chain check (master's patch used one), so a server must send its whole chain, and the phone's stores hold only 18 roots. An HTTPS request to example.com succeeded on the 920, and a self-signed host was refused |
| `bin/eventhandler_win.cc`, `.h`: `HandleConnect` skips `ConnectComplete` for a socket Dart has already closed | `setsockopt` on a closed socket ends a phone app with `0xC0000008` |
| `platform/utils.cc`: `ole32.dll`, `kernel32.dll`, `advapi32.dll` and `version.dll` fall back to `combase.dll`, `kernelbase.dll`, `sechost.dll` and the version API set | the phone has none of the four desktop DLLs, and `package:ffi` allocates through `ole32.dll`, so every FFI plugin that allocated failed |
| `vm/cpu_arm.cc`: `hardware_` gets a heap copy (`Utils::StrDup("")`) | `Dart::Cleanup` freed a string literal, and `FlutterEngineShutdown` corrupted the heap (`0xC0000374`) |
| `sdk/lib/vmservice/vmservice.dart`: the VM service takes its auth code from `DART_VM_SERVICE_AUTH_CODE` | the PC chooses the code, so it knows the service's address without reading the phone (how-it-works.md, "Debug runs and hot reload") |

### boringssl.patch (1 file of `engine/src/flutter/third_party/boringssl/src`)

| File | Change | Why |
|---|---|---|
| `crypto/thread_win.cc` | the linker includes `_tls_used` and the thread callback for `_M_ARM` as for `_WIN64`, in a const section | without it the link fails on `__tls_used` and `_p_thread_callback_boringssl` |

## GN arguments

`flutter/tools/gn` has no `arm` choice for `--windows-cpu`, so `tools/flutter-engine/args-win-arm.gn` is written by hand from what that wrapper writes for Windows. The arguments that matter:

- Software rendering only: `skia_use_gl`, `skia_use_vulkan`, `shell_enable_gl`, `shell_enable_vulkan`, `embedder_enable_gl`, `embedder_enable_vulkan`, `impeller_enable_opengles` and `impeller_enable_vulkan` are all false. The 920's GPU has Direct3D feature level 9_3; the ANGLE that Flutter pins refuses anything below 10_0, and Impeller refuses the software renderer. `enable_unittests = false` is needed too, because `//flutter:unittests` depends on an Impeller test target these switches remove.
- `target_cpu = "arm"` and `dart_target_arch = "arm"` for the phone, and `host_cpu = "x86"`, so the host tools, `gen_snapshot` among them, build as 32-bit x86 programs that emit 32-bit ARM code.
- `embedder_for_target = true` (the embedder library for a non-host target), `skia_enable_winuwp = true`, `enable_lto = false`, and `is_debug = false` for an optimized build in either runtime mode.

`args-win-arm-release.gn` differs in two lines: `flutter_runtime_mode = "release"` and `dart_runtime_mode = "release"` (the debug file has `"debug"` and `"develop"`). Those two lines are the only difference `flutter/tools/gn` writes between debug and release for Windows x64.

The engine stays at `/O1`: building with `/O2` made no measurable difference to raster time on the phone and made the DLL 16% bigger.

### Skia's 8-bit pipeline

Flutter builds Skia with `SK_DISABLE_LOWP_RASTER_PIPELINE` and `SK_FORCE_RASTER_PIPELINE_BLITTER` (its comment: fast low-precision software rendering is not a priority), so every blend runs Skia's float pipeline. The phone has only the software renderer, so engine.patch keeps both defines out for 32-bit ARM Windows. The release DLL grows by 31 KB.

A probe app on the 920 timed raster for pages that push over a full-screen translucent layer (a dimmed barrier, a fade). Raster medians while the page moved, two runs each, release engine, 2026-12-11:

| Engine | Frame drawn into | Barrier | Fade | Opaque page |
|---|---|---|---|---|
| float pipeline | mapped texture (old method 3) | 83-87 ms | 91-92 ms | 22-23 ms |
| 8-bit pipeline | mapped texture | 52-84 ms | 88-92 ms | 16-19 ms |
| float pipeline | heap (method 5) | 55-130 ms | 46-60 ms | 20-22 ms |
| 8-bit pipeline | heap | 29-35 ms | 33-51 ms | 14-17 ms |

Neither change alone does much for the barrier; together they halve it or better. A blend reads the frame back, and a mapped dynamic texture is slow to read from, so the host now has Skia draw into the heap and copies the frame up afterwards (method 5, `FlutterHost.cpp`). On opaque pages the copy costs about 1 ms: gallery panorama swipes went from 16.7-17.0 ms to 17.7-18.4 ms. Last frames of the gallery's pivot, panorama and main pages at rest matched the float engine's exactly or within 1 of 255 on any channel, on under 0.3% of the pixels. The debug engine with the same change ran a probe app with no exceptions.

## Release (AOT) build

The release engine runs the app's Dart code compiled on the PC, with no JIT on the phone. `gen_snapshot` comes from the same build, as `clang_x86\gen_snapshot.exe`: a 32-bit x86 program built with `TARGET_ARCH_ARM`. flutter-lumia.ps1 makes the app's kernel with the frontend server call `flutter assemble` makes for a Windows release build, then runs `gen_snapshot --snapshot-kind=app-aot-elf --elf=app.so` on it. The runner loads `app.so` with `FlutterEngineCreateAOTData`. No source change was needed beyond the debug build's patches.

## What the builds produce

Both folders are under `<flutterRoot>\engine\src\out`:

| Folder | File | What flutter-winphone does with it |
|---|---|---|
| `win_debug_arm` | `flutter_engine.dll` (about 31 MB) | ships it in debug builds |
| | `icudtl.dat` | ships it |
| `win_release_arm` | `flutter_engine.dll` (7.5 MB) | ships it in release builds |
| | `clang_x86\gen_snapshot.exe` | runs it on the PC to compile the app to `app.so` |
| | `icudtl.dat` | ships it |

Both DLLs are ARM Thumb-2 (machine type `1C4`) and marked App Container, and neither imports from `kernel32.dll` or `user32.dll`. The 3.50.3 builds import a few functions master's did not (`crypt32!CertEnumCertificatesInStore` and six from the UCRT); both loaded and ran on the 920 on 2026-12-11. Skia loads `dwrite.dll` at run time for text. A 3.50 debug engine starts its VM service from its own snapshot; master's needed `vmservice_snapshot.dill` beside the app, and `flutter-lumia.ps1` still copies one when the engine folder has it.

`flutter-lumia.ps1` takes `win_release_arm` or `win_debug_arm` by engine, and `flutter-winphone doctor` checks for both DLLs.

## Using engine builds from another PC

A PC that only builds apps does not need to build the engine. `flutter-winphone setup` clones Flutter at the pinned release and downloads the engines from the matching GitHub release (docs/releasing.md). By hand:

1. Clone Flutter at the pinned release (`git clone --branch 3.50.3 https://github.com/flutter/flutter.git`).
2. Copy the five files in the table above from a PC that built them into the same paths under `engine\src\out`. Keep `gen_snapshot.exe` in `clang_x86`.
3. Run `flutter-winphone setup -FlutterRoot <the clone>`, then `flutter-winphone doctor`.

The Flutter tool fills `bin\cache` with its own Dart SDK and artifacts on its first run, and the release build uses that SDK and `flutter_patched_sdk_product` from there. A runner rebuilt with Visual Studio 2015 also includes `engine\src\flutter\shell\platform\embedder\embedder.h`, which is part of the clone. Nobody has tried this on a second PC yet.
