# App icons for the phone's Start tiles, app list and splash screen, dot-sourced by
# flutter-winphone.ps1 (the icons command) and flutter-lumia.ps1 (the build).
#
# The project names one source image in pubspec.yaml:
#
#   flutter_winphone_icons:
#     image_path: assets/icon.png      # square PNG, 300 px or larger
#     padding: 0.2                     # optional: fraction of a tile's side left empty on each side
#     background_color: "#1ba1e2"      # optional: fills the tiles and logos; without it they show the phone's accent color
#
# `flutter-winphone icons` writes the files below into winphone\Assets, and every build packs
# them in place of the runner's placeholders. The names, qualifiers and sizes are the runner's own
# (apps\FlutterRunnerUwp\Assets), so the manifest and the resource index stay as they are.

Add-Type -AssemblyName System.Drawing

$WinPhoneIconFiles = [ordered]@{
    # name = width, height, share of the padding (the small icons sit closer to their edges), least
    # padding, whether background_color fills it. The splash screen, lock screen badge and unplated
    # icon stay transparent: the phone draws them over its own background.
    'Square150x150Logo.scale-200.png'                    = 300, 300, 1.0, 0.0, $true
    'Wide310x150Logo.scale-200.png'                      = 620, 300, 1.0, 0.0, $true
    'Square44x44Logo.scale-200.png'                      = 88, 88, 0.5, 0.0, $true
    'Square44x44Logo.targetsize-24_altform-unplated.png' = 24, 24, 0.5, 0.0, $false
    'StoreLogo.png'                                      = 50, 50, 0.5, 0.0, $true
    'LockScreenLogo.scale-200.png'                       = 48, 48, 0.5, 0.0, $false
    'SplashScreen.scale-200.png'                         = 1240, 600, 1.5, 0.25, $false
}

