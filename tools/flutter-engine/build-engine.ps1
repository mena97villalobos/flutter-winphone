# Builds the Flutter engine for Windows 10 Mobile phones (32-bit ARM): flutter_engine.dll in debug
# and release, the debug VM service kernel, and the release gen_snapshot.
#
#   build-engine.ps1 -Check                 # prerequisites and the state of the checkout only
#   build-engine.ps1 -Checkout              # clone Flutter and sync its sources (about 10 GB)
#   build-engine.ps1                        # patch the checkout and build both engines
#   build-engine.ps1 -Mode Debug            # one engine
#
# The Flutter checkout is the flutterRoot of flutter-winphone's settings (flutter-winphone setup),
# or -FlutterRoot. docs/engine.md lists what a PC needs and how long each step takes.
param(
    [ValidateSet('All', 'Debug', 'Release')] [string]$Mode = 'All',
    [string]$FlutterRoot,
    [string]$DepotTools,
    [string]$VsBuildTools,
    [int]$Jobs = [Environment]::ProcessorCount,
    [switch]$Checkout,
    [switch]$Check
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\flutter-winphone\winphone-config.ps1')

# The engine patches are written against the Flutter that flutter.version names (a release tag or a commit),
# and its Dart and BoringSSL.
$flutterVersion = (Get-Content (Join-Path $PSScriptRoot '..\..\flutter.version') -TotalCount 1).Trim()
$sdkVersion = '10.0.26100.0'
$armSdkVersion = '10.0.10586.0'
$builds = @{
    Debug   = @{ Out = 'win_debug_arm'; Args = 'args-win-arm.gn'
                 Targets = @('flutter/shell/platform/embedder:flutter_engine')
                 Files = @('flutter_engine.dll', 'icudtl.dat') }
    Release = @{ Out = 'win_release_arm'; Args = 'args-win-arm-release.gn'
                 Targets = @('flutter/shell/platform/embedder:flutter_engine', 'flutter:gen_snapshot')
                 Files = @('flutter_engine.dll', 'clang_x86\gen_snapshot.exe', 'icudtl.dat') }
}

$config = Get-WinPhoneConfig
if (-not $FlutterRoot) { $FlutterRoot = $config.FlutterRoot }
if (-not $FlutterRoot) { throw 'No Flutter checkout is set: pass -FlutterRoot, or run flutter-winphone setup -FlutterRoot <folder>.' }
$FlutterRoot = [IO.Path]::GetFullPath($FlutterRoot)
$engineSrc = Join-Path $FlutterRoot 'engine\src'

function Find-DepotTools {
    if ($DepotTools) { return $DepotTools }
    if ($config.DepotTools) { return $config.DepotTools }
    $gclient = Get-Command gclient.bat -ErrorAction SilentlyContinue
    if ($gclient) { return Split-Path $gclient.Source }
    $null
}

function Find-VsBuildTools {
    if ($VsBuildTools) { return $VsBuildTools }
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    if (-not (Test-Path $vswhere)) { return $null }
    $found = & $vswhere -products * -version '[17.0,18.0)' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath | Select-Object -First 1
    if ($found) { $found } else { $null }
}

function Test-Prerequisites {
    $kits = "${env:ProgramFiles(x86)}\Windows Kits\10"
    $depot = Find-DepotTools
    $vs = Find-VsBuildTools
    # Visual Studio's environment script takes the ARM UCRT from the newest SDK that has one.
    $armUcrt = Get-ChildItem "$kits\Lib\*\ucrt\arm\ucrt.lib" -ErrorAction SilentlyContinue | ForEach-Object { $_.Directory.Parent.Parent.Name } | Sort-Object { [version]$_ } | Select-Object -Last 1
    $devMode = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' -ErrorAction SilentlyContinue).AllowDevelopmentWithoutDevLicense -eq 1
    $checks = @(
        @{ Name = 'Git'; Ok = [bool](Get-Command git -ErrorAction SilentlyContinue); Fix = 'Install Git for Windows.' },
        @{ Name = "depot_tools ($depot)"; Ok = $depot -and (Test-Path (Join-Path $depot 'gclient.bat')); Fix = 'Clone https://chromium.googlesource.com/chromium/tools/depot_tools.git and pass -DepotTools, or put it on PATH.' },
        @{ Name = "Visual Studio 2022 C++ build tools ($vs)"; Ok = [bool]$vs; Fix = 'Install Visual Studio 2022 Build Tools with "Desktop development with C++", or pass -VsBuildTools.' },
        @{ Name = "Windows SDK $sdkVersion"; Ok = Test-Path "$kits\Include\$sdkVersion\um\windows.h"; Fix = "Install Windows SDK $sdkVersion (the engine's build scripts are patched to it)." },
        @{ Name = "Windows SDK $armSdkVersion ARM libraries"; Ok = Test-Path "$kits\Lib\$armSdkVersion\um\arm\onecore.lib"; Fix = "Install Windows 10 SDK $armSdkVersion with Visual Studio 2015's Universal Windows App tools; the engine links against it." },
        @{ Name = "ARM UCRT (Windows SDK $armUcrt)"; Ok = [bool]$armUcrt; Fix = 'Install Windows 10 SDK 10.0.14393 or 10.0.10586; SDKs from 10.0.22000 on have no 32-bit ARM libraries.' },
        @{ Name = 'Developer Mode (symbolic links for gclient)'; Ok = $devMode; Fix = 'Turn on Developer Mode in Windows settings.' }
    )
    foreach ($c in $checks) { Write-Host ('{0,-9} {1}{2}' -f $(if ($c.Ok) { '[ok]' } else { '[missing]' }), $c.Name, $(if ($c.Ok) { '' } else { ": $($c.Fix)" })) }
    -not ($checks | Where-Object { -not $_.Ok })
}

function Set-BuildEnvironment {
    $env:DEPOT_TOOLS_WIN_TOOLCHAIN = '0'
    $env:DEPOT_TOOLS_METRICS = '0'
    $vs = Find-VsBuildTools
    $env:GYP_MSVS_OVERRIDE_PATH = $vs
    $env:vs2022_install = $vs
    $depot = Find-DepotTools
    if (($env:PATH -split ';') -notcontains $depot) { $env:PATH = "$depot;$env:PATH" }
}

function Invoke-Step($file, [string[]]$arguments, $where) {
    Push-Location $where
    try { & $file @arguments; if ($LASTEXITCODE) { throw "$(Split-Path $file -Leaf) $($arguments -join ' ') failed with exit code $LASTEXITCODE." } }
    finally { Pop-Location }
}

# git apply needs a patch's own LF line ends, which a checkout with core.autocrlf turns into CRLF.
function Get-LfPatch($path) {
    $lf = Join-Path ([IO.Path]::GetTempPath()) "lf-$(Split-Path $path -Leaf)"
    [IO.File]::WriteAllText($lf, ([IO.File]::ReadAllText($path) -replace "`r`n", "`n"))
    $lf
}

function Install-Patch($name, $repoDir) {
    $patch = Get-LfPatch (Join-Path $PSScriptRoot $name)
    try {
        git -C $repoDir apply --reverse --check $patch 2>$null
        if ($LASTEXITCODE -eq 0) { "Patch $name`: applied already"; return }
        git -C $repoDir apply --check $patch
        if ($LASTEXITCODE) { throw "$name neither applies to $repoDir nor is applied there. Is the checkout at Flutter $flutterVersion?" }
        git -C $repoDir apply $patch
        if ($LASTEXITCODE) { throw "$name failed to apply in $repoDir." }
        "Patch $name`: applied"
    } finally { Remove-Item $patch }
}

function Get-Checkout {
    if (-not (Test-Path (Join-Path $FlutterRoot '.git'))) {
        "Cloning Flutter into $FlutterRoot"
        git clone --filter=blob:none https://github.com/flutter/flutter.git $FlutterRoot
        if ($LASTEXITCODE) { throw 'git clone failed.' }
    }
    git -C $FlutterRoot fetch --quiet origin $flutterVersion
    git -C $FlutterRoot -c core.longpaths=true checkout --quiet $flutterVersion
    if ($LASTEXITCODE) { throw "Cannot check out Flutter $flutterVersion." }
    $commit = git -C $FlutterRoot rev-parse HEAD
    $marker = Join-Path $engineSrc 'out\winphone-synced.txt'
    if ((Test-Path $marker) -and (Get-Content $marker -TotalCount 1) -eq $commit) {
        "The engine's sources are already synced for $flutterVersion."
        return
    }
    $gclient = Join-Path $FlutterRoot '.gclient'
    if (-not (Test-Path $gclient)) { Copy-Item (Join-Path $FlutterRoot 'engine\scripts\standard.gclient') $gclient }
    "Syncing the engine's sources (gclient sync); the first sync downloads about 10 GB."
    # --reset drops the patches in the synced repositories; they are applied again after the sync.
    Invoke-Step (Join-Path (Find-DepotTools) 'gclient.bat') @('sync', '--no-history', '--reset', '-j', "$Jobs") $FlutterRoot
    New-Item -ItemType Directory -Force (Split-Path $marker) | Out-Null
    Set-Content $marker $commit
}

"Prerequisites:"
$ready = Test-Prerequisites
$head = if (Test-Path (Join-Path $FlutterRoot '.git')) { git -C $FlutterRoot rev-parse HEAD 2>$null } else { $null }
$flutterCommit = if ($head) { git -C $FlutterRoot rev-list -n 1 "$flutterVersion" 2>$null } else { $null }
"Flutter checkout: $FlutterRoot, $(if (-not $head) { 'missing' } elseif ($head -eq $flutterCommit) { "at $flutterVersion" } else { "at $($head.Substring(0, 10)), not the pinned $flutterVersion" })"
if ($Check) { return }
if (-not $ready) { throw 'Install what is missing above, then run again.' }
Set-BuildEnvironment
if ($Checkout) {
    Get-Checkout
    # Get-Checkout leaves HEAD at the pinned release.
    $flutterCommit = git -C $FlutterRoot rev-parse HEAD
}
elseif (-not $head) { throw "No Flutter checkout at $FlutterRoot. Run with -Checkout to clone it and sync its sources." }
elseif ($head -ne $flutterCommit) { throw "The checkout is at $head; the patches need Flutter $flutterVersion. Check it out (git checkout $flutterVersion, then gclient sync) or use another folder." }
if (-not (Test-Path (Join-Path $engineSrc 'flutter\third_party\dart\.git'))) { throw "The engine's sources are not synced. Run with -Checkout." }

Install-Patch 'engine.patch' $FlutterRoot
Install-Patch 'dart.patch' (Join-Path $engineSrc 'flutter\third_party\dart')
Install-Patch 'boringssl.patch' (Join-Path $engineSrc 'flutter\third_party\boringssl\src')

$deps = [IO.File]::ReadAllText((Join-Path $FlutterRoot 'DEPS'))
function Get-DepsRevision([string]$name) {
    if ($deps -notmatch "'$name'\s*:\s*'([0-9a-f]{40})'") { throw "DEPS names no $name." }
    $Matches[1]
}
$dartRevision = Get-DepsRevision 'dart_revision'
$engineVersionFile = Join-Path $FlutterRoot 'bin\internal\engine.version'
$contentHash = if (Test-Path $engineVersionFile) { (Get-Content $engineVersionFile -TotalCount 1).Trim() }
               else { (& (Join-Path $FlutterRoot 'bin\internal\content_aware_hash.ps1') | Select-Object -Last 1).Trim() }
if ($contentHash -notmatch '^[0-9a-f]{40}$') { throw "Could not read the engine's content hash ($contentHash)." }
# The VM rejects kernels whose SDK hash differs from dart_sdk_verification_hash, so every stamp follows the checkout.
$stamps = [ordered]@{
    engine_version = $flutterCommit
    content_hash = $contentHash
    skia_version = Get-DepsRevision 'skia_revision'
    dart_version = $dartRevision
    dart_sdk_verification_hash = $dartRevision.Substring(0, 10)
}

$gn = Join-Path $engineSrc 'flutter\third_party\gn\gn.exe'
foreach ($name in $(if ($Mode -eq 'All') { 'Debug', 'Release' } else { $Mode })) {
    $build = $builds[$name]
    $out = Join-Path $engineSrc "out\$($build.Out)"
    New-Item -ItemType Directory -Force $out | Out-Null
    $gnArgs = ([IO.File]::ReadAllText((Join-Path $PSScriptRoot $build.Args)) -replace "`r`n", "`n") -replace '(?m)^concurrent_toolchain_jobs = \d+', "concurrent_toolchain_jobs = $Jobs"
    foreach ($key in $stamps.Keys) {
        if ($gnArgs -notmatch "(?m)^$key = ") { throw "$($build.Args) has no $key line." }
        $gnArgs = $gnArgs -replace "(?m)^$key = .*$", "$key = `"$($stamps[$key])`""
    }
    $argsFile = Join-Path $out 'args.gn'
    # An unchanged args.gn keeps ninja from regenerating every build file.
    $current = if (Test-Path $argsFile) { [IO.File]::ReadAllText($argsFile) -replace "`r`n", "`n" } else { $null }
    if ($current -ne $gnArgs) { [IO.File]::WriteAllText($argsFile, $gnArgs); "Wrote $argsFile" }
    "== $name engine in $out"
    Push-Location $engineSrc
    try { $gnLog = & $gn gen "out\$($build.Out)" 2>&1; $gnExit = $LASTEXITCODE } finally { Pop-Location }
    if ($gnExit) { $gnLog; throw "gn gen failed for $($build.Out)." }
    $gnLog | Select-String '^Done\.' | ForEach-Object Line
    Invoke-Step (Join-Path (Find-DepotTools) 'ninja.bat') (@('-C', "out\$($build.Out)") + $build.Targets) $engineSrc
    foreach ($file in $build.Files) { if (-not (Test-Path (Join-Path $out $file))) { throw "The $name build made no $file." } }
    "$name engine ready: $(($build.Files | ForEach-Object { $_ }) -join ', ')"
}
