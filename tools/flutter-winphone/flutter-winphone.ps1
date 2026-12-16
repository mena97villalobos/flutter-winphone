# Adds Windows Phone (Windows 10 Mobile on a Lumia, over USB) as a target for a Flutter project.
#
#   flutter-winphone setup               writes this user's settings, the patched packages and a signing certificate
#   flutter-winphone doctor              what this PC and the phone have, and what is missing
#   flutter-winphone devices             the phone, if Device Portal answers over USB
#   flutter-winphone create [dir]        sets up the project: winphone\main.dart and IDE run configurations
#   flutter-winphone icons               writes the app's tile icons from the image pubspec.yaml names
#   flutter-winphone build [-Debug]      builds build\lumia\<identity>.appx
#   flutter-winphone build -Define A=1,B=2  also passes A=1 and B=2 to String.fromEnvironment (build and run)
#   flutter-winphone install             installs or updates the last build
#   flutter-winphone install -Reinstall  first removes an installed copy that is newer or the same version, with its data
#   flutter-winphone run [-Debug]        builds, installs and starts the app; -Debug attaches the Flutter tool
#   flutter-winphone run -Logs           a release build that also prints the app's log until it ends
#   flutter-winphone logs                prints the running app's log (debug builds, or release with -Logs)
#   flutter-winphone uninstall           removes the app from the phone
#   flutter-winphone ide-setup           registers the phone as the Flutter device "winphone"
#
# The steps run tools/flutter-lumia/flutter-lumia.ps1 (docs/how-it-works.md, docs/how-it-works.md).
param(
    [ValidateSet('setup', 'doctor', 'devices', 'create', 'icons', 'build', 'install', 'run', 'uninstall', 'logs', 'ide-setup', 'launch', 'help')]
    [string]$Command = 'help',
    [string]$Path = '.',
    [switch]$Debug,
    [switch]$NoAttach,
    [switch]$Logs,
    [string]$Bundle,
    [string]$AppName,
    # install and run: remove an installed copy that is newer or the same version first, with its data.
    [switch]$Reinstall,
    # build and run: compile-time values for String.fromEnvironment, each NAME=value.
    [string[]]$Define,
    # setup: the Flutter checkout with the phone's engine builds, and optional overrides.
    [string]$FlutterRoot,
    [string]$PubCache,
    [string]$DepotTools,
    [string]$PackagesDir,
    [string]$RunnerTemplate,
    [string]$CertificateThumbprint,
    # setup: applies patches\flutter-framework.patch, after which stock Material packages no longer
    # compile in that checkout without the patched copies (docs/how-it-works.md).
    [switch]$WindowsPhonePlatform,
    # setup: fetch the phone engines and runner template from the GitHub release again, even if present.
    [switch]$Download,
    # setup: the release to fetch them from (a tag such as v0.2.0); by default this checkout's newest tag, else the latest.
    [string]$Release
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$lumia = Join-Path $repo 'tools\flutter-lumia\flutter-lumia.ps1'
# PowerShell names ignore case, so the setup parameters are kept before $flutterRoot and
# $runnerTemplate below take the configured values.
$setupFlutterRoot, $setupRunnerTemplate = $FlutterRoot, $RunnerTemplate
. (Join-Path $PSScriptRoot 'winphone-config.ps1')
. (Join-Path $PSScriptRoot 'winphone-deploy.ps1')
$config = Get-WinPhoneConfig
$Define = Split-WinPhoneDefine $Define
$flutterRoot = $config.FlutterRoot
$portal = 'http://127.0.0.1:10080'
$deployCmd = $config.DeployCmd
$runnerTemplate = $config.RunnerTemplate
$vmServicePort = 8181
# Developer mode on this phone refuses a 21st sideloaded package, an update included (0x80073D11).
$sideloadLimit = 20

function Get-Portal($api) {
    $r = Invoke-WebRequest "$portal$api" -UseBasicParsing -TimeoutSec 15
    if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) | ConvertFrom-Json } else { $r.Content | ConvertFrom-Json }
}
function Test-Portal { try { Get-Portal '/api/os/info' } catch { $null } }
function B64($text) { [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($text)) }

