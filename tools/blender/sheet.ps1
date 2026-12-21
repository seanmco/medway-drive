# Contact sheet of Blender preview renders: tools/blender/sheet.ps1 -Names a,b,c -Out previews/_sheet.png
param([string[]]$Names, [string]$Out = "$PSScriptRoot\previews\_sheet.png", [int]$Cols = 4)
Add-Type -AssemblyName System.Drawing
$W = 640; $H = 400
$rows = [math]::Ceiling($Names.Count / $Cols)
$bmp = New-Object Drawing.Bitmap ($W * $Cols), ($H * $rows)
$g = [Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = 'HighQualityBicubic'
$g.Clear([Drawing.Color]::White)
$font = [Drawing.Font]::new('Segoe UI', [single]15, [Drawing.FontStyle]::Bold)
for ($i = 0; $i -lt $Names.Count; $i++) {
    $p = Join-Path $PSScriptRoot "previews\$($Names[$i]).png"
    if (-not (Test-Path $p)) { continue }
    $im = [Drawing.Image]::FromFile($p)
    $x = ($i % $Cols) * $W; $y = [math]::Floor($i / $Cols) * $H
    $g.DrawImage($im, $x, $y, $W, $H)
    $g.DrawString($Names[$i], $font, [Drawing.Brushes]::Black, $x + 10, $y + 8)
    $im.Dispose()
}
$bmp.Save($Out)
$g.Dispose(); $bmp.Dispose()
$Out
