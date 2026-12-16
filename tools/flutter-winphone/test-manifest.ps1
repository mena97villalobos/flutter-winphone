# Checks winphone-manifest.ps1 on scratch projects: the package version from pubspec.yaml, the
# capabilities key, and the manifest both packaging paths write (the MSBuild one from
# Package.appxmanifest.in, the runner template one from a saved AppxManifest.xml). Also checks the
# parts of winphone-deploy.ps1 that need no phone (a package's identity and the install messages)
# and how winphone-config.ps1 splits -Define values.
# It needs no phone, Flutter checkout or settings.
#
#   test-manifest.ps1
param([string]$Scratch = (Join-Path ([IO.Path]::GetTempPath()) 'flutter-winphone-manifest-test'))
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'winphone-manifest.ps1')
. (Join-Path $PSScriptRoot 'winphone-deploy.ps1')
. (Join-Path $PSScriptRoot 'winphone-config.ps1')
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$failures = 0

function Test-Case($name, [bool]$ok) {
    "{0,-6} {1}" -f $(if ($ok) { '[ok]' } else { '[FAIL]' }), $name
    if (-not $ok) { $script:failures++ }
}

function New-Project($name, $pubspec) {
    $dir = Join-Path $Scratch $name
    New-Item -ItemType Directory -Force $dir | Out-Null
    Set-Content (Join-Path $dir 'pubspec.yaml') "name: $name`r`n$pubspec" -Encoding utf8
    $dir
}

function Get-Error([scriptblock]$block) {
    try { & $block | Out-Null; $null } catch { $_.Exception.Message }
}

if (Test-Path $Scratch) { Remove-Item $Scratch -Recurse -Force }

# Version.
Test-Case 'MAJOR.MINOR.PATCH+build becomes MAJOR.MINOR.PATCH.0' ((Get-WinPhoneAppVersion (New-Project 'v1' 'version: 0.1.0+3')) -eq '0.1.0.0')
Test-Case 'a version without +build' ((Get-WinPhoneAppVersion (New-Project 'v2' 'version: 12.0.999')) -eq '12.0.999.0')
Test-Case 'a quoted version' ((Get-WinPhoneAppVersion (New-Project 'v3' "version: '1.2.3+4'")) -eq '1.2.3.0')
Test-Case 'a version part over 999 is refused' ((Get-Error { Get-WinPhoneAppVersion (New-Project 'v4' 'version: 1.1000.0') }) -match 'each part 0 to 999')
Test-Case 'a two-part version is refused' ((Get-Error { Get-WinPhoneAppVersion (New-Project 'v5' 'version: 1.2') }) -match 'MAJOR.MINOR.PATCH')
Test-Case 'a pre-release suffix is refused' ((Get-Error { Get-WinPhoneAppVersion (New-Project 'v6' 'version: 1.0.0-beta.1') }) -match 'MAJOR.MINOR.PATCH')
$at = [datetime]'2026-12-12T10:00:01'
Test-Case 'no version: the time stamp' ((Get-WinPhoneAppVersion (New-Project 'v7' 'description: none') -Now $at) -eq '1.345.18000.0')
Test-Case '-TimeStamp overrides the pubspec version' ((Get-WinPhoneAppVersion (Join-Path $Scratch 'v1') -TimeStamp -Now $at) -eq '1.345.18000.0')
Test-Case 'the time stamp rises every 2 s' ((Compare-WinPhoneVersion (Get-WinPhoneAppVersion (Join-Path $Scratch 'v7') -Now $at.AddSeconds(2)) '1.345.18000.0') -gt 0)
Test-Case 'versions compare part by part' ((Compare-WinPhoneVersion '0.10.0.0' '0.9.0.0') -gt 0 -and (Compare-WinPhoneVersion '0.1.0.0' '1.345.18000.0') -lt 0 -and (Compare-WinPhoneVersion '0.1.0.0' '0.1.0.0') -eq 0)

