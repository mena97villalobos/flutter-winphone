# Per-user settings for flutter-winphone.ps1 and flutter-lumia.ps1, dot-sourced by both.
# The file is %APPDATA%\flutter-winphone\config.json, or $env:FLUTTER_WINPHONE_CONFIG;
# `flutter-winphone setup` writes it.

$WinPhoneConfigPath = if ($env:FLUTTER_WINPHONE_CONFIG) { $env:FLUTTER_WINPHONE_CONFIG } else {
    Join-Path $env:APPDATA 'flutter-winphone\config.json'
}
$WinPhoneDataDir = Join-Path $env:LOCALAPPDATA 'flutter-winphone'
$WinPhoneKits = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10'

function Read-WinPhoneConfigFile {
    if (Test-Path $WinPhoneConfigPath) { Get-Content $WinPhoneConfigPath -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
}

# WinAppDeployCmd from the 10.0.14393 SDK sits in the kit's unversioned bin\x86; the 10.0.26100
# copies fail against Windows 10 Mobile 10586 (docs/how-it-works.md), so a versioned folder is never used.
function Find-WinPhoneDeployCmd {
    $candidate = Join-Path $WinPhoneKits 'bin\x86\WinAppDeployCmd.exe'
    if ((Test-Path $candidate) -and (Get-Item $candidate).VersionInfo.FileVersion -like '10.0.14393*') { return $candidate }
    $null
}

# The VCLibs 14.0 framework package for ARM, which every C++/CX app needs on the phone. Visual
# Studio 2015's UWP tools install it as an extension SDK.
function Find-WinPhoneVCLibs {
    $root = Join-Path ${env:ProgramFiles(x86)} 'Microsoft SDKs\Windows Kits\10\ExtensionSDKs\Microsoft.VCLibs\14.0\Appx\Retail\ARM'
    Get-ChildItem $root -Filter 'Microsoft.VCLibs.ARM.14.00.appx' -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
}

function Find-WinPhoneSdkTools {
    Get-ChildItem (Join-Path $WinPhoneKits 'bin\10.*\x64\makeappx.exe') -ErrorAction SilentlyContinue |
        Sort-Object { [version]$_.Directory.Parent.Name } | Select-Object -Last 1 | ForEach-Object { $_.DirectoryName }
}

# Through flutter-winphone.cmd, -Define A=1,B=2 arrives as the one string 'A=1,B=2', so a comma
# followed by another NAME= starts a new value. A comma inside a value stays.
function Split-WinPhoneDefine([string[]]$Define) {
    $split = @(foreach ($d in $Define) { $d -split ',(?=[A-Za-z_][A-Za-z0-9_.]*=)' | Where-Object { $_ -ne '' } })
    foreach ($d in $split) {
        if ($d -notmatch '^[A-Za-z_][A-Za-z0-9_.]*=') { throw "-Define takes NAME=value, not '$d'." }
        if ($d -match '^flutter\.') { throw "-Define cannot set $($d.Split('=')[0]); the build sets the flutter.* values." }
        # flutter.bat runs through cmd.exe, which would treat these as commands or variables.
        if ($d -match '[&|<>^%"!\r\n]') { throw "The -Define value of $($d.Split('=')[0]) has one of & | < > ^ % `" ! or a line break, which cmd.exe would run or expand." }
    }
    $split
}

function Get-WinPhoneConfig {
    $file = Read-WinPhoneConfigFile
    $value = { param($name, $default) if ($file.PSObject.Properties[$name] -and $file.$name) { $file.$name } else { $default } }
    [pscustomobject]@{
        Path = $WinPhoneConfigPath
        Exists = Test-Path $WinPhoneConfigPath
        FlutterRoot = & $value 'flutterRoot' $null
        Home = & $value 'home' $null
        RunnerTemplate = & $value 'runnerTemplate' (Join-Path $WinPhoneDataDir 'runner')
        PackagesDir = & $value 'packagesDir' (Join-Path $WinPhoneDataDir 'packages')
        PubCache = & $value 'pubCache' $null
        DepotTools = & $value 'depotTools' $null
        # The variable signs one build or one CI job with another certificate without changing the saved one.
        CertificateThumbprint = if ($env:FLUTTER_WINPHONE_CERTIFICATE) { $env:FLUTTER_WINPHONE_CERTIFICATE } else { & $value 'certificateThumbprint' $null }
        DeployCmd = & $value 'deployCmd' (Find-WinPhoneDeployCmd)
        VCLibs = & $value 'vclibs' (Find-WinPhoneVCLibs)
        SdkTools = Find-WinPhoneSdkTools
        MSBuild = Join-Path ${env:ProgramFiles(x86)} 'MSBuild\14.0\Bin\MSBuild.exe'
    }
}

function Save-WinPhoneConfig($values) {
    $file = Read-WinPhoneConfigFile
    foreach ($key in $values.Keys) { $file | Add-Member -NotePropertyName $key -NotePropertyValue $values[$key] -Force }
    New-Item -ItemType Directory -Force (Split-Path $WinPhoneConfigPath) | Out-Null
    $file | ConvertTo-Json | Set-Content $WinPhoneConfigPath -Encoding utf8
}

function Assert-WinPhoneFlutter($config) {
    if (-not $config.FlutterRoot -or -not (Test-Path (Join-Path $config.FlutterRoot 'bin\flutter.bat'))) {
        throw "No Flutter checkout set up for Windows Phone; run: flutter-winphone setup -FlutterRoot <the checkout with the phone engine builds> ($($config.Path))."
    }
}

function Get-WinPhoneCertificate($config) {
    if (-not $config.CertificateThumbprint) { throw 'No signing certificate is set up; run flutter-winphone setup.' }
    $cert = Get-Item "Cert:\CurrentUser\My\$($config.CertificateThumbprint)" -ErrorAction SilentlyContinue
    if (-not $cert) { throw "The signing certificate $($config.CertificateThumbprint) is not in the current user's store; run flutter-winphone setup." }
    $cert
}