# Reads the flutter_winphone_icons section, or flutter_launcher_icons' image_path when that is
# all the project has. Returns $null when neither names an image.
function Read-WinPhoneIconConfig($projectDir) {
    $lines = Get-Content (Join-Path $projectDir 'pubspec.yaml') -Encoding utf8
    foreach ($section in 'flutter_winphone_icons', 'flutter_launcher_icons') {
        $values = @{}
        $inside = $false
        $indent = $null
        foreach ($line in $lines) {
            if ($line -match "^$section\s*:\s*(#.*)?$") { $inside = $true; continue }
            if (-not $inside -or $line -match '^\s*(#.*)?$') { continue }
            if ($line -match '^\S') { break }
            # Only the section's own keys; flutter_launcher_icons nests web: and windows: blocks with their own image_path.
            $here = ($line -replace '^(\s*).*$', '$1').Length
            if ($null -eq $indent) { $indent = $here }
            if ($here -ne $indent) { continue }
            if ($line -match '^\s+([A-Za-z_]+)\s*:\s*(.*)$') {
                $key, $raw = $Matches[1], $Matches[2].Trim()
                $values[$key] = if ($raw -match '^"([^"]*)"' -or $raw -match "^'([^']*)'") { $Matches[1] } else { ($raw -replace '\s+#.*$', '').Trim() }
            }
        }
        if (-not $values['image_path']) { continue }
        if ($section -eq 'flutter_launcher_icons') { return [pscustomobject]@{ Section = $section; Image = Join-Path $projectDir $values['image_path']; Padding = 0.0; Background = $null } }
        $padding = 0.2
        if ($values['padding']) {
            $parsed = 0.0
            if (-not [double]::TryParse($values['padding'], [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$parsed) -or $parsed -lt 0 -or $parsed -gt 0.45) {
                throw "flutter_winphone_icons: padding is $($values['padding']); give a number from 0 to 0.45."
            }
            $padding = $parsed
        }
        $background = $null
        if ($values['background_color']) {
            if ($values['background_color'] -notmatch '^#?([0-9A-Fa-f]{6})$') { throw "flutter_winphone_icons: background_color is $($values['background_color']); give a color like `"#1ba1e2`"." }
            $background = [Drawing.ColorTranslator]::FromHtml("#$($Matches[1])")
        }
        return [pscustomobject]@{ Section = $section; Image = Join-Path $projectDir $values['image_path']; Padding = $padding; Background = $background }
    }
    $null
}

function New-WinPhoneIcons($projectDir) {
    $config = Read-WinPhoneIconConfig $projectDir
    if (-not $config) {
        throw "pubspec.yaml names no icon. Add this, with your image's path:`r`n`r`nflutter_winphone_icons:`r`n  image_path: assets/icon.png"
    }
    if (-not (Test-Path $config.Image)) { throw "The icon image $($config.Image) does not exist." }
    $out = Join-Path $projectDir 'winphone\Assets'
    New-Item -ItemType Directory -Force $out | Out-Null
    $source = [Drawing.Image]::FromFile((Resolve-Path $config.Image).Path)
    try {
        if ([Math]::Min($source.Width, $source.Height) -lt 300) {
            Write-Warning "$(Split-Path $config.Image -Leaf) is $($source.Width)x$($source.Height); the square tile is 300 px, so it will look soft. Use 300 px or larger."
        }
        $attributes = [Drawing.Imaging.ImageAttributes]::new()
        # Without this the edge pixels blend with transparent black and the icon gets a dark rim.
        $attributes.SetWrapMode([Drawing.Drawing2D.WrapMode]::TileFlipXY)
        foreach ($file in $WinPhoneIconFiles.Keys) {
            $width, $height, $share, $least, $fill = $WinPhoneIconFiles[$file]
            $padding = [Math]::Min(0.45, [Math]::Max($least, $config.Padding * $share))
            $boxW = $width - 2 * $padding * $height
            $boxH = $height * (1 - 2 * $padding)
            $scale = [Math]::Min($boxW / $source.Width, $boxH / $source.Height)
            $w = [Math]::Max(1, [int][Math]::Round($source.Width * $scale))
            $h = [Math]::Max(1, [int][Math]::Round($source.Height * $scale))
            $bitmap = [Drawing.Bitmap]::new($width, $height, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $graphics = [Drawing.Graphics]::FromImage($bitmap)
            try {
                $graphics.Clear($(if ($config.Background -and $fill) { $config.Background } else { [Drawing.Color]::Transparent }))
                $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $graphics.CompositingQuality = [Drawing.Drawing2D.CompositingQuality]::HighQuality
                $graphics.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::HighQuality
                $target = [Drawing.Rectangle]::new([int](($width - $w) / 2), [int](($height - $h) / 2), $w, $h)
                $graphics.DrawImage($source, $target, 0, 0, $source.Width, $source.Height, [Drawing.GraphicsUnit]::Pixel, $attributes)
                $bitmap.Save((Join-Path $out $file), [Drawing.Imaging.ImageFormat]::Png)
            } finally {
                $graphics.Dispose()
                $bitmap.Dispose()
            }
        }
    } finally {
        $source.Dispose()
    }
    [pscustomobject]@{ Folder = $out; Config = $config }
}

# The build's side: copies the project's icons over the runner's placeholders in $assetsDir.
# Returns how many it copied, and warns when they look older than the source image.
function Copy-WinPhoneIcons($projectDir, $assetsDir) {
    $icons = Join-Path $projectDir 'winphone\Assets'
    $config = $null
    try { $config = Read-WinPhoneIconConfig $projectDir } catch { Write-Warning $_.Exception.Message }
    if (-not (Test-Path $icons)) {
        if ($config) { Write-Warning "pubspec.yaml names an icon but winphone\Assets is missing; run flutter-winphone icons. This build has the placeholder icons." }
        return 0
    }
    $copied = 0
    foreach ($file in Get-ChildItem $icons -File) {
        if (-not $WinPhoneIconFiles.Contains($file.Name)) {
            Write-Warning "winphone\Assets\$($file.Name) is not one of the runner's icon files, so the build leaves it out."
            continue
        }
        $target = Join-Path $assetsDir $file.Name
        Copy-Item $file.FullName $target -Force
        # MSBuild copies an asset into the package only when its time changed.
        (Get-Item $target).LastWriteTime = Get-Date
        $copied++
    }
    if ($config -and (Test-Path $config.Image)) {
        $oldest = Get-ChildItem $icons -File | Sort-Object LastWriteTime | Select-Object -First 1
        if ($oldest -and (Get-Item $config.Image).LastWriteTime -gt $oldest.LastWriteTime) {
            Write-Warning "$(Split-Path $config.Image -Leaf) changed after winphone\Assets was written; run flutter-winphone icons to update the icons."
        }
    }
    $copied
}
