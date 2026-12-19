param([string]$Out = "$PSScriptRoot\..\icon")
# Draws the Medway Drive icon: Rochester Castle's keep and the bridge over the river at sunset,
# with a red hatchback on the bridge. Writes icon.png (256 px, for Godot) and icon.ico (256..16 px).
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = "Stop"

function Draw-Icon([int]$S) {
    $bmp = New-Object System.Drawing.Bitmap $S, $S, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = "AntiAlias"
    $g.Clear([System.Drawing.Color]::Transparent)
    $k = $S / 256.0
    function Get-Rect($x, $y, $w, $h) { New-Object System.Drawing.RectangleF ([float]($x * $k)), ([float]($y * $k)), ([float]($w * $k)), ([float]($h * $k)) }
    function Get-Pt($x, $y) { New-Object System.Drawing.PointF ([float]($x * $k)), ([float]($y * $k)) }

    # rounded tile with a sunset sky
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $r = 44 * $k
    $w = $S - 1
    $path.AddArc(0, 0, $r, $r, 180, 90); $path.AddArc($w - $r, 0, $r, $r, 270, 90)
    $path.AddArc($w - $r, $w - $r, $r, $r, 0, 90); $path.AddArc(0, $w - $r, $r, $r, 90, 90); $path.CloseFigure()
    $sky = New-Object System.Drawing.Drawing2D.LinearGradientBrush (Get-Pt 0 0), (Get-Pt 0 256), ([System.Drawing.Color]::FromArgb(255, 32, 46, 92)), ([System.Drawing.Color]::FromArgb(255, 246, 150, 70))
    $blend = New-Object System.Drawing.Drawing2D.ColorBlend 3
    $blend.Colors = @([System.Drawing.Color]::FromArgb(255, 28, 40, 88), [System.Drawing.Color]::FromArgb(255, 200, 96, 110), [System.Drawing.Color]::FromArgb(255, 250, 170, 80))
    $blend.Positions = @(0.0, 0.55, 1.0)
    $sky.InterpolationColors = $blend
    $g.FillPath($sky, $path)
    $g.SetClip($path)

    # sun
    $g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 255, 214, 120))), (Get-Rect 150 92 70 70))

    $stone = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 34, 30, 40))
    # castle keep: square tower with four corner turrets and battlements
    $g.FillRectangle($stone, (Get-Rect 46 70 92 120))
    foreach ($tx in 40, 120) { $g.FillRectangle($stone, (Get-Rect $tx 54 24 136)) }
    for ($i = 0; $i -lt 5; $i++) { $g.FillRectangle($stone, (Get-Rect (64 + $i * 14) 62 8 10)) }
    foreach ($tx in 40, 120) { for ($i = 0; $i -lt 2; $i++) { $g.FillRectangle($stone, (Get-Rect ($tx + $i * 15) 46 9 10)) } }
    $win = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 250, 180, 90))
    foreach ($wy in 96, 130) { foreach ($wx in 76, 100) { $g.FillRectangle($win, (Get-Rect $wx $wy 8 16)) } }

    # river
    $g.FillRectangle((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 30, 62, 98))), (Get-Rect 0 200 256 56))
    $g.FillRectangle((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(140, 250, 170, 80))), (Get-Rect 150 210 70 5))

    # bridge deck with arches
    $deck = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 52, 48, 58))
    $g.FillRectangle($deck, (Get-Rect 0 176 256 16))
    foreach ($ax in -20, 60, 140, 220) {
        $g.FillRectangle($deck, (Get-Rect ($ax + 52) 190 16 40))
    }

    # red hatchback on the bridge
    $red = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 214, 30, 40))
    $body = New-Object System.Drawing.Drawing2D.GraphicsPath
    $body.AddPolygon([System.Drawing.PointF[]]@((Get-Pt 112 176), (Get-Pt 112 160), (Get-Pt 140 156), (Get-Pt 156 140), (Get-Pt 198 140), (Get-Pt 214 156), (Get-Pt 226 160), (Get-Pt 228 176)))
    $g.FillPath($red, $body)
    $glass = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 150, 200, 235))
    $g.FillPolygon($glass, [System.Drawing.PointF[]]@((Get-Pt 146 156), (Get-Pt 160 145), (Get-Pt 182 145), (Get-Pt 182 156)))
    $g.FillPolygon($glass, [System.Drawing.PointF[]]@((Get-Pt 188 156), (Get-Pt 188 145), (Get-Pt 196 145), (Get-Pt 208 156)))
    $tyre = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 18, 18, 20))
    foreach ($wx in 128, 196) { $g.FillEllipse($tyre, (Get-Rect $wx 164 24 24)); $g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 190, 190, 196))), (Get-Rect ($wx + 7) 171 10 10)) }
    $g.FillRectangle((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 255, 240, 200))), (Get-Rect 222 162 6 6))

    $g.ResetClip()
    $g.Dispose()
    return $bmp
}

New-Item -ItemType Directory -Force $Out | Out-Null
$sizes = 256, 64, 48, 32, 16
$pngs = @()
foreach ($s in $sizes) {
    $b = Draw-Icon $s
    $ms = New-Object System.IO.MemoryStream
    $b.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    if ($s -eq 256) { $b.Save("$Out\icon.png", [System.Drawing.Imaging.ImageFormat]::Png) }
    $b.Dispose()
    $pngs += , $ms.ToArray()
}
# .ico with PNG-compressed images
$fs = [System.IO.File]::Create("$Out\icon.ico")
$bw = New-Object System.IO.BinaryWriter $fs
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$sizes.Count)
$off = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $s = $sizes[$i]; $d = $pngs[$i]
    $bw.Write([byte]($s % 256)); $bw.Write([byte]($s % 256)); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$d.Length); $bw.Write([uint32]$off)
    $off += $d.Length
}
foreach ($d in $pngs) { $bw.Write($d) }
$bw.Close()
"icon written: $Out\icon.png, $Out\icon.ico"
