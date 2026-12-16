# Builds what a release ships, on the Windows build PC: both phone engines, the runner template, and one zip
# with a manifest. release.yml runs it; it also runs by hand:
#   scripts\release-build.ps1 -Version 0.1.0 -Out D:\ci\out
# It uses its own Flutter checkout (-FlutterRoot, default D:\ci\flutter) and its own settings file, so the
# PC's everyday checkout and settings are never touched. The Flutter is the one flutter.version names.
param(
    [Parameter(Mandatory)] [string]$Version,
    [Parameter(Mandatory)] [string]$Out,
    [string]$FlutterRoot = 'D:\ci\flutter',
    [string]$Work = 'D:\ci',
    [string]$DepotTools = 'D:\src\depot_tools'
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot
$engineTools = Join-Path $repo 'tools\flutter-engine'
$flutterVersion = (Get-Content (Join-Path $repo 'flutter.version') -TotalCount 1).Trim()
$engineSrc = Join-Path $FlutterRoot 'engine\src'
$patched = @(
    @{ Patch = 'engine.patch'; Repo = $FlutterRoot },
    @{ Patch = 'dart.patch'; Repo = Join-Path $engineSrc 'flutter\third_party\dart' },
    @{ Patch = 'boringssl.patch'; Repo = Join-Path $engineSrc 'flutter\third_party\boringssl\src' }
)

function Step($text) { Write-Host "== $text" }
function Invoke-Checked($file, [string[]]$arguments) {
    & $file @arguments
    if ($LASTEXITCODE) { throw "$(Split-Path $file -Leaf) $($arguments -join ' ') failed with exit code $LASTEXITCODE." }
}

# Takes a repository back to its commit, removing the files a patch added, so a new version checks out cleanly.
function Reset-Patched($entry, $patchDir) {
    if (-not (Test-Path (Join-Path $entry.Repo '.git'))) { return }
    git -C $entry.Repo reset --hard --quiet
    $lines = Get-Content (Join-Path $patchDir $entry.Patch)
    for ($i = 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i - 1] -eq '--- /dev/null' -and $lines[$i] -match '^\+\+\+ b/(.+)$') {
            Remove-Item (Join-Path $entry.Repo $Matches[1]) -Force -ErrorAction SilentlyContinue
        }
    }
}

New-Item -ItemType Directory -Force $Out | Out-Null
$want = if (Test-Path (Join-Path $FlutterRoot '.git')) {
    git -C $FlutterRoot fetch --quiet origin $flutterVersion 2>$null
    git -C $FlutterRoot rev-list -n 1 "$flutterVersion"
}
$head = if (Test-Path (Join-Path $FlutterRoot '.git')) { git -C $FlutterRoot rev-parse HEAD } else { $null }
if ($head -and $head -ne $want) {
    Step "moving $FlutterRoot from $($head.Substring(0, 10)) to Flutter $flutterVersion"
    foreach ($entry in $patched) { Reset-Patched $entry $engineTools }
    git -C $FlutterRoot clean -fdq -- packages
}

Step "engines for Flutter $flutterVersion"
Invoke-Checked 'pwsh' @('-NoProfile', '-File', (Join-Path $engineTools 'build-engine.ps1'), '-FlutterRoot', $FlutterRoot, '-DepotTools', $DepotTools, '-Checkout')

Step 'framework patch and the Dart checks'
$frameworkPatch = Join-Path $repo 'tools\flutter-winphone\patches\flutter-framework.patch'
$lf = Join-Path $Work 'flutter-framework.lf.patch'
[IO.File]::WriteAllText($lf, ([IO.File]::ReadAllText($frameworkPatch) -replace "`r`n", "`n"))
git -C $FlutterRoot apply --reverse --check $lf 2>$null
if ($LASTEXITCODE) {
    Invoke-Checked 'git' @('-C', $FlutterRoot, 'apply', $lf)
    # The patch changes flutter_tools, whose snapshot is keyed on the git revision alone.
    Remove-Item (Join-Path $FlutterRoot 'bin\cache\flutter_tools.stamp') -ErrorAction SilentlyContinue
}
$bash = Join-Path $env:ProgramFiles 'Git\bin\bash.exe'
$env:FLUTTER = "$FlutterRoot\bin\flutter.bat"
$env:DART = "$FlutterRoot\bin\dart.bat"
$env:PUB_CACHE = Join-Path $Work 'pub-cache'
Invoke-Checked $bash @((Join-Path $repo 'scripts\check.sh'))

