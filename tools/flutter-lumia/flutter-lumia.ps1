# Builds a Flutter project for the Lumia 920 and installs it on the phone as its own app (docs/how-it-works.md).
#
#   flutter-lumia.ps1 -Project C:\code\my_app          the app compiled ahead of time (release engine)
#   flutter-lumia.ps1 -Project C:\code\my_app -Engine Debug   the debug engine, for hot reload with `flutter attach`
#   -Run starts the app once it is installed.
#   -RenderScale 0.75 has Flutter draw at that fraction of the screen's resolution, which the GPU
#   stretches to the screen; fewer pixels to draw makes frames faster and the picture softer.
#   -Remote builds in the test server (port 8820) that smoke-check.ps1 drives; the app then waits
#   for it instead of starting Flutter itself. The server's token is in build\lumia\remote-token.txt.
#
# Needs the phone on USB with Device Portal on and the per-user setup that `flutter-winphone setup`
# writes (tools/flutter-winphone/winphone-config.ps1): the Flutter checkout with the phone's
# engine builds (docs/engine.md), the runner template or Visual Studio 2015, and a signing certificate.
# The build fetches the packages the project names from pub.dev.
param(
    [Parameter(Mandatory = $true)] [string]$Project,
    [ValidateSet('Release', 'Debug')] [string]$Engine = 'Release',
    [switch]$Run,
    [ValidateRange(0.25, 1.0)] [double]$RenderScale = 1.0,
    [switch]$Remote,
    # Auto repackages the prebuilt runner when a template exists (no Visual Studio needed) and
    # otherwise builds the runner with MSBuild, which also saves the template. -Remote always builds.
    [ValidateSet('Auto', 'MSBuild', 'Repack')] [string]$Packager = 'Auto',
    [switch]$NoInstall,
    # A debug bundle already built from the project's winphone\main.dart, as an IDE run builds it.
    [string]$Bundle,
    # Only writes the entry point (flutter-winphone create).
    [switch]$EntryOnly,
    # Lets a release build serve its log to the PC as debug builds do (port 8182, behind a token).
    [switch]$Logs,
    # Removes an installed copy that is newer or the same version first, with its data.
    [switch]$Reinstall,
    # Compile-time values for String.fromEnvironment, each NAME=value.
    [string[]]$Define
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$runner = Join-Path $repo 'apps\FlutterRunnerUwp'
. (Join-Path $repo 'tools\flutter-winphone\winphone-config.ps1')
. (Join-Path $repo 'tools\flutter-winphone\winphone-icons.ps1')
. (Join-Path $repo 'tools\flutter-winphone\winphone-manifest.ps1')
. (Join-Path $repo 'tools\flutter-winphone\winphone-deploy.ps1')
$config = Get-WinPhoneConfig
Assert-WinPhoneFlutter $config
$flutterRoot = $config.FlutterRoot
$isDebug = $Engine -eq 'Debug'
$engineOut = "$flutterRoot\engine\src\out\win_$($Engine.ToLower())_arm"
$portal = 'http://127.0.0.1:10080'
$runnerTemplate = $config.RunnerTemplate
if ($Bundle -and -not $isDebug) { throw '-Bundle takes a debug bundle; add -Engine Debug.' }
# With tools/flutter-winphone/patches/flutter-framework.patch applied, apps see TargetPlatform.windowsPhone.
$windowsPhonePlatform = [bool](Select-String -Path "$flutterRoot\packages\flutter\lib\src\foundation\platform.dart" -Pattern 'windowsPhone' -SimpleMatch -Quiet)
# Each patches\<name>-<version>.patch is a pub package that `flutter-winphone setup` copies from the
# pub cache into the packages folder and patches (patches/NOTES.md).
$patchedPackages = @{}
foreach ($patch in Get-ChildItem (Join-Path $repo 'tools\flutter-winphone\patches') -Filter '*-*.patch') {
    if ($patch.BaseName -match '^(\w+)-(\d+\.\d+\.\d+)$') {
        $patchedPackages[$Matches[1]] = (Join-Path $config.PackagesDir $patch.BaseName).Replace('\', '/')
    }
}
$Define = Split-WinPhoneDefine $Define
$platformDefine = if ($windowsPhonePlatform) { @('--dart-define=flutter.windows_phone=true') } else { @() }
$platformDefine += @(foreach ($d in $Define) { "--dart-define=$d" })
$Project = (Resolve-Path $Project).Path
$name = (Select-String -Path (Join-Path $Project 'pubspec.yaml') -Pattern '^name:\s*(\S+)').Matches[0].Groups[1].Value
$identity = 'FlutterLumia.' + ($name -replace '[^A-Za-z0-9]', '-')
if ($identity.Length -gt 50) { $identity = $identity.Substring(0, 50) }
$pubVersion = (Select-String -Path (Join-Path $Project 'pubspec.yaml') -Pattern '^version:\s*([^\s+]+)(?:\+(\S+))?').Matches
$appVersion = if ($pubVersion) { $pubVersion[0].Groups[1].Value } else { '1.0.0' }
$buildNumber = if ($pubVersion -and $pubVersion[0].Groups[2].Success) { $pubVersion[0].Groups[2].Value } else { '1' }
$out = Join-Path $Project 'build\lumia'
New-Item -ItemType Directory -Force $out | Out-Null
$log = Join-Path $out 'build.log'
Set-Content $log "flutter-lumia $name $(Get-Date -Format s)"

function Step($text) { "== $text"; Add-Content $log "== $text" }

function Invoke-Logged($file, $arguments) {
    $output = & $file @arguments 2>&1
    $code = $LASTEXITCODE
    $output | ForEach-Object { "$_" } | Add-Content $log
    if ($code -ne 0) { throw "$(Split-Path $file -Leaf) failed with exit code $code; see $log" }
}

Step "asset bundle for $name"
# The bundle is built for the default Android target: for windows-x64 Flutter runs package build
# hooks with a Visual Studio C++ toolchain this PC does not have in the form Flutter looks for
# (docs/how-it-works.md). The assets are the same, and the plugin registrant picks each plugin's code at run
# time, so the Windows code runs on the phone.
if ($config.PubCache) { $env:PUB_CACHE = $config.PubCache }
$env:PATH = "$flutterRoot\bin;$env:PATH"
Push-Location $Project
try {
    Invoke-Logged 'cmd.exe' @('/c', 'flutter', 'pub', 'get')
    if ($windowsPhonePlatform) {
        # material_ui and cupertino_ui from pub.dev do not compile against a framework with
        # TargetPlatform.windowsPhone, so the project resolves the patched copies (docs/how-it-works.md).
        # A plugin is overridden only at the version that was patched, so the app's constraints hold.
        $resolved = @{}
        foreach ($p in (Get-Content (Join-Path $Project '.dart_tool\package_config.json') -Raw | ConvertFrom-Json).packages) {
            $resolved[$p.name] = if ($p.rootUri -match '-(\d+\.\d+\.\d+)/?$') { $Matches[1] } else { '' }
        }
        $wanted = @()
        foreach ($p in ($patchedPackages.Keys | Sort-Object)) {
            if (-not $resolved.ContainsKey($p)) { continue }
            $patched = ($patchedPackages[$p] -split '-')[-1]
            if ($resolved[$p] -eq $patched -or $p -in 'material_ui', 'cupertino_ui') {
                if ($resolved[$p] -ne $patched) { Write-Warning "$p $($resolved[$p]) is replaced by the patched $patched, the version the windowsPhone platform was tested with." }
                if (-not (Test-Path $patchedPackages[$p])) { throw "The patched $p is missing from $($config.PackagesDir); run flutter-winphone setup." }
            $wanted += $p
            } else {
                Write-Warning "$p $($resolved[$p]) has no windowsPhone patch (only $patched does); it may throw on the phone."
            }
        }
        $overridesFile = Join-Path $Project 'pubspec_overrides.yaml'
        $marker = '# Written by flutter-winphone'
        if ($wanted) {
            if ((Test-Path $overridesFile) -and -not (Get-Content $overridesFile -Raw).StartsWith($marker)) {
                throw "$overridesFile exists and was not written by flutter-winphone; add overrides for $($wanted -join ', ') to it by hand (see docs/how-it-works.md)."
            }
            $text = "$marker for the windowsPhone platform; do not commit it.`r`ndependency_overrides:`r`n" +
                (($wanted | ForEach-Object { "  ${_}:`r`n    path: $($patchedPackages[$_])" }) -join "`r`n") + "`r`n"
            if (-not (Test-Path $overridesFile) -or (Get-Content $overridesFile -Raw) -ne $text) {
                [IO.File]::WriteAllText($overridesFile, $text, [Text.UTF8Encoding]::new($false))
                Invoke-Logged 'cmd.exe' @('/c', 'flutter', 'pub', 'get')
            }
        }
    }
    # The entry point wraps the app's main to swap in phone versions of the plugins that need it.
    # Both engines start from it; for hot restart, run `flutter attach -t build\lumia\lumia_main.dart`.
    # Each package by name, and by name@major for those from pub.dev, whose folder names carry the version.
    $packages = @()
    foreach ($package in (Get-Content (Join-Path $Project '.dart_tool\package_config.json') -Raw | ConvertFrom-Json).packages) {
        $packages += $package.name
        if ($package.rootUri -match '-(\d+)\.\d+\.\d+[^/]*/?$') { $packages += "$($package.name)@$($Matches[1])" }
    }
    $entry = New-Object Collections.Generic.List[string]
    $kept = @()
    $keep = $true
    foreach ($line in (Get-Content (Join-Path $PSScriptRoot 'lumia_main.dart.in'))) {
        if ($line -match '^//@if (\S+)') {
            $choices = $Matches[1] -split '\|'
            $match = $choices | Where-Object { $packages -contains $_ } | Select-Object -First 1
            $keep = [bool]$match
            if ($keep) { $kept += ($match -split '@')[0] }
            continue
        }
        if ($line -eq '//@end') { $keep = $true; continue }
        if ($line -match '^//@works (.+)') { $kept += $Matches[1] -split '\s+'; continue }
        if ($keep) {
            $entry.Add($line.Replace('$ENTRY$', "package:$name/main.dart").Replace('$APPNAME$', $name).
                Replace('$PACKAGE$', $identity).Replace('$APPVERSION$', $appVersion).Replace('$BUILDNUMBER$', $buildNumber))
        }
    }
    # A project set up with flutter-winphone create keeps the entry at winphone\main.dart, where an
    # IDE run configuration can name it; it is rewritten only when it changes.
    $winphoneFolder = Join-Path $Project 'winphone'
    $entryFile = if (Test-Path $winphoneFolder) { Join-Path $winphoneFolder 'main.dart' } else { Join-Path $out 'lumia_main.dart' }
    $entryText = ($entry -join "`r`n") + "`r`n"
    if (-not (Test-Path $entryFile) -or (Get-Content $entryFile -Raw) -ne $entryText) {
        if ($Bundle) { Write-Warning "$entryFile changed with the project's packages; the IDE built from the old one, so run again." }
        [IO.File]::WriteAllText($entryFile, $entryText, [Text.UTF8Encoding]::new($false))
    }
    if ($EntryOnly) { "Wrote $entryFile."; return }
    if (-not $Bundle) { Invoke-Logged 'cmd.exe' (@('/c', 'flutter', 'build', 'bundle', '--debug', '-t', $entryFile) + $platformDefine) }
}
finally { Pop-Location }
# A plugin with Windows code and no section of lumia_main.dart.in for its version may fail on the
# phone when called.
$configFolder = [Uri]((Resolve-Path (Join-Path $Project '.dart_tool')).Path + '\')
$missing = @()
foreach ($package in (Get-Content (Join-Path $Project '.dart_tool\package_config.json') -Raw | ConvertFrom-Json).packages) {
    $pubspec = Join-Path ([Uri]::new($configFolder, $package.rootUri)).LocalPath 'pubspec.yaml'
    if (-not (Test-Path $pubspec)) { continue }
    # A windows: entry that only names a default_package leaves the Windows code to that package.
    if ((Get-Content $pubspec -Raw) -notmatch '(?ms)^  plugin:\s*$.*?^    platforms:\s*$.*?^      windows:[ \t]*\r?\n(.*?)(?=^ {0,6}\S|\z)') { continue }
    if ($Matches[1] -match 'default_package:') { continue }
    # jni comes in with the Android versions of plugins, and only Android calls it.
    if ($package.name -eq 'jni') { continue }
    if ($kept -notcontains $package.name) { $missing += $package.name }
}
if ($missing.Count) { Write-Warning "No phone version yet of these plugins, so calls into them may fail: $($missing -join ', ')" }
$bundle = if ($Bundle) { (Resolve-Path $Bundle).Path } else { Join-Path $Project 'build\flutter_assets' }

if (-not $isDebug) {
    Step 'Dart code compiled ahead of time for 32-bit ARM'
    # The frontend server call that `flutter assemble` makes for a windows-x64 release build,
    # then Flutter's ARM gen_snapshot (docs/engine.md "Release (AOT) build").
    $dart = "$flutterRoot\bin\cache\dart-sdk\bin"
    $dill = Join-Path $out 'app.dill'
    $arguments = @("$dart\snapshots\frontend_server_aot.dart.snapshot",
        '--sdk-root', "$flutterRoot\bin\cache\artifacts\engine\common\flutter_patched_sdk_product/",
        '--target=flutter', '--no-print-incremental-dependencies',
        '-Ddart.vm.profile=false', '-Ddart.vm.product=true', $(if ($windowsPhonePlatform) { '-Dflutter.windows_phone=true' } else { '-Dflutter.windows_phone=false' }),
        '--delete-tostring-package-uri=dart:ui', '--delete-tostring-package-uri=package:flutter',
        '--aot', '--tfa', '--target-os', 'windows',
        '--packages', (Join-Path $Project '.dart_tool\package_config.json'),
        '--output-dill', $dill, '--verbosity=error') + @(foreach ($d in $Define) { "-D$d" })
    $registrant = Join-Path $Project '.dart_tool\flutter_build\dart_plugin_registrant.dart'
    if (Test-Path $registrant) {
        $uri = ([Uri]$registrant).AbsoluteUri
        $arguments += '--source', $uri, '--source', 'package:flutter/src/dart_plugin_registrant.dart', "-Dflutter.dart_plugin_registrant=$uri"
        Add-Content $log "Dart plugin registrant: $registrant"
    }
    $arguments += ([Uri]$entryFile).AbsoluteUri
    Invoke-Logged "$dart\dartaotruntime.exe" $arguments
    Invoke-Logged "$engineOut\clang_x86\gen_snapshot.exe" @('--snapshot-kind=app-aot-elf', "--elf=$out\app.so", $dill)
}

Step 'package contents'
$assets = Join-Path $runner 'flutter_assets'
if (Test-Path $assets) { Remove-Item $assets -Recurse -Force }
New-Item -ItemType Directory $assets | Out-Null
Copy-Item "$bundle\*" $assets -Recurse -Exclude 'isolate_snapshot_data', 'vm_snapshot_data', 'kernel_blob.bin', '.last_build_id'
if ($RenderScale -lt 1) { Set-Content (Join-Path $assets 'lumia-render-scale.txt') $RenderScale.ToString([Globalization.CultureInfo]::InvariantCulture) }
if ($isDebug) {
    Copy-Item "$bundle\kernel_blob.bin" $assets
    # Engines from Flutter master start their VM service from this kernel in the assets path; 3.50 engines have it built in.
    if (Test-Path "$engineOut\vmservice_snapshot.dill") { Copy-Item "$engineOut\vmservice_snapshot.dill" $assets }
    # The VM service's auth code, chosen here so the PC knows the service's address (docs/how-it-works.md).
    $codeBytes = [byte[]]::new(8)
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($codeBytes)
    $vmServiceCode = [Convert]::ToBase64String($codeBytes).Replace('+', '-').Replace('/', '_')
    # With an IP-over-USB mapping for the service's port, the service listens on the phone's
    # loopback and the PC reaches it over USB; without one it needs the phone's Wi-Fi address.
    $route = if (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\IpOverUsb\*' -ErrorAction SilentlyContinue |
        Where-Object { $_.LocalPort -eq 8181 -and $_.DestinationPort -eq 8181 }) { 'usb' } else { 'wifi' }
    Set-Content (Join-Path $assets 'winphone-vm-service.txt') "$vmServiceCode`n$route" -NoNewline -Encoding ascii
    Set-Content (Join-Path $out 'vm-service-code.txt') $vmServiceCode -NoNewline -Encoding ascii
    Set-Content (Join-Path $out 'vm-service-route.txt') $route -NoNewline -Encoding ascii
} else {
    Copy-Item "$out\app.so" $assets
}
Remove-Item (Join-Path $out 'log-token.txt'), (Join-Path $out 'log-route.txt') -ErrorAction SilentlyContinue
if ($isDebug -or $Logs) {
    # The app serves its log to whoever has this token, so it is new for every build.
    $tokenBytes = [byte[]]::new(16)
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($tokenBytes)
    $logToken = [Convert]::ToBase64String($tokenBytes).Replace('+', '-').Replace('/', '_').TrimEnd('=')
    $logRoute = if (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\IpOverUsb\*' -ErrorAction SilentlyContinue |
        Where-Object { $_.LocalPort -eq 8182 -and $_.DestinationPort -eq 8182 }) { 'usb' } else { 'wifi' }
    Set-Content (Join-Path $assets 'winphone-log.txt') "$logToken`n$logRoute" -NoNewline -Encoding ascii
    Set-Content (Join-Path $out 'log-token.txt') $logToken -NoNewline -Encoding ascii
    Set-Content (Join-Path $out 'log-route.txt') $logRoute -NoNewline -Encoding ascii
}
Remove-Item (Join-Path $out 'remote-token.txt') -ErrorAction SilentlyContinue
if ($Remote) {
    # The test server on port 8820 answers only paths that start with this token (RemoteControl.h).
    $remoteBytes = [byte[]]::new(16)
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($remoteBytes)
    $remoteToken = [Convert]::ToBase64String($remoteBytes).Replace('+', '-').Replace('/', '_').TrimEnd('=')
    Set-Content (Join-Path $assets 'winphone-remote.txt') $remoteToken -NoNewline -Encoding ascii
    Set-Content (Join-Path $out 'remote-token.txt') $remoteToken -NoNewline -Encoding ascii
}
Copy-Item "$engineOut\flutter_engine.dll", "$engineOut\icudtl.dat" $runner
# FlutterHost.cpp includes the engine's embedder.h from where collect.ps1 puts it.
$embedder = Join-Path $repo 'apps\DartEngineUwp\out'
New-Item -ItemType Directory -Force $embedder | Out-Null
Copy-Item "$flutterRoot\engine\src\flutter\shell\platform\embedder\embedder.h" $embedder

# Each project is its own app, versioned from its pubspec (winphone-manifest.ps1).
$md5 = [Security.Cryptography.MD5]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($identity))
$productId = ([Guid]::new($md5)).ToString()
$version = Get-WinPhoneAppVersion $Project -TimeStamp:$isDebug
# Location only for apps with geolocator, since the phone asks the user for it; restricted
# capabilities only for apps that name them in pubspec.yaml.
$deviceCapabilities = @(if ($packages -contains 'geolocator_windows') { 'location' })
$restrictedCapabilities = Get-WinPhoneCapabilities $Project
$cert = Get-WinPhoneCertificate $config
# The package's publisher has to be the signing certificate's subject.
$publisher = $cert.Subject
$publisherName = ($publisher -replace '^CN=', '') -replace ',.*$', ''
$manifest = (Get-Content (Join-Path $runner 'Package.appxmanifest.in') -Raw -Encoding utf8).
    Replace('$PUBLISHER$', [Security.SecurityElement]::Escape($publisher)).Replace('$PUBLISHERNAME$', [Security.SecurityElement]::Escape($publisherName)).
    Replace('$IDENTITY$', $identity).Replace('$VERSION$', $version).Replace('$PRODUCTID$', $productId).Replace('$NAME$', $name)
[xml]$manifestXml = $manifest
Set-WinPhoneManifestCapabilities $manifestXml -Restricted $restrictedCapabilities -Device $deviceCapabilities
$manifestXml.Save((Join-Path $runner 'Package.appxmanifest'))

Step "app package $identity $version$(if ($restrictedCapabilities.Count) { ", restricted capabilities: $($restrictedCapabilities -join ', ')" })"
# The packaging tools of the newest Windows 10 SDK; WinAppDeployCmd stays the 14393 one, since the
# 26100 one fails against this phone (docs/how-it-works.md).
$sdkTools = $config.SdkTools
if (-not $sdkTools) { throw 'No Windows 10 SDK packaging tools (makeappx) found; install the Windows SDK.' }
$useTemplate = -not $Remote -and -not $Packager.Equals('MSBuild') -and (Test-Path (Join-Path $runnerTemplate 'AppxManifest.xml'))
if ($Packager -eq 'Repack' -and -not $useTemplate) { throw "No runner template at $runnerTemplate; build once with -Packager MSBuild." }
if ($useTemplate) {
    $saved = (Get-Item (Join-Path $runnerTemplate 'runner-source.txt') -ErrorAction SilentlyContinue).LastWriteTime
    $newest = Get-ChildItem (Join-Path $repo 'apps\FlutterRunnerUwp'), (Join-Path $repo 'apps\ThumbTestUwp') -File -Include *.cpp, *.h, *.xaml, *.vcxproj -Recurse -Depth 0 |
        Sort-Object LastWriteTime | Select-Object -Last 1
    if ($saved -and $newest.LastWriteTime -gt $saved) {
        Write-Warning "$($newest.Name) changed after the runner template was saved; this build uses the old runner. Build with -Packager MSBuild to refresh it."
    }
}
$appx = Join-Path $out "$identity.appx"
if ($useTemplate) {
    # The runner is the same for every app, so its prebuilt files go into a new package with this
    # app's manifest, assets and resource index, and Visual Studio is not needed (docs/how-it-works.md).
    $layout = Join-Path $out 'layout'
    if (Test-Path $layout) { Remove-Item $layout -Recurse -Force }
    New-Item -ItemType Directory $layout | Out-Null
    Get-ChildItem $runnerTemplate -Exclude 'runner-source.txt' | Copy-Item -Destination $layout -Recurse
    Copy-Item "$engineOut\flutter_engine.dll", "$engineOut\icudtl.dat" $layout
    Copy-Item $assets (Join-Path $layout 'flutter_assets') -Recurse
    $icons = Copy-WinPhoneIcons $Project (Join-Path $layout 'Assets')
    if ($icons) { Add-Content $log "icons: $icons from winphone\Assets" }
    $manifestPath = Join-Path $layout 'AppxManifest.xml'
    [xml]$m = Get-Content $manifestPath -Raw
    $m.Package.Identity.Name = $identity
    $m.Package.Identity.Version = $version
    $m.Package.Identity.Publisher = $publisher
    $m.Package.Properties.PublisherDisplayName = $publisherName
    $m.Package.PhoneIdentity.PhoneProductId = $productId
    $m.Package.Properties.DisplayName = $name
    $m.Package.Applications.Application.VisualElements.DisplayName = $name
    $m.Package.Applications.Application.VisualElements.Description = "$name, a Flutter app"
    Set-WinPhoneManifestCapabilities $m -Restricted $restrictedCapabilities -Device $deviceCapabilities
    $m.Save($manifestPath)
    # The qualifiers Visual Studio indexes with; makepri's own defaults leave the logos without a
    # candidate, and the install fails with 0x80073B0C.
    $qualifiers = 'Language=en-US Contrast=standard Scale=200 HomeRegion=001 TargetSize=256 LayoutDirection=LTR DXFeatureLevel=DX9 Configuration= AlternateForm= Platform=UAP'.Split(' ') |
        ForEach-Object { $n, $v = $_ -split '=', 2; "      <qualifier name=`"$n`" value=`"$v`" />" }
    $priConfig = Join-Path $out 'priconfig.xml'
    Set-Content $priConfig -Encoding utf8 @"
<?xml version="1.0" encoding="utf-8"?>
<resources targetOsVersion="10.0.0" majorVersion="1">
  <index root="\" startIndexAt="\">
    <default>
$($qualifiers -join "`r`n")
    </default>
    <indexer-config type="folder" foldernameAsQualifier="true" filenameAsQualifier="true" qualifierDelimiter="." />
  </index>
</resources>
"@
    Invoke-Logged "$sdkTools\makepri.exe" @('new', '/pr', $layout, '/cf', $priConfig, '/mn', $manifestPath, '/of', (Join-Path $layout 'resources.pri'), '/o')
    Invoke-Logged "$sdkTools\makeappx.exe" @('pack', '/d', $layout, '/p', $appx, '/o')
} else {
    $msbuild = $config.MSBuild
    if (-not (Test-Path $msbuild)) { throw "No runner template at $runnerTemplate and no Visual Studio 2015 MSBuild to build one; see flutter-winphone setup." }
    # The project's icons go into the runner's tracked Assets for this build only, and the
    # placeholders come back afterwards, so the checkout and the saved template keep them.
    $runnerAssets = Join-Path $runner 'Assets'
    $placeholders = Join-Path $out 'runner-assets'
    function Restore-Placeholders {
        foreach ($file in Get-ChildItem $placeholders -File) {
            $target = Join-Path $runnerAssets $file.Name
            if ((Get-FileHash $target).Hash -eq (Get-FileHash $file.FullName).Hash) { continue }
            Copy-Item $file.FullName $target -Force
            (Get-Item $target).LastWriteTime = Get-Date
        }
    }
    # A copy left by a build that was stopped holds the placeholders that build swapped out.
    if (Test-Path $placeholders) { Restore-Placeholders; Remove-Item $placeholders -Recurse -Force }
    Copy-Item $runnerAssets $placeholders -Recurse
    try {
        $icons = Copy-WinPhoneIcons $Project $runnerAssets
        if ($icons) { Add-Content $log "icons: $icons from winphone\Assets" }
        Invoke-Logged $msbuild @((Join-Path $runner 'FlutterRunnerUwp.vcxproj'), '/p:Configuration=Release', '/p:Platform=ARM',
            '/p:AppxBundle=Never', '/p:AppxPackageSigningEnabled=false', "/p:FlutterRunnerRemote=$(if ($Remote) { 'true' } else { 'false' })",
            '/v:minimal', '/nologo')
    } finally {
        Restore-Placeholders
    }
    $built = Join-Path $runner "AppPackages\FlutterRunnerUwp\FlutterRunnerUwp_$($version)_ARM_Test\FlutterRunnerUwp_$($version)_ARM.appx"
    if (-not (Test-Path $built)) { throw "The build made no package at $built" }
    Copy-Item $built $appx
    # Each build leaves a 17 MB package folder named by its version; 116 of them filled C: once.
    Remove-Item (Split-Path $built) -Recurse -Force
    if (-not $Remote) {
        # Keep the runner's own files as the template that later builds repackage.
        $unpacked = Join-Path $out 'runner-unpacked'
        if (Test-Path $unpacked) { Remove-Item $unpacked -Recurse -Force }
        Invoke-Logged "$sdkTools\makeappx.exe" @('unpack', '/p', $appx, '/d', $unpacked, '/o')
        if (Test-Path $runnerTemplate) { Remove-Item $runnerTemplate -Recurse -Force }
        New-Item -ItemType Directory -Force $runnerTemplate | Out-Null
        Copy-Item (Join-Path $unpacked 'FlutterRunnerUwp.exe'), (Join-Path $unpacked 'FlutterRunnerUwp.winmd'),
            (Join-Path $unpacked 'AppxManifest.xml') $runnerTemplate
        # The placeholders, not this app's icons, so that later apps start from them.
        Copy-Item $placeholders (Join-Path $runnerTemplate 'Assets') -Recurse
        Copy-Item (Join-Path $runner 'ARM\Release\App.xbf'), (Join-Path $runner 'ARM\Release\MainPage.xbf') $runnerTemplate
        $commit = git -C $repo log -1 --format=%h -- apps/FlutterRunnerUwp apps/ThumbTestUwp 2>$null
        $exportNote = Join-Path $repo 'EXPORT.txt'
        if (-not $commit -and (Test-Path $exportNote)) { $commit = (Get-Content $exportNote -TotalCount 1) }
        Set-Content (Join-Path $runnerTemplate 'runner-source.txt') "FlutterRunnerUwp from $commit (uncommitted changes possible), packaged $(Get-Date -Format s)"
        Remove-Item $unpacked -Recurse -Force
    }
    Remove-Item $placeholders -Recurse -Force
}
Invoke-Logged "$sdkTools\signtool.exe" @('sign', '/fd', 'SHA256', '/sha1', $cert.Thumbprint, '/s', 'My', $appx)
if ($NoInstall) { "Built $appx ($($Engine.ToLower()) engine)."; return }

Step 'install on the phone'
if (-not $config.DeployCmd) { throw 'WinAppDeployCmd 10.0.14393 was not found; see flutter-winphone doctor.' }
Install-WinPhoneAppx -Appx $appx -DeployCmd $config.DeployCmd -Portal $portal -VCLibs $config.VCLibs -Reinstall:$Reinstall -Log $log
"Installed $name as $identity $version ($($Engine.ToLower()) engine). It is in the phone's app list as $name."

if ($Run) {
    $packages = (Invoke-WebRequest "$portal/api/app/packagemanager/packages" -UseBasicParsing -TimeoutSec 30).Content | ConvertFrom-Json
    $app = $packages.InstalledPackages | Where-Object Name -eq $name | Select-Object -First 1
    if (-not $app) { throw "Device Portal does not list $name." }
    $b64 = { param($t) [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($t)) }
    Invoke-WebRequest "$portal/api/taskmanager/app?appid=$(& $b64 $app.PackageRelativeId)&package=$(& $b64 $app.PackageFullName)" -Method Post -UseBasicParsing -TimeoutSec 60 | Out-Null
    "Started $name."
}