# Capabilities.
$block = New-Project 'c1' "flutter_winphone:`r`n  capabilities:`r`n    - packageManagement   # installs packages`r`nflutter_winphone_icons:`r`n  image_path: x.png`r`n"
Test-Case 'a block list' ((Get-WinPhoneCapabilities $block) -join ',' -eq 'packageManagement')
$inline = New-Project 'c2' "flutter_winphone:`r`n  capabilities: [packageManagement]`r`n"
Test-Case 'an inline list' ((Get-WinPhoneCapabilities $inline) -join ',' -eq 'packageManagement')
$none = New-Project 'c3' "flutter_winphone_icons:`r`n  image_path: x.png`r`n"
Test-Case 'no key: no restricted capability' ((Get-WinPhoneCapabilities $none).Count -eq 0)
$empty = New-Project 'c4' "flutter_winphone:`r`n  capabilities: []`r`n"
Test-Case 'an empty list' ((Get-WinPhoneCapabilities $empty).Count -eq 0)
Test-Case 'an unknown capability is refused' ((Get-Error { Get-WinPhoneCapabilities (New-Project 'c5' "flutter_winphone:`r`n  capabilities: [broadFileSystemAccess]`r`n") }) -match 'knows only packageManagement')
Test-Case 'names are case sensitive, as in the manifest' ((Get-Error { Get-WinPhoneCapabilities (New-Project 'c6' "flutter_winphone:`r`n  capabilities: [packagemanagement]`r`n") }) -match 'knows only')

# The manifest. The MSBuild path fills in Package.appxmanifest.in; the template path edits a saved
# AppxManifest.xml, which may come from an app that had the capability.
function Read-Manifest([xml]$m) {
    $root = $m.DocumentElement
    $caps = @($root.Capabilities.ChildNodes | Where-Object NodeType -eq 'Element')
    [pscustomobject]@{
        Rescap     = @($caps | Where-Object NamespaceURI -eq $WinPhoneRescapNamespace | ForEach-Object Name)
        Device     = @($caps | Where-Object LocalName -eq 'DeviceCapability' | ForEach-Object Name)
        Order      = ($caps | ForEach-Object { "$($_.Prefix):$($_.Name)".TrimStart(':') }) -join ' '
        Declared   = $root.HasAttribute('xmlns:rescap')
        Ignorable  = $root.GetAttribute('IgnorableNamespaces')
    }
}
$source = (Get-Content (Join-Path $repo 'apps\FlutterRunnerUwp\Package.appxmanifest.in') -Raw -Encoding utf8).
    Replace('$PUBLISHER$', 'CN=test').Replace('$PUBLISHERNAME$', 'test').Replace('$IDENTITY$', 'FlutterLumia.test').
    Replace('$VERSION$', '0.1.0.0').Replace('$PRODUCTID$', [guid]::Empty.ToString()).Replace('$NAME$', 'test')
Test-Case 'Package.appxmanifest.in has no placeholder left' ($source -cnotmatch '\$[A-Z]+\$')

[xml]$plain = $source
Set-WinPhoneManifestCapabilities $plain
$r = Read-Manifest $plain
Test-Case 'MSBuild path, no key: no rescap namespace or capability' ($r.Rescap.Count -eq 0 -and -not $r.Declared -and $r.Ignorable -eq 'uap mp' -and $r.Device.Count -eq 0)

