# Starts any project that flutter-lumia.ps1 installed with -Remote, sends a few touches, and
# collects the app's log, the host's report, Flutter errors and the last frame (docs/how-it-works.md).
#
#   smoke-check.ps1 -Project C:\code\material_3_demo
#   smoke-check.ps1 -Project C:\code\form_app -Steps 'tap/170/300', 'drag/170/500/170/200/300', 'back'
#
# -Project is the project's folder: the app's name comes from its pubspec, and the test server's
# token from the build\lumia\remote-token.txt that its -Remote build wrote.
# Each step is a test server route without its leading slash
# (tap/x/y and drag/x1/y1/x2/y2/ms in view pixels, type/text, back, orientation/landscape),
# sent -StepWait seconds apart, after -StartWait seconds for the first frame.
# -RenderScale 0.5 overrides the package's render scale for this run; 0 keeps the package's.
param(
    [Parameter(Mandatory = $true)] [string]$Project,
    [string[]]$Steps = @(),
    [int]$Seconds = 40,
    [int]$StartWait = 10,
    [int]$StepWait = 3,
    [double]$RenderScale = 0
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$portal = 'http://127.0.0.1:10080'
$Project = (Resolve-Path $Project).Path
$App = (Select-String -Path (Join-Path $Project 'pubspec.yaml') -Pattern '^name:\s*(\S+)').Matches[0].Groups[1].Value
$token = Get-Content (Join-Path $Project 'build\lumia\remote-token.txt') -Raw -ErrorAction SilentlyContinue
if (-not $token) { throw "$Project has no build\lumia\remote-token.txt. Build it with flutter-lumia.ps1 -Remote." }
$token = $token.Trim()

function Get-Portal($path) { (Invoke-WebRequest "$portal$path" -UseBasicParsing -TimeoutSec 30).Content | ConvertFrom-Json }
function ConvertTo-B64($text) { [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($text)) }
function Invoke-App($path, [int]$timeout = 30) { (Invoke-WebRequest "http://${phone}:8820/$token$path" -UseBasicParsing -TimeoutSec $timeout).Content }

$wlan = (Get-Portal '/api/networking/ipconfig').Adapters | Where-Object Description -match 'Wireless LAN'
$phone = $wlan.IpAddresses | ForEach-Object IpAddress | Where-Object { $_ -ne '0.0.0.0' } | Select-Object -First 1
if (-not $phone) { throw 'The phone has no Wi-Fi address. Is Wi-Fi on?' }

# Only one app can serve port 8820, so every test app is closed first.
$packages = (Get-Portal '/api/app/packagemanager/packages').InstalledPackages
foreach ($other in ($packages | Where-Object { $_.Name -eq 'ThumbTestUwp' -or $_.PackageFamilyName -like 'FlutterLumia.*' })) {
    try { Invoke-WebRequest "$portal/api/taskmanager/app?package=$(ConvertTo-B64 $other.PackageFullName)" -Method Delete -UseBasicParsing -TimeoutSec 30 | Out-Null } catch {}
}
Start-Sleep 2
$package = $packages | Where-Object Name -eq $App | Select-Object -First 1
if (-not $package) { throw "$App is not installed." }
Invoke-WebRequest "$portal/api/taskmanager/app?appid=$(ConvertTo-B64 $package.PackageRelativeId)&package=$(ConvertTo-B64 $package.PackageFullName)" -Method Post -UseBasicParsing -TimeoutSec 60 | Out-Null
$deadline = (Get-Date).AddSeconds(60)
while ($true) {
    try { Invoke-App '/ping' 5 | Out-Null; break } catch { if ((Get-Date) -gt $deadline) { throw "$App does not answer on port 8820. Was it built with -Remote?" }; Start-Sleep 2 }
}

Invoke-App "/renderscale/$($RenderScale.ToString([Globalization.CultureInfo]::InvariantCulture))" | Out-Null
"run -> $(Invoke-App "/run/flutter-full/$Seconds/0")"
Start-Sleep $StartWait
foreach ($step in $Steps) {
    "$step -> $(Invoke-App "/$step")"
    Start-Sleep $StepWait
}

while ((Invoke-App '/status') -eq 'running') { Start-Sleep 2 }
$folder = Join-Path $repo "apps\DartEngineUwp\out\phone-runs\$(Get-Date -Format yyyyMMdd-HHmmss)-$App"
New-Item -ItemType Directory -Force $folder | Out-Null
Set-Content (Join-Path $folder 'result.txt') (Invoke-App '/result')
foreach ($name in 'flutter-log.txt', 'flutter-report.txt', 'flutter-exceptions.txt', 'flutter-stderr.txt') {
    Set-Content (Join-Path $folder $name) (Invoke-App "/file/$name")
}
Invoke-WebRequest "http://${phone}:8820/$token/file/flutter-frame.ppm" -UseBasicParsing -TimeoutSec 60 -OutFile (Join-Path $folder 'flutter-frame.ppm')
"Results in $folder"
$report = Get-Content (Join-Path $folder 'flutter-report.txt')
$report | Where-Object { $_ -match '^(frames presented|whole run|app memory peak|platform message)' } | ForEach-Object { $_.Substring(0, [Math]::Min(220, $_.Length)) }
$log = Get-Content (Join-Path $folder 'flutter-log.txt')
$errors = $log | Where-Object { $_ -match 'EXCEPTION|Exception|Error|══' }
"Flutter log: $($log.Count) lines, $($errors.Count) that look like errors"
$errors | Select-Object -First 20