function Get-ProjectInfo($dir) {
    $dir = (Resolve-Path $dir).Path
    $pubspec = Join-Path $dir 'pubspec.yaml'
    if (-not (Test-Path $pubspec)) { throw "$dir has no pubspec.yaml; run this in a Flutter project." }
    $name = (Select-String -Path $pubspec -Pattern '^name:\s*(\S+)').Matches[0].Groups[1].Value
    $identity = 'FlutterLumia.' + ($name -replace '[^A-Za-z0-9]', '-')
    if ($identity.Length -gt 50) { $identity = $identity.Substring(0, 50) }
    [pscustomobject]@{ Dir = $dir; Name = $name; Identity = $identity; Appx = Join-Path $dir "build\lumia\$identity.appx" }
}

function Get-InstalledApp($name) {
    (Get-Portal '/api/app/packagemanager/packages').InstalledPackages | Where-Object Name -eq $name | Select-Object -First 1
}

function Get-PhoneWifiAddress {
    $adapters = (Get-Portal '/api/networking/ipconfig').Adapters | Where-Object Type -eq 'IEEE 802.11'
    $adapters.IpAddresses.IpAddress | Where-Object { $_ -and $_ -ne '0.0.0.0' } | Select-Object -First 1
}

# git apply needs a patch's own LF line ends, which a checkout with core.autocrlf turns into CRLF.
function ConvertTo-LfPatch($path) {
    $lf = Join-Path ([IO.Path]::GetTempPath()) "lf-$(Split-Path $path -Leaf)"
    [IO.File]::WriteAllText($lf, ([IO.File]::ReadAllText($path) -replace "`r`n", "`n"))
    $lf
}

function Install-Package($project) {
    if (-not (Test-Path $project.Appx)) { throw "No build at $($project.Appx); run flutter-winphone build first." }
    if (-not $deployCmd) { throw 'WinAppDeployCmd 10.0.14393 was not found; see flutter-winphone doctor.' }
    Install-WinPhoneAppx -Appx $project.Appx -DeployCmd $deployCmd -Portal $portal -VCLibs $config.VCLibs -Reinstall:$Reinstall
    "Installed $($project.Name)."
}

function Start-App($name) {
    $app = Get-InstalledApp $name
    if (-not $app) { throw "$name is not installed on the phone." }
    Invoke-WebRequest "$portal/api/taskmanager/app?appid=$(B64 $app.PackageRelativeId)&package=$(B64 $app.PackageFullName)" -Method Post -UseBasicParsing -TimeoutSec 60 | Out-Null
    $app
}

# The debug build carries the VM service's auth code (flutter-lumia.ps1), and the service listens
# on the phone's loopback (reached through IP over USB) or its Wi-Fi address, so the URL is known here.
function Wait-VmService($project) {
    $code = Get-Content (Join-Path $project.Dir 'build\lumia\vm-service-code.txt') -Raw -ErrorAction SilentlyContinue
    if (-not $code) { throw 'This build has no VM service code; build with -Debug.' }
    $route = Get-Content (Join-Path $project.Dir 'build\lumia\vm-service-route.txt') -Raw -ErrorAction SilentlyContinue
    if ($route -eq 'usb') { $address = '127.0.0.1' } else {
        $address = Get-PhoneWifiAddress
        if (-not $address) { throw 'The phone has no Wi-Fi address; the VM service needs Wi-Fi on the same network as this PC, or an IP-over-USB mapping for port 8181 (see the README).' }
    }
    $url = "http://${address}:$vmServicePort/$($code.Trim())/"
    $deadline = (Get-Date).AddSeconds(90)
    while ((Get-Date) -lt $deadline) {
        # getVM answers only with the right code, so this also shows the build's code is in use.
        try {
            $r = Invoke-WebRequest "${url}getVM" -UseBasicParsing -TimeoutSec 5
            $body = if ($r.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($r.Content) } else { $r.Content }
            if ($body -match '"type":"VM"') { return $url }
        } catch {
            if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 403) {
                throw 'The VM service refused the build''s auth code; is the app an older build? Run again.'
            }
        }
        Start-Sleep -Milliseconds 700
    }
    throw "The VM service did not answer on port $vmServicePort within 90 s."
}

