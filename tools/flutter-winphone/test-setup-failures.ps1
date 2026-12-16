# Checks that flutter-winphone setup cleans up when a package patch fails: a patch that does not
# apply, and a packages folder inside another git work tree, where git apply skips every path.
# It runs setup from a scratch copy of the tool with its own settings file, so your settings,
# packages and certificate stay as they are.
#
#   test-setup-failures.ps1
param([string]$Scratch = (Join-Path ([IO.Path]::GetTempPath()) 'flutter-winphone-setup-test'))
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'winphone-config.ps1')
$mine = Get-WinPhoneConfig
Assert-WinPhoneFlutter $mine
if (-not $mine.CertificateThumbprint) { throw 'Run flutter-winphone setup first, so the test can reuse your certificate.' }

if (Test-Path $Scratch) { Remove-Item $Scratch -Recurse -Force }
$tool = Join-Path $Scratch 'home\tools\flutter-winphone'
New-Item -ItemType Directory (Split-Path $tool) | Out-Null
Copy-Item $PSScriptRoot $tool -Recurse
Remove-Item (Join-Path $tool 'winphone_ui'), (Join-Path $tool 'platform_check') -Recurse -Force -ErrorAction SilentlyContinue
$saved = $env:FLUTTER_WINPHONE_CONFIG
$env:FLUTTER_WINPHONE_CONFIG = Join-Path $Scratch 'config.json'
$cli = Join-Path $tool 'flutter-winphone.ps1'
$patch = Get-ChildItem (Join-Path $tool 'patches') -Filter 'cupertino_ui-*.patch' | Select-Object -First 1
$package = $patch.BaseName
$good = [IO.File]::ReadAllText($patch.FullName)
$failures = 0

function Invoke-Setup($packages) {
    $start = (Get-Location).Path
    $message = $null
    $setupArgs = @{ FlutterRoot = $mine.FlutterRoot; PackagesDir = $packages; CertificateThumbprint = $mine.CertificateThumbprint }
    if ($mine.PubCache) { $setupArgs.PubCache = $mine.PubCache }
    try { & $cli setup @setupArgs *>&1 | Out-Null } catch { $message = $_.Exception.Message }
    [pscustomobject]@{ Message = $message; CwdRestored = ((Get-Location).Path -eq $start) }
}

function Test-Case($name, [bool]$ok) {
    "{0,-6} {1}" -f $(if ($ok) { '[ok]' } else { '[FAIL]' }), $name
    if (-not $ok) { $script:failures++ }
}

try {
    $mangled = [regex]::Replace($good, '(?m)^ (.*\S)$', ' $1 // changed', 1)
    [IO.File]::WriteAllText($patch.FullName, $mangled)
    $packages = Join-Path $Scratch 'packages'
    $r = Invoke-Setup $packages
    Test-Case "a patch that does not apply stops setup: $($r.Message)" ($r.Message -match 'does not apply')
    Test-Case 'the unpatched copy is removed' (-not (Test-Path (Join-Path $packages $package)))
    Test-Case 'the working folder is restored' $r.CwdRestored
    [IO.File]::WriteAllText($patch.FullName, $good)
    $r = Invoke-Setup $packages
    Test-Case 'setup succeeds once the patch is fixed' (-not $r.Message)

    $tree = Join-Path $Scratch 'worktree'
    New-Item -ItemType Directory $tree | Out-Null
    git -C $tree init -q
    $inside = Join-Path $tree 'packages'
    $r = Invoke-Setup $inside
    Test-Case "a packages folder inside a git work tree stops setup: $($r.Message)" ($r.Message -match 'changed nothing')
    Test-Case 'the unpatched copy is removed' (-not (Test-Path (Join-Path $inside $package)))
    Test-Case 'the working folder is restored' $r.CwdRestored
} finally {
    $env:FLUTTER_WINPHONE_CONFIG = $saved
    Remove-Item $Scratch -Recurse -Force -ErrorAction SilentlyContinue
}
if ($failures) { throw "$failures check(s) failed." }
'All checks passed.'