[xml]$asked = $source
Set-WinPhoneManifestCapabilities $asked -Restricted 'packageManagement' -Device 'location'
$r = Read-Manifest $asked
Test-Case 'MSBuild path, key and location: both, restricted before device' ($r.Order -eq 'internetClient privateNetworkClientServer codeGeneration rescap:packageManagement location')
Test-Case 'MSBuild path: rescap declared and ignorable' ($r.Declared -and $r.Ignorable -eq 'uap mp rescap')
$text = Join-Path $Scratch 'Package.appxmanifest'
$asked.Save($text)
Test-Case 'the saved manifest names the capability with the rescap prefix' ((Get-Content $text -Raw) -match '<rescap:Capability Name="packageManagement"\s*/>' -and (Get-Content $text -Raw) -match "xmlns:rescap=`"$([regex]::Escape($WinPhoneRescapNamespace))`"")

# A template saved from an app with the capability and location, as VS writes it (build namespace too).
[xml]$saved = $source.Replace('IgnorableNamespaces="uap mp"', 'xmlns:build="http://schemas.microsoft.com/developer/appx/2015/build" IgnorableNamespaces="uap mp build"')
Set-WinPhoneManifestCapabilities $saved -Restricted 'packageManagement' -Device 'location'
$template = $saved.OuterXml
[xml]$m = $template
Set-WinPhoneManifestCapabilities $m
$r = Read-Manifest $m
Test-Case 'template path, no key: the template''s capability and namespace go' ($r.Rescap.Count -eq 0 -and -not $r.Declared -and $r.Ignorable -eq 'uap mp build' -and $r.Device.Count -eq 0)
[xml]$m = $template
Set-WinPhoneManifestCapabilities $m -Device 'location'
$r = Read-Manifest $m
Test-Case 'template path, location only: location stays, no rescap' ($r.Order -eq 'internetClient privateNetworkClientServer codeGeneration location' -and -not $r.Declared)
[xml]$m = $template
Set-WinPhoneManifestCapabilities $m -Restricted 'packageManagement'
$r = Read-Manifest $m
Test-Case 'template path, key: one capability, declared once' ($r.Rescap.Count -eq 1 -and $r.Declared -and $r.Ignorable -eq 'uap mp build rescap' -and ([regex]::Matches($m.OuterXml, 'xmlns:rescap=')).Count -eq 1)

Add-Type -AssemblyName System.IO.Compression.FileSystem
$appxDir = Join-Path $Scratch 'appx'
New-Item -ItemType Directory -Force $appxDir | Out-Null
Set-Content (Join-Path $appxDir 'AppxManifest.xml') '<?xml version="1.0" encoding="utf-8"?><Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"><Identity Name="FlutterLumia.demo" Publisher="CN=HelloWP" Version="1.2.3.0" ProcessorArchitecture="arm" /></Package>' -Encoding utf8
$appx = Join-Path $Scratch 'demo.appx'
[IO.Compression.ZipFile]::CreateFromDirectory($appxDir, $appx)
$id = Get-WinPhoneAppxIdentity $appx
Test-Case 'deploy: identity read from the package' ($id.Name -eq 'FlutterLumia.demo' -and $id.Version -eq '1.2.3.0')
Test-Case 'deploy: version from a full name' ((Get-WinPhoneFullNameVersion 'FlutterLumia.demo_1.344.43075.0_arm__38dy4kfhnzn22') -eq '1.344.43075.0')
$downgrade = Get-WinPhoneDeployFailure @('0x80131500 - Windows cannot install package ...', '0x80073d06') 'demo' '1.344.43075.0' '0.1.0.0'
Test-Case 'deploy: a downgrade names both versions and -Reinstall' ($downgrade -match '1\.344\.43075\.0' -and $downgrade -match '0\.1\.0\.0' -and $downgrade -match '-Reinstall' -and $downgrade -match 'deletes its data')
$same = Get-WinPhoneDeployFailure @('0x80073cfb') 'demo' '0.1.0.0' '0.1.0.0'
Test-Case 'deploy: same version, other contents' ($same -match 'same version' -and $same -match '-Reinstall')
Test-Case 'deploy: other failures get no message' ($null -eq (Get-WinPhoneDeployFailure @('0x80073cf3') 'demo' '' '0.1.0.0'))

# -Define, as flutter-winphone.cmd passes it.
$split = Split-WinPhoneDefine @('A=1,B=two,C_3=https://x.test/p')
Test-Case 'define: one comma list becomes three values' ($split.Count -eq 3 -and $split[0] -eq 'A=1' -and $split[1] -eq 'B=two' -and $split[2] -eq 'C_3=https://x.test/p')
$split = Split-WinPhoneDefine @('A=1', 'B=2')
Test-Case 'define: an array stays as it is' ($split.Count -eq 2 -and $split[1] -eq 'B=2')
$split = Split-WinPhoneDefine @('LIST=a,b,c', 'X=1')
Test-Case 'define: a comma inside a value stays' ($split.Count -eq 2 -and $split[0] -eq 'LIST=a,b,c')
Test-Case 'define: none gives none' ((Split-WinPhoneDefine $null).Count -eq 0)
foreach ($bad in 'URL=https://x.test/?a=1&calc', 'A=1|more', 'A=%PATH%', 'A=say"hi"', 'A=b>c', '1A=x', 'flutter.windows_phone=false') {
    $refused = try { Split-WinPhoneDefine @($bad) | Out-Null; $false } catch { $true }
    Test-Case "define: '$bad' is refused" $refused
}

Remove-Item $Scratch -Recurse -Force
if ($failures) { throw "$failures check(s) failed." }
'All checks passed.'
