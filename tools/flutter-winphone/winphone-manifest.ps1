# The app package's version and capabilities, dot-sourced by flutter-lumia.ps1 (the build) and
# test-manifest.ps1. Both packaging paths (the runner template and an MSBuild build) edit the
# manifest with Set-WinPhoneManifestCapabilities, so they cannot drift apart.
#
# A project opts in to restricted capabilities in pubspec.yaml:
#
#   flutter_winphone:
#     capabilities: [packageManagement]
#
# packageManagement lets the app install and update packages (the runner's lumia/install channel,
# docs/how-it-works.md). It is the only one the tool knows; an app without the key gets none.

$WinPhoneRestrictedCapabilities = @('packageManagement')
$WinPhoneRescapNamespace = 'http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities'

# The values of one top-level pubspec section as a hashtable of its own keys: a scalar, an inline
# list ([a, b]) or a block list (- a) each become a string or an array of strings.
function Read-WinPhonePubspecSection($projectDir, $section) {
    $values = @{}
    $inside = $false
    $indent = $null
    $listKey = $null
    foreach ($line in Get-Content (Join-Path $projectDir 'pubspec.yaml') -Encoding utf8) {
        if ($line -match "^$section\s*:\s*(#.*)?$") { $inside = $true; continue }
        if (-not $inside -or $line -match '^\s*(#.*)?$') { continue }
        if ($line -match '^\S') { break }
        $clean = ($line -replace '\s+#.*$', '').TrimEnd()
        $here = ($clean -replace '^(\s*).*$', '$1').Length
        if ($listKey -and $clean -match '^\s*-\s*(.+)$') { $values[$listKey] = @($values[$listKey]) + $Matches[1].Trim().Trim('"', "'"); continue }
        if ($null -eq $indent) { $indent = $here }
        if ($here -ne $indent) { continue }
        $listKey = $null
        if ($clean -match '^\s+([A-Za-z_]+)\s*:\s*(.*)$') {
            $key, $raw = $Matches[1], $Matches[2].Trim()
            if ($raw -eq '') { $values[$key] = @(); $listKey = $key }
            elseif ($raw -match '^\[(.*)\]$') { $values[$key] = @($Matches[1] -split ',' | ForEach-Object { $_.Trim().Trim('"', "'") } | Where-Object { $_ }) }
            else { $values[$key] = $raw.Trim('"', "'") }
        }
    }
    $values
}

# The restricted capabilities the project asks for, checked against the ones the tool knows.
function Get-WinPhoneCapabilities($projectDir) {
    $asked = @((Read-WinPhonePubspecSection $projectDir 'flutter_winphone')['capabilities'] | Where-Object { $_ })
    foreach ($name in $asked) {
        if ($WinPhoneRestrictedCapabilities -cnotcontains $name) {
            throw "flutter_winphone: capabilities names $name; the tool knows only $($WinPhoneRestrictedCapabilities -join ', ')."
        }
    }
    , @($asked | Select-Object -Unique)
}

# The package version. With a pubspec version MAJOR.MINOR.PATCH (any +build dropped), each part 0
# to 999, it is MAJOR.MINOR.PATCH.0. A project without one, or a build given -TimeStamp, gets
# 1.<days since 2026-01-01>.<seconds of the day / 2>.0, which rises every 2 s.
function Get-WinPhoneAppVersion($projectDir, [switch]$TimeStamp, [datetime]$Now = (Get-Date)) {
    $match = Select-String -Path (Join-Path $projectDir 'pubspec.yaml') -Pattern '^version:\s*(\S+)' | Select-Object -First 1
    if ($TimeStamp -or -not $match) {
        return "1.$([int]($Now.Date - [datetime]'2026-01-01').TotalDays).$([int][Math]::Floor($Now.TimeOfDay.TotalSeconds / 2)).0"
    }
    $raw = $match.Matches[0].Groups[1].Value.Trim('"', "'") -replace '\+.*$', ''
    if ($raw -notmatch '^(\d{1,3})\.(\d{1,3})\.(\d{1,3})$') {
        throw "pubspec.yaml has version $raw; the phone build needs MAJOR.MINOR.PATCH, each part 0 to 999, with an optional +build (for example 0.1.0+3)."
    }
    "$([int]$Matches[1]).$([int]$Matches[2]).$([int]$Matches[3]).0"
}

# Compares two four-part package versions: below 0 when $a is older, 0 when equal, above 0 when newer.
function Compare-WinPhoneVersion([string]$a, [string]$b) { ([version]$a).CompareTo([version]$b) }

# Rewrites the manifest's capabilities: every rescap:Capability and DeviceCapability goes, then the
# restricted ones asked for come back after the plain capabilities and the device ones last, as the
# schema orders them. The rescap namespace is declared only when a restricted capability is used,
# so a runner template saved from an app with one does not pass it on.
function Set-WinPhoneManifestCapabilities([xml]$Manifest, [string[]]$Restricted = @(), [string[]]$Device = @()) {
    $root = $Manifest.DocumentElement
    $caps = $root.Capabilities
    foreach ($old in @($caps.ChildNodes | Where-Object { $_.NodeType -eq 'Element' -and ($_.NamespaceURI -eq $WinPhoneRescapNamespace -or $_.LocalName -eq 'DeviceCapability') })) {
        [void]$caps.RemoveChild($old)
    }
    $ignorable = @(($root.GetAttribute('IgnorableNamespaces') -split '\s+') | Where-Object { $_ -and $_ -ne 'rescap' })
    if ($root.HasAttribute('xmlns:rescap')) { $root.RemoveAttribute('xmlns:rescap') }
    if ($Restricted.Count) {
        $declaration = $Manifest.CreateAttribute('xmlns', 'rescap', 'http://www.w3.org/2000/xmlns/')
        $declaration.Value = $WinPhoneRescapNamespace
        [void]$root.Attributes.Append($declaration)
        $ignorable += 'rescap'
        foreach ($name in $Restricted) {
            $node = $Manifest.CreateElement('rescap', 'Capability', $WinPhoneRescapNamespace)
            $node.SetAttribute('Name', $name)
            [void]$caps.AppendChild($node)
        }
    }
    foreach ($name in $Device) {
        $node = $Manifest.CreateElement('DeviceCapability', $root.NamespaceURI)
        $node.SetAttribute('Name', $name)
        [void]$caps.AppendChild($node)
    }
    if ($root.HasAttribute('IgnorableNamespaces')) { $root.SetAttribute('IgnorableNamespaces', ($ignorable -join ' ')) }
}