# Prints the app's log from the runner's log server (apps/FlutterRunnerUwp/LogServer.h) until the
# app ends: Dart print lines as they are, and the engine's errors with the lines that follow them.
function Watch-PhoneLog($project, $app) {
    $token = Get-Content (Join-Path $project.Dir 'build\lumia\log-token.txt') -Raw -ErrorAction SilentlyContinue
    if (-not $token) { throw 'This build serves no log; build with -Debug, or a release build with -Logs.' }
    $route = Get-Content (Join-Path $project.Dir 'build\lumia\log-route.txt') -Raw -ErrorAction SilentlyContinue
    $address = if ($route -eq 'usb') { '127.0.0.1' } else { Get-PhoneWifiAddress }
    if (-not $address) { throw 'The phone has no Wi-Fi address and the PC has no IP-over-USB mapping for port 8182 (see the README).' }
    $inError = $false
    $deadline = (Get-Date).AddSeconds(60)
    while ($true) {
        $client = [Net.Sockets.TcpClient]::new()
        try {
            $client.Connect($address, $logPort)
            $client.ReceiveTimeout = 5000
            $stream = $client.GetStream()
            $hello = [Text.Encoding]::ASCII.GetBytes($token.Trim() + "`n")
            $stream.Write($hello, 0, $hello.Length)
            $reader = [IO.StreamReader]::new($stream, [Text.Encoding]::UTF8)
            $skip = $script:shownLogLines
            $seen = 0
            while ($true) {
                $line = $reader.ReadLine()
                if ($null -eq $line) { break }
                if ($line -eq 'K') { continue }
                # A reconnect replays the log from the start; lines already printed are skipped.
                $seen++
                if ($seen -le $skip) { continue }
                $script:shownLogLines = $seen
                if ($line.StartsWith('L ')) { $inError = $false; [Console]::Out.WriteLine($line.Substring(2)) }
                elseif ($line.StartsWith('E ')) {
                    $text = $line.Substring(2)
                    if ($text -match '^\[(ERROR|FATAL)') { $inError = $true; [Console]::Out.WriteLine($text) }
                    elseif ($inError -and $text -notmatch '^\[') { [Console]::Out.WriteLine($text) }
                    else { $inError = $false }
                }
                [Console]::Out.Flush()
            }
        } catch {
            if ((Get-Date) -gt $deadline -and $script:shownLogLines -eq 0) { throw "The app's log server did not answer on port $logPort." }
        } finally { $client.Dispose() }
        $running = (Get-Portal '/api/resourcemanager/processes').Processes | Where-Object PackageFullName -eq $app.PackageFullName
        if (-not $running) { 'The app ended.'; return }
        Start-Sleep -Milliseconds 700
    }
}
# Fetches the phone engines and the runner template from a GitHub release (gh must be signed in), checks them against the release's manifest, and puts them where builds look.
function Install-WinPhoneRelease($config, $flutterRoot, $pinned, $tag) {
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw 'Fetching the phone engines needs the GitHub CLI (gh), signed in to an account that can read the repository.' }
    $source = if ($env:FLUTTER_WINPHONE_REPO) { $env:FLUTTER_WINPHONE_REPO } else { 'mena97villalobos/flutter-winphone' }
    if (-not $tag) { $tag = git -C $repo describe --tags --abbrev=0 --match 'v*' 2>$null }
    $dir = Join-Path ([IO.Path]::GetTempPath()) "flutter-winphone-release-$PID"
    New-Item -ItemType Directory -Force $dir | Out-Null
    try {
        $releaseArgs = @('release', 'download') + $(if ($tag) { @($tag) } else { @() }) + @('-R', $source, '-p', 'manifest.json', '-p', '*-engine.zip', '-D', $dir, '--clobber')
        & gh @releaseArgs
        if ($LASTEXITCODE) { throw "Fetching release $(if ($tag) { $tag } else { '(latest)' }) from $source failed." }
        $manifest = Get-Content (Join-Path $dir 'manifest.json') -Raw | ConvertFrom-Json
        if ($manifest.flutter -ne $pinned) { throw "Release $($manifest.version) was built for Flutter $($manifest.flutter), but this tool pins $pinned. Pass -Release with a matching tag, or update this checkout." }
        $zip = Join-Path $dir $manifest.zip.name
        if ((Get-FileHash $zip -Algorithm SHA256).Hash.ToLower() -ne $manifest.zip.sha256) { throw "$($manifest.zip.name) does not match its manifest." }
        $unpacked = Join-Path $dir 'unpacked'
        Expand-Archive $zip -DestinationPath $unpacked
        foreach ($file in $manifest.files.PSObject.Properties) {
            if ((Get-FileHash (Join-Path $unpacked $file.Name) -Algorithm SHA256).Hash.ToLower() -ne $file.Value) { throw "$($file.Name) does not match the manifest." }
        }
        foreach ($engine in Get-ChildItem (Join-Path $unpacked 'engine') -Directory) {
            $target = Join-Path $flutterRoot "engine\src\out\$($engine.Name)"
            New-Item -ItemType Directory -Force $target | Out-Null
            Copy-Item (Join-Path $engine.FullName '*') $target -Recurse -Force
        }
        if (Test-Path $config.RunnerTemplate) { Remove-Item $config.RunnerTemplate -Recurse -Force }
        New-Item -ItemType Directory -Force (Split-Path $config.RunnerTemplate) | Out-Null
        Copy-Item (Join-Path $unpacked 'runner') $config.RunnerTemplate -Recurse
        "Phone engines and runner template: release $($manifest.version) for Flutter $($manifest.flutter), checked against its manifest"
    } finally { Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue }
}

