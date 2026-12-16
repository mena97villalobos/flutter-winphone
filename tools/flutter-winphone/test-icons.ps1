# Checks winphone-icons.ps1 on scratch projects: the sizes it writes, where it places the image,
# the pubspec settings it accepts and refuses, and the build's warnings.
# It needs no phone, Flutter checkout or settings.
#
#   test-icons.ps1
param([string]$Scratch = (Join-Path ([IO.Path]::GetTempPath()) 'flutter-winphone-icons-test'))
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'winphone-icons.ps1')
$failures = 0

function Test-Case($name, [bool]$ok) {
    "{0,-6} {1}" -f $(if ($ok) { '[ok]' } else { '[FAIL]' }), $name
    if (-not $ok) { $script:failures++ }
}

function New-Project($name, $pubspec) {
    $dir = Join-Path $Scratch $name
    New-Item -ItemType Directory -Force (Join-Path $dir 'assets') | Out-Null
    Set-Content (Join-Path $dir 'pubspec.yaml') "name: $name`r`n$pubspec" -Encoding utf8
    $dir
}

# A 600x300 red image: not square, so the fit and the centering both show.
function New-Image($path, $width = 600, $height = 300) {
    $bitmap = [Drawing.Bitmap]::new($width, $height, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bitmap)
    $g.Clear([Drawing.Color]::Red)
    $g.Dispose()
    $bitmap.Save($path, [Drawing.Imaging.ImageFormat]::Png)
    $bitmap.Dispose()
}

function Get-Pixel($file, $x, $y) {
    $bitmap = [Drawing.Bitmap]::new($file)
    try { $bitmap.GetPixel($x, $y) } finally { $bitmap.Dispose() }
}

function Get-Warnings([scriptblock]$block) {
    $warnings = @()
    & $block 3>&1 | ForEach-Object { if ($_ -is [Management.Automation.WarningRecord]) { $warnings += $_.Message } }
    $warnings
}

if (Test-Path $Scratch) { Remove-Item $Scratch -Recurse -Force }

# Sizes and placement.
$app = New-Project 'sizes' "flutter_winphone_icons:`r`n  image_path: assets/icon.png   # a comment`r`n  padding: 0.25`r`n"
New-Image (Join-Path $app 'assets\icon.png')
$made = New-WinPhoneIcons $app
$sizesOk = $true
foreach ($file in $WinPhoneIconFiles.Keys) {
    $image = [Drawing.Image]::FromFile((Join-Path $made.Folder $file))
    $sizesOk = $sizesOk -and $image.Width -eq $WinPhoneIconFiles[$file][0] -and $image.Height -eq $WinPhoneIconFiles[$file][1] -and
        $image.PixelFormat -eq [Drawing.Imaging.PixelFormat]::Format32bppArgb
    $image.Dispose()
}
Test-Case 'writes the seven files at the runner sizes, with alpha' $sizesOk
$tile = Join-Path $made.Folder 'Square150x150Logo.scale-200.png'
# padding 0.25 leaves a 150-wide box in the 300 tile; the 2:1 image fills it 150x75, centered.
Test-Case 'leaves the padding transparent' ((Get-Pixel $tile 10 150).A -eq 0 -and (Get-Pixel $tile 150 100).A -eq 0)
Test-Case 'draws the image in the middle' ((Get-Pixel $tile 150 150).R -eq 255 -and (Get-Pixel $tile 150 150).A -eq 255)
Test-Case 'keeps the image inside the box' ((Get-Pixel $tile 60 150).A -eq 0 -and (Get-Pixel $tile 240 150).A -eq 0)
$splash = Join-Path $made.Folder 'SplashScreen.scale-200.png'
Test-Case 'pads the splash screen at least a quarter' ((Get-Pixel $splash 620 140).A -eq 0)

# Background color.
$app = New-Project 'background' "flutter_winphone_icons:`r`n  image_path: assets/icon.png`r`n  background_color: `"#1ba1e2`"`r`n"
New-Image (Join-Path $app 'assets\icon.png')
$made = New-WinPhoneIcons $app
$corner = Get-Pixel (Join-Path $made.Folder 'Square150x150Logo.scale-200.png') 2 2
Test-Case 'fills the tile with background_color' ($corner.R -eq 0x1b -and $corner.G -eq 0xa1 -and $corner.B -eq 0xe2 -and $corner.A -eq 255)
Test-Case 'leaves the splash screen and lock screen badge transparent' ((Get-Pixel (Join-Path $made.Folder 'SplashScreen.scale-200.png') 2 2).A -eq 0 -and
    (Get-Pixel (Join-Path $made.Folder 'LockScreenLogo.scale-200.png') 1 1).A -eq 0)

