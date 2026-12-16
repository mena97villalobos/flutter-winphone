# Installs a built package on the phone over IP over USB. Dot-sourced by flutter-winphone.ps1 and
# flutter-lumia.ps1. Windows refuses a package older than the installed one (0x80073D06) and one with
# the same version but other contents (0x80073CFB); both need the app removed first, which deletes
# its data, so that happens only when the caller passes -Reinstall.

function Get-WinPhoneAppxIdentity([string]$Appx) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($Appx)
    try {
        $entry = $zip.GetEntry('AppxManifest.xml')
        $reader = [IO.StreamReader]::new($entry.Open())
        try { [xml]$manifest = $reader.ReadToEnd() } finally { $reader.Dispose() }
    } finally { $zip.Dispose() }
    [pscustomobject]@{ Name = $manifest.Package.Identity.Name; Version = $manifest.Package.Identity.Version }
}

# Device Portal leaves framework packages out of its list; WinAppDeployCmd's list has them.
function Test-WinPhoneVCLibs([string]$DeployCmd) {
    [bool](& $DeployCmd list -ip 127.0.0.1 2>&1 | Select-String '^Microsoft\.VCLibs\.140\.00_.*_arm__')
}

# The version inside a package full name: Name_Version_Arch_ResourceId_PublisherId.
function Get-WinPhoneFullNameVersion([string]$FullName) { ($FullName -split '_')[1] }

function Get-WinPhoneDowngradeMessage([string]$App, [string]$Installed, [string]$New) {
    "The phone has $App $Installed, newer than this build's $New, and Windows does not install an older version over a newer one. " +
    'Raise version: in pubspec.yaml above the installed one, or install with -Reinstall to remove the app first (this deletes its data on the phone).'
}

# A message for a WinAppDeployCmd failure the user can act on, or $null.
function Get-WinPhoneDeployFailure([string[]]$Output, [string]$App, [string]$Installed, [string]$New) {
    $text = $Output -join "`n"
    if ($text -match '0x80073d06') { return Get-WinPhoneDowngradeMessage $App $(if ($Installed) { $Installed } else { 'a newer version' }) $New }
    if ($text -match '0x80073cfb') {
        return "The phone has $App $New built from other contents, and Windows does not replace a package with a different one of the same version. " +
            'Raise version: in pubspec.yaml, or install with -Reinstall to remove the app first (this deletes its data on the phone).'
    }
    $null
}

function Install-WinPhoneAppx {
    param(
        [Parameter(Mandatory)] [string]$Appx,
        [Parameter(Mandatory)] [string]$DeployCmd,
        [string]$Portal = 'http://127.0.0.1:10080',
        [string]$VCLibs,
        [switch]$Reinstall,
        [string]$Log
    )
    $identity = Get-WinPhoneAppxIdentity $Appx
    $packages = (Invoke-WebRequest "$Portal/api/app/packagemanager/packages" -UseBasicParsing -TimeoutSec 30).Content | ConvertFrom-Json
    $installed = $packages.InstalledPackages | Where-Object { $_.PackageFullName -like "$($identity.Name)_*" } | Select-Object -First 1
    $installedVersion = if ($installed) { Get-WinPhoneFullNameVersion $installed.PackageFullName }
    $label = if ($installed) { $installed.Name } else { $identity.Name }
    if ($installed -and ([version]$installedVersion -ge [version]$identity.Version)) {
        if ($Reinstall) {
            $removed = & $DeployCmd uninstall -package $installed.PackageFullName -ip 127.0.0.1 2>&1
            if ($Log) { $removed | ForEach-Object { "$_" } | Add-Content $Log }
            if (-not ($removed -match 'Done')) { $removed | Write-Output; throw "Removing $label $installedVersion failed." }
            "Removed $label $installedVersion and its data (-Reinstall)."
            $installed = $null
        } elseif ([version]$installedVersion -gt [version]$identity.Version) {
            throw (Get-WinPhoneDowngradeMessage $label $installedVersion $identity.Version)
        }
    }
    $deploy = @()
    if ($installed) {
        $deploy = & $DeployCmd update -file $Appx -ip 127.0.0.1 2>&1
        if ($Log) { $deploy | ForEach-Object { "$_" } | Add-Content $Log }
    }
    if (-not ($deploy -match 'Done')) {
        $dependency = @()
        # A phone that never had a C++ app installed lacks the runner's VCLibs framework.
        if ($VCLibs -and -not (Test-WinPhoneVCLibs $DeployCmd)) {
            $dependency = @('-dependency', $VCLibs)
        }
        $deploy = & $DeployCmd install -file $Appx -ip 127.0.0.1 @dependency 2>&1
        if ($Log) { $deploy | ForEach-Object { "$_" } | Add-Content $Log }
    }
    if ($deploy -match 'Done') { return }
    $known = Get-WinPhoneDeployFailure $deploy $label $installedVersion $identity.Version
    if ($known) { throw $known }
    if ($deploy -match '0x80073d11') {
        $sideloaded = @($packages.InstalledPackages | Where-Object { $_.PackageOrigin -in 4, 5 })
        throw "The phone holds $($sideloaded.Count) sideloaded apps, its limit. Remove one (flutter-winphone uninstall in its project, or Settings > System > Apps) and try again."
    }
    $deploy | Write-Output
    throw 'Installing failed.'
}