$script:shownLogLines = 0
$logPort = 8182

switch ($Command) {
    'help' {
        Get-Content $PSCommandPath | Select-Object -Skip 1 -First 15 | ForEach-Object { $_ -replace '^# ?', '' }
    }
    'setup' {
        # Other checkouts, such as the research repository's test host, find the tool from here.
        $values = @{ home = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path }
        $pinned = (Get-Content (Join-Path $repo 'flutter.version') -TotalCount 1).Trim()
        if ($setupFlutterRoot -and -not (Test-Path (Join-Path $setupFlutterRoot 'bin\flutter.bat'))) {
            "Cloning Flutter $pinned into $setupFlutterRoot"
            if ($pinned -match '^\d+\.\d+\.\d+$') {
                git -c core.longpaths=true clone --quiet --depth 1 --branch $pinned https://github.com/flutter/flutter.git $setupFlutterRoot
            } else {
                git -c core.longpaths=true clone --quiet --filter=blob:none https://github.com/flutter/flutter.git $setupFlutterRoot
                if (-not $LASTEXITCODE) { git -C $setupFlutterRoot -c core.longpaths=true checkout --quiet $pinned }
            }
            if ($LASTEXITCODE) { throw "Cloning Flutter $pinned failed." }
        }
        if ($setupFlutterRoot) { $values.flutterRoot = (Resolve-Path $setupFlutterRoot).Path }
        foreach ($pair in @(@('pubCache', $PubCache), @('depotTools', $DepotTools), @('packagesDir', $PackagesDir), @('runnerTemplate', $setupRunnerTemplate), @('certificateThumbprint', $CertificateThumbprint))) {
            if ($pair[1]) { $values[$pair[0]] = $pair[1] }
        }
        if ($values.Count) { Save-WinPhoneConfig $values }
        $config = Get-WinPhoneConfig
        Assert-WinPhoneFlutter $config
        $flutterRoot = $config.FlutterRoot
        "Settings: $($config.Path)"
        if ($config.PubCache) { $env:PUB_CACHE = $config.PubCache }
        $env:PATH = "$flutterRoot\bin;$env:PATH"

        $platform = Join-Path $flutterRoot 'packages\flutter\lib\src\foundation\platform.dart'
        $patched = Select-String -Path $platform -Pattern 'windowsPhone' -SimpleMatch -Quiet
        if (-not $patched -and $WindowsPhonePlatform) {
            git -C $flutterRoot apply (ConvertTo-LfPatch (Join-Path $PSScriptRoot 'patches\flutter-framework.patch'))
            if ($LASTEXITCODE) { throw 'The framework patch does not apply to this Flutter checkout.' }
            # The patch changes flutter_tools, whose snapshot is keyed on the git revision alone.
            Remove-Item (Join-Path $flutterRoot 'bin\cache\flutter_tools.stamp') -ErrorAction SilentlyContinue
            $patched = $true
        }
        "TargetPlatform.windowsPhone: $(if ($patched) { 'on' } else { 'off (add -WindowsPhonePlatform to turn it on)' })"

        # The patched pub packages, each copied from the pub cache and patched in place.
        $cache = if ($env:PUB_CACHE) { $env:PUB_CACHE } else { Join-Path $env:LOCALAPPDATA 'Pub\Cache' }
        foreach ($patch in Get-ChildItem (Join-Path $PSScriptRoot 'patches') -Filter '*-*.patch') {
            if ($patch.BaseName -notmatch '^(\w+)-(\d+\.\d+\.\d+)$') { continue }
            $package, $version = $Matches[1], $Matches[2]
            $target = Join-Path $config.PackagesDir $patch.BaseName
            if (Test-Path (Join-Path $target 'pubspec.yaml')) { "Patched $($patch.BaseName): present"; continue }
            $source = Join-Path $cache "hosted\pub.dev\$($patch.BaseName)"
            if (-not (Test-Path $source)) { cmd /c flutter pub cache add $package --version $version | Out-Null }
            if (-not (Test-Path $source)) { throw "$package $version is not in the pub cache at $cache." }
            New-Item -ItemType Directory -Force $config.PackagesDir | Out-Null
            Copy-Item $source $target -Recurse
            Push-Location $target
            try {
                git apply (ConvertTo-LfPatch $patch.FullName)
                if ($LASTEXITCODE) { throw "$($patch.Name) does not apply." }
                if (-not (Get-ChildItem $target -Recurse -Filter *.dart | Select-String 'windowsPhone' -SimpleMatch -List)) {
                    throw "$($patch.Name) changed nothing in $target; git apply skips paths inside another git work tree, so move the packages folder out of it."
                }
            } catch {
                # An unpatched copy would count as present on the next setup.
                Pop-Location; Push-Location $env:TEMP
                Remove-Item $target -Recurse -Force
                throw
            } finally { Pop-Location }
            "Patched $($patch.BaseName): written"
        }

        # Each developer signs with their own certificate. Its subject becomes the apps' publisher,
        # so a new certificate makes each app a new package on the phone.
        if (-not $config.CertificateThumbprint) {
            $cert = New-SelfSignedCertificate -Type Custom -Subject 'CN=flutter-winphone developer' -FriendlyName 'flutter-winphone signing' `
                -KeyUsage DigitalSignature -KeyAlgorithm RSA -KeyLength 2048 -KeyExportPolicy NonExportable -NotAfter (Get-Date).AddYears(5) `
                -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}') -CertStoreLocation Cert:\CurrentUser\My
            Save-WinPhoneConfig @{ certificateThumbprint = $cert.Thumbprint }
            "Signing certificate: created $($cert.Subject) ($($cert.Thumbprint))"
        } else {
            "Signing certificate: $((Get-WinPhoneCertificate $config).Subject)"
        }

        $head = git -C $flutterRoot rev-parse HEAD 2>$null
        $want = git -C $flutterRoot rev-list -n 1 "$pinned" 2>$null
        if ($head -ne $want) { Write-Warning "$flutterRoot is not at Flutter $pinned, which this tool's engines and patches are made for." }
        $engineDlls = 'release', 'debug' | ForEach-Object { Join-Path $flutterRoot "engine\src\out\win_${_}_arm\flutter_engine.dll" }
        $haveRunner = Test-Path (Join-Path $config.RunnerTemplate 'AppxManifest.xml')
        if ($Download -or -not $haveRunner -or ($engineDlls | Where-Object { -not (Test-Path $_) })) {
            Install-WinPhoneRelease $config $flutterRoot $pinned $Release
        }
        foreach ($engine in 'release', 'debug') {
            $dll = Join-Path $flutterRoot "engine\src\out\win_${engine}_arm\flutter_engine.dll"
            "Phone engine ($engine): $(if (Test-Path $dll) { 'present' } else { 'missing' })"
        }
        "Runner template: $(if (Test-Path (Join-Path $config.RunnerTemplate 'AppxManifest.xml')) { $config.RunnerTemplate } else { 'missing' })"
        'Next: flutter-winphone doctor, then flutter-winphone ide-setup for IDEs.'
    }
    'doctor' {
        $checks = @(
            @("Settings ($($config.Path))", ([bool]$flutterRoot)),
            @('Flutter checkout with the phone engine', ($flutterRoot -and (Test-Path "$flutterRoot\bin\flutter.bat") -and (Test-Path "$flutterRoot\engine\src\out\win_release_arm\flutter_engine.dll"))),
            @('Debug engine', ($flutterRoot -and (Test-Path "$flutterRoot\engine\src\out\win_debug_arm\flutter_engine.dll"))),
            @("Prebuilt runner ($runnerTemplate)", ((Test-Path (Join-Path $runnerTemplate 'AppxManifest.xml')))),
            @('Windows SDK packaging tools', ([bool]$config.SdkTools)),
            @('WinAppDeployCmd 10.0.14393 (Windows 10 SDK 10.0.14393)', ([bool]$deployCmd)),
            @('VCLibs 14.0 ARM package (Visual Studio 2015 UWP tools), for phones without it', ([bool]$config.VCLibs)),
            @('Signing certificate', ($config.CertificateThumbprint -and (Test-Path "Cert:\CurrentUser\My\$($config.CertificateThumbprint)"))),
            @('IP over USB service running', ((Get-Service IpOverUsbSvc -ErrorAction SilentlyContinue).Status -eq 'Running'))
        )
        $msbuild = Test-Path $config.MSBuild
        foreach ($c in $checks) { '{0} {1}' -f $(if ($c[1]) { '[ok]     ' } else { '[missing]' }), $c[0] }
        if (-not $flutterRoot) { 'Run: flutter-winphone setup -FlutterRoot <the Flutter checkout with the phone engine builds>' }
        '{0} Visual Studio 2015 MSBuild (only to rebuild the runner)' -f $(if ($msbuild) { '[ok]     ' } else { '[absent] ' })
        $os = Test-Portal
        if (-not $os) { '[missing] Phone: Device Portal does not answer on USB. Plug the phone in, unlock it, and turn on Settings > Update & security > For developers > Device Portal.'; break }
        "[ok]      Phone: Windows $($os.OsVersion) ($($os.OsEdition))"
        if ($deployCmd) { '{0} VCLibs 14.0 on the phone{1}' -f $(if (Test-WinPhoneVCLibs $deployCmd) { '[ok]     ', '' } else { '[missing]', ' (install adds it from the PC)' }) }
        $sideloaded = @((Get-Portal '/api/app/packagemanager/packages').InstalledPackages | Where-Object { $_.PackageOrigin -in 4, 5 })
        '{0} Sideloaded apps: {1} of {2}' -f $(if ($sideloaded.Count -lt $sideloadLimit) { '[ok]     ' } else { '[full]   ' }), $sideloaded.Count, $sideloadLimit
        $usbRoute = [bool](Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\IpOverUsb\*' -ErrorAction SilentlyContinue |
            Where-Object { $_.LocalPort -eq $vmServicePort -and $_.DestinationPort -eq $vmServicePort })
        if ($usbRoute) { '[ok]      Debug runs over USB (IP-over-USB mapping for port 8181)' }
        else { '{0} Phone on Wi-Fi (needed for debug runs without the USB mapping in the README)' -f $(if (Get-PhoneWifiAddress) { '[ok]     ' } else { '[missing]' }) }
        $settings = Join-Path $env:APPDATA '.flutter_custom_devices.json'
        '{0} Flutter device "winphone" for IDEs{1}' -f $(if ((Test-Path $settings) -and (Get-Content $settings -Raw) -match '"winphone"') { '[ok]     ', '' } else { '[not set]', ' (run flutter-winphone ide-setup)' })
    }
    'devices' {
        $os = Test-Portal
        if (-not $os) { 'No Windows Phone found: Device Portal does not answer on USB.'; break }
        "Windows Phone (mobile) • winphone • windows-arm • Windows $($os.OsVersion)"
    }
    'create' {
        $project = Get-ProjectInfo $Path
        $winphone = Join-Path $project.Dir 'winphone'
        New-Item -ItemType Directory -Force $winphone | Out-Null
        Set-Content (Join-Path $winphone '.gitignore') "# flutter-winphone writes main.dart on every build from the project's packages.`r`nmain.dart"
        & $lumia -Project $project.Dir -EntryOnly
        # The build writes pubspec_overrides.yaml for the patched Material and Cupertino packages;
        # it names paths on this PC, so it stays out of the project's history.
        $ignore = Join-Path $project.Dir '.gitignore'
        if (-not (Test-Path $ignore) -or -not (Select-String -Path $ignore -Pattern '^/?pubspec_overrides\.yaml$' -Quiet)) {
            Add-Content $ignore "`r`n# flutter-winphone`r`npubspec_overrides.yaml"
        }
        # Run configurations that start the app from the phone's entry point.
        $runDir = Join-Path $project.Dir '.run'
        $runFile = Join-Path $runDir 'winphone.run.xml'
        # The file is this tool's own, so each create writes its current version.
        New-Item -ItemType Directory -Force $runDir | Out-Null
        Set-Content $runFile -Encoding utf8 @'
<component name="ProjectRunConfigurationManager">
  <configuration default="false" name="winphone" type="FlutterRunConfigurationType" factoryName="Flutter">
    <option name="additionalArgs" value="-d winphone --dart-define=flutter.windows_phone=true" />
    <option name="filePath" value="$PROJECT_DIR$/winphone/main.dart" />
    <method v="2" />
  </configuration>
</component>
'@
        $vscode = Join-Path $project.Dir '.vscode\launch.json'
        # A launch.json that holds only this tool's configuration is rewritten; any other stays as it is.
        $ownLaunch = (Test-Path $vscode) -and ((Get-Content $vscode -Raw) -match '"deviceId": "winphone"') -and
            ([regex]::Matches((Get-Content $vscode -Raw), '"name"').Count -eq 1)
        if (-not (Test-Path $vscode) -or $ownLaunch) {
            New-Item -ItemType Directory -Force (Split-Path $vscode) | Out-Null
            Set-Content $vscode -Encoding utf8 @'
{
  "version": "0.2.0",
  "configurations": [
    { "name": "winphone", "request": "launch", "type": "dart", "program": "winphone/main.dart", "deviceId": "winphone", "args": ["--dart-define=flutter.windows_phone=true"] }
  ]
}
'@
        }
        "Set up $($project.Name) for Windows Phone. Next: flutter-winphone run"
    }
    'icons' {
        $project = Get-ProjectInfo $Path
        . (Join-Path $PSScriptRoot 'winphone-icons.ps1')
        $made = New-WinPhoneIcons $project.Dir
        if ($made.Config.Section -eq 'flutter_launcher_icons') {
            'pubspec.yaml has no flutter_winphone_icons section, so the icons come from flutter_launcher_icons: image_path, with no padding.'
        }
        "Wrote $($WinPhoneIconFiles.Count) icons to $($made.Folder). Commit them; every build packs them. Next: flutter-winphone run"
    }
    'build' {
        $project = Get-ProjectInfo $Path
        $engine = if ($Debug) { 'Debug' } else { 'Release' }
        $extra = @{}
        if ($Bundle) { $extra.Bundle = $Bundle }
        if ($Define) { $extra.Define = $Define }
        & $lumia -Project $project.Dir -Engine $engine -NoInstall @extra
    }
    'install' { Install-Package (Get-ProjectInfo $Path) }
    'uninstall' {
        $project = Get-ProjectInfo $Path
        $app = Get-InstalledApp $project.Name
        if (-not $app) { "$($project.Name) is not installed."; break }
        & $deployCmd uninstall -package $app.PackageFullName -ip 127.0.0.1 2>&1 | Select-Object -Last 1
    }
    'run' {
        $project = Get-ProjectInfo $Path
        $logArgs = @{}
        if ($Logs -and -not $Debug) { $logArgs.Logs = $true }
        if ($Define) { $logArgs.Define = $Define }
        & $lumia -Project $project.Dir -Engine $(if ($Debug) { 'Debug' } else { 'Release' }) -NoInstall @logArgs
        Install-Package $project
        $app = Start-App $project.Name
        "Started $($project.Name)."
        if ($Debug) {
            $url = Wait-VmService $project
            if ($NoAttach) { "The Dart VM service is listening on $url"; break }
            $entry = if (Test-Path (Join-Path $project.Dir 'winphone\main.dart')) { 'winphone\main.dart' } else { 'build\lumia\lumia_main.dart' }
            # flutter attach gets no log from this device, so a second process prints it to the same console.
            $shell = (Get-Process -Id $PID).Path
            $logProcess = Start-Process $shell -NoNewWindow -PassThru -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath, 'logs', '-Path', $project.Dir
            Push-Location $project.Dir
            # Hot restart recompiles here, so the define has to match the build's.
            try { & "$flutterRoot\bin\flutter.bat" attach --debug-url $url -t $entry -d windows --dart-define=flutter.windows_phone=true @(foreach ($d in $Define) { "--dart-define=$d" }) }
            finally { Pop-Location; Stop-Process -Id $logProcess.Id -ErrorAction SilentlyContinue }
        } elseif ($Logs) {
            Watch-PhoneLog $project $app
        }
    }
    'logs' {
        $project = Get-ProjectInfo $Path
        $app = Get-InstalledApp $project.Name
        if (-not $app) { throw "$($project.Name) is not installed." }
        Watch-PhoneLog $project $app
    }
    'launch' {
        # The custom device's runDebug: starts the app, prints the VM service URL for the Flutter
        # tool to find, and stays until the app ends.
        $project = Get-ProjectInfo $Path
        $app = Start-App $(if ($AppName) { $AppName } else { $project.Name })
        $url = Wait-VmService $project
        "The Dart VM service is listening on $url"
        # The Flutter tool shows this command's output as the device log.
        Watch-PhoneLog $project $app
    }
    'ide-setup' {
        $self = $PSCommandPath
        $shell = if (Get-Command pwsh -ErrorAction SilentlyContinue) { 'pwsh' } else { 'powershell' }
        $ps = @($shell, '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $self)
        $device = [ordered]@{
            id = 'winphone'; label = 'Windows Phone'; sdkNameAndVersion = 'Windows 10 Mobile'; enabled = $true
            ping = $ps + @('devices'); pingSuccessRegex = 'winphone'
            postBuild = $ps + @('build', '-Debug', '-Bundle', '${localPath}')
            install = $ps + @('install')
            # Flutter uninstalls before each install; an update keeps the app's data instead.
            uninstall = @('cmd', '/c', 'exit', '0')
            runDebug = $ps + @('launch', '-AppName', '${appName}')
            forwardPort = $null; forwardPortSuccessRegex = $null; screenshot = $null
        }
        $file = Join-Path $env:APPDATA '.flutter_custom_devices.json'
        $config = if (Test-Path $file) { Get-Content $file -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
        $list = @(@($config.'custom-devices') | Where-Object { $_ -and $_.id -ne 'winphone' }) + [pscustomobject]$device
        $config | Add-Member -Force -NotePropertyName 'custom-devices' -NotePropertyValue $list
        Set-Content $file ($config | ConvertTo-Json -Depth 6) -Encoding utf8
        & "$flutterRoot\bin\flutter.bat" config --enable-custom-devices | Out-Null
        "The phone is the Flutter device ""winphone"" (debug runs). Try: flutter devices"
    }
}