# flutter_launcher_icons as the fallback, with a nested block that has its own image_path.
$app = New-Project 'launcher' ("flutter_launcher_icons:`r`n  android: true`r`n  image_path: `"assets/icon.png`"`r`n# a comment`r`n" +
    "  windows:`r`n    generate: true`r`n    image_path: assets/windows.png`r`n  min_sdk_android: 21`r`n")
New-Image (Join-Path $app 'assets\icon.png') 300 300
$made = New-WinPhoneIcons $app
Test-Case 'reads flutter_launcher_icons image_path when it is all there is' ($made.Config.Section -eq 'flutter_launcher_icons' -and
    (Get-Pixel (Join-Path $made.Folder 'Square150x150Logo.scale-200.png') 1 1).A -eq 255)
Test-Case 'takes the top-level image_path, not a nested one' ((Split-Path $made.Config.Image -Leaf) -eq 'icon.png')

# Settings it refuses.
foreach ($case in @(
        @{ Name = 'no section'; Pubspec = "flutter:`r`n  uses-material-design: true`r`n"; Expect = 'names no icon' },
        @{ Name = 'a missing image'; Pubspec = "flutter_winphone_icons:`r`n  image_path: assets/none.png`r`n"; Expect = 'does not exist' },
        @{ Name = 'padding 0.6'; Pubspec = "flutter_winphone_icons:`r`n  image_path: assets/icon.png`r`n  padding: 0.6`r`n"; Expect = 'padding' },
        @{ Name = 'a color name'; Pubspec = "flutter_winphone_icons:`r`n  image_path: assets/icon.png`r`n  background_color: blue`r`n"; Expect = 'background_color' })) {
    $app = New-Project ('refuse-' + ($case.Name -replace '\W', '-')) $case.Pubspec
    New-Image (Join-Path $app 'assets\icon.png')
    $message = $null
    try { New-WinPhoneIcons $app | Out-Null } catch { $message = $_.Exception.Message }
    Test-Case "refuses $($case.Name)" ($message -and $message.Contains($case.Expect))
}

# The build's side.
$assets = Join-Path $Scratch 'layout-assets'
New-Item -ItemType Directory -Force $assets | Out-Null
$plain = New-Project 'plain' "flutter:`r`n"
$warnings = Get-Warnings { $script:count = Copy-WinPhoneIcons $plain $assets }
Test-Case 'copies nothing and says nothing for a project without icons' ($count -eq 0 -and $warnings.Count -eq 0)

$unmade = New-Project 'unmade' "flutter_winphone_icons:`r`n  image_path: assets/icon.png`r`n"
New-Image (Join-Path $unmade 'assets\icon.png')
$warnings = Get-Warnings { $script:count = Copy-WinPhoneIcons $unmade $assets }
Test-Case 'warns when pubspec names an icon that was never generated' ($count -eq 0 -and ($warnings -join ' ').Contains('run flutter-winphone icons'))

New-WinPhoneIcons $unmade | Out-Null
Set-Content (Join-Path $unmade 'winphone\Assets\extra.png') 'x'
$warnings = Get-Warnings { $script:count = Copy-WinPhoneIcons $unmade $assets }
Test-Case 'copies the seven icons and leaves out other files' ($count -eq 7 -and ($warnings -join ' ').Contains('extra.png') -and
    -not (Test-Path (Join-Path $assets 'extra.png')))

Remove-Item (Join-Path $unmade 'winphone\Assets\extra.png')
(Get-Item (Join-Path $unmade 'assets\icon.png')).LastWriteTime = (Get-Date).AddMinutes(5)
$warnings = Get-Warnings { $script:count = Copy-WinPhoneIcons $unmade $assets }
Test-Case 'warns when the image is newer than the icons' (($warnings -join ' ').Contains('changed after'))

Remove-Item $Scratch -Recurse -Force
if ($failures) { throw "$failures icon checks failed." }
'All icon checks passed.'
