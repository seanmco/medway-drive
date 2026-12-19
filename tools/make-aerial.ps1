param([string]$Out = "$PSScriptRoot\..\icon\aerial.jpg", [int]$Size = 1600, [double]$Span = 9000, [double]$Cx = -300, [double]$Cz = 700)
# Draws the night-time aerial view of the Medway towns used behind the loading screen,
# from the game's own data: the water map and the sat nav road graph. No downloads.
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$meta = Get-Content "$root\data\meta.json" -Raw | ConvertFrom-Json
$nav = Get-Content "$root\data\nav.json" -Raw | ConvertFrom-Json
$water = [System.Drawing.Bitmap]::FromFile("$root\data\water_map.png")
$bmp = New-Object System.Drawing.Bitmap $Size, $Size
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = "AntiAlias"
$g.InterpolationMode = "HighQualityBicubic"
$k = $Size / $Span
$x0 = $Cx - $Span / 2; $z0 = $Cz - $Span / 2

# land, then the water map stretched over it (water pixels are the bright ones)
$g.Clear([System.Drawing.Color]::FromArgb(255, 16, 26, 22))
$mpp = $meta.w / $water.Width
$src = New-Object System.Drawing.RectangleF ([float](($x0 - $meta.x0) / $mpp)), ([float](($z0 - $meta.z0) / $mpp)), ([float]($Span / $mpp)), ([float]($Span / $mpp))
$ia = New-Object System.Drawing.Imaging.ImageAttributes
# recolour: bright (water) -> deep blue, dark (land) -> transparent
$cm = New-Object System.Drawing.Imaging.ColorMatrix
$cm.Matrix00 = 0; $cm.Matrix11 = 0; $cm.Matrix22 = 0; $cm.Matrix33 = 0
$cm.Matrix03 = 1.0      # alpha from the red channel
$cm.Matrix40 = 0.05; $cm.Matrix41 = 0.14; $cm.Matrix42 = 0.26
$ia.SetColorMatrix($cm)
$dst = New-Object System.Drawing.Rectangle 0, 0, $Size, $Size
$g.DrawImage($water, $dst, $src.X, $src.Y, $src.Width, $src.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)

# roads as street lighting: a soft glow under a bright core, wider and warmer for bigger roads
$pts = $nav.pts; $edges = $nav.edges
$style = @(
    @{ w = 5.0; c = [System.Drawing.Color]::FromArgb(255, 255, 214, 150) },
    @{ w = 3.6; c = [System.Drawing.Color]::FromArgb(255, 255, 196, 120) },
    @{ w = 2.6; c = [System.Drawing.Color]::FromArgb(235, 250, 184, 110) },
    @{ w = 1.6; c = [System.Drawing.Color]::FromArgb(200, 236, 170, 104) },
    @{ w = 1.0; c = [System.Drawing.Color]::FromArgb(120, 200, 150, 100) })
foreach ($pass in "glow", "core") {
    for ($cls = 4; $cls -ge 0; $cls--) {
        $s = $style[$cls]
        $col = if ($pass -eq "glow") { [System.Drawing.Color]::FromArgb(34, 255, 170, 80) } else { $s.c }
        $wd = if ($pass -eq "glow") { $s.w * 4.5 } else { $s.w }
        $pen = New-Object System.Drawing.Pen $col, ([float]$wd)
        $pen.LineJoin = "Round"; $pen.StartCap = "Round"; $pen.EndCap = "Round"
        for ($e = 0; $e -lt $edges.Count; $e += 8) {
            if ($edges[$e + 3] -ne $cls) { continue }
            $p0 = $edges[$e + 5]; $n = $edges[$e + 6]
            if ($n -lt 2) { continue }
            $fx = ($pts[$p0 * 2] / 10.0 - $x0) * $k; $fz = ($pts[$p0 * 2 + 1] / 10.0 - $z0) * $k
            if ($fx -lt -200 -or $fx -gt $Size + 200 -or $fz -lt -200 -or $fz -gt $Size + 200) { continue }
            $arr = New-Object System.Drawing.PointF[] $n
            for ($i = 0; $i -lt $n; $i++) {
                $arr[$i] = New-Object System.Drawing.PointF ([float](($pts[($p0 + $i) * 2] / 10.0 - $x0) * $k)), ([float](($pts[($p0 + $i) * 2 + 1] / 10.0 - $z0) * $k))
            }
            $g.DrawLines($pen, $arr)
        }
        $pen.Dispose()
    }
}
$g.Dispose()
$enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" }
$ep = New-Object System.Drawing.Imaging.EncoderParameters 1
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 88L
$bmp.Save($Out, $enc, $ep)
"aerial written: $Out"