Step 'runner template, and the gallery packaged with it'
$template = Join-Path $Out 'runner'
$userConfig = Get-Content (Join-Path $env:APPDATA 'flutter-winphone\config.json') -Raw | ConvertFrom-Json
$ciConfig = Join-Path $Work 'config.json'
[ordered]@{
    home = $repo; flutterRoot = $FlutterRoot; depotTools = $DepotTools; pubCache = $env:PUB_CACHE
    packagesDir = Join-Path $Work 'packages'; runnerTemplate = $template
    certificateThumbprint = $userConfig.certificateThumbprint
} | ConvertTo-Json | Set-Content $ciConfig -Encoding utf8
$env:FLUTTER_WINPHONE_CONFIG = $ciConfig
if (Test-Path $template) { Remove-Item $template -Recurse -Force }
Invoke-Checked 'pwsh' @('-NoProfile', '-File', (Join-Path $repo 'tools\flutter-lumia\flutter-lumia.ps1'),
    '-Project', (Join-Path $repo 'tools\flutter-winphone\winphone_ui\example'), '-Packager', 'MSBuild', '-NoInstall')
if (-not (Test-Path (Join-Path $template 'AppxManifest.xml'))) { throw "No runner template was saved in $template." }

Step 'zip and manifest'
$stage = Join-Path $Out 'stage'
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
$files = @{
    'win_release_arm' = @('flutter_engine.dll', 'icudtl.dat', 'clang_x86\gen_snapshot.exe')
    'win_debug_arm'   = @('flutter_engine.dll', 'icudtl.dat')
}
foreach ($dir in $files.Keys) {
    foreach ($file in $files[$dir]) {
        $target = Join-Path $stage "engine\$dir\$file"
        New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
        Copy-Item (Join-Path $engineSrc "out\$dir\$file") $target
    }
}
Copy-Item $template (Join-Path $stage 'runner') -Recurse
# The engine's license file lists every library inside flutter_engine.dll and gen_snapshot.exe; their licenses ask
# for it to travel with the binaries.
$licenses = Join-Path $stage 'licenses'
New-Item -ItemType Directory -Force $licenses | Out-Null
$engineLicense = Join-Path $engineSrc 'flutter\sky\packages\sky_engine\LICENSE'
if (-not (Test-Path $engineLicense)) { throw "No engine license file at $engineLicense." }
Copy-Item $engineLicense (Join-Path $licenses 'flutter-engine-LICENSE.txt')
Copy-Item (Join-Path $repo 'LICENSE') (Join-Path $licenses 'flutter-winphone-LICENSE.txt')
Copy-Item (Join-Path $repo 'THIRD_PARTY_NOTICES.md') (Join-Path $licenses 'THIRD_PARTY_NOTICES.md')

# Build paths end up inside binaries; none may name this PC or its user.
$private = @($env:USERNAME, $env:COMPUTERNAME) | Where-Object { $_ }
foreach ($file in Get-ChildItem $stage -Recurse -File) {
    $text = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($file.FullName))
    foreach ($word in $private) {
        if ($text -match "(?i)(?<![a-z0-9])$([regex]::Escape($word))(?![a-z0-9])") { throw "$($file.Name) contains '$word'." }
    }
}

$commit = git -C $FlutterRoot rev-parse HEAD
$zipName = "flutter-winphone-$Version-engine.zip"
$zip = Join-Path $Out $zipName
if (Test-Path $zip) { Remove-Item $zip }
$sha = @{}
foreach ($file in Get-ChildItem $stage -Recurse -File) {
    $sha[$file.FullName.Substring($stage.Length + 1).Replace('\', '/')] = (Get-FileHash $file.FullName -Algorithm SHA256).Hash.ToLower()
}
$manifest = [ordered]@{
    version = $Version
    flutter = $flutterVersion
    flutterCommit = $commit
    patches = [ordered]@{}
    files = [ordered]@{}
}
foreach ($p in @('tools/flutter-engine/engine.patch', 'tools/flutter-engine/dart.patch', 'tools/flutter-engine/boringssl.patch', 'tools/flutter-winphone/patches/flutter-framework.patch')) {
    $manifest.patches[$p] = (Get-FileHash (Join-Path $repo $p) -Algorithm SHA256).Hash.ToLower()
}
foreach ($k in ($sha.Keys | Sort-Object)) { $manifest.files[$k] = $sha[$k] }
$manifest | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $stage 'manifest.json') -Encoding utf8
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip
$manifest['zip'] = [ordered]@{ name = $zipName; sha256 = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower(); size = (Get-Item $zip).Length }
$manifest | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $Out 'manifest.json') -Encoding utf8
Remove-Item $stage -Recurse -Force
"Release $Version for Flutter $flutterVersion ($($commit.Substring(0, 10))): $zip, $(Join-Path $Out 'manifest.json')"
