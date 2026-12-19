param(
  [Parameter(Mandatory = $true)][string]$Src,   # any image (a Gemini-generated texture, a photo)
  [Parameter(Mandatory = $true)][string]$Id,    # folder name under assets\tex
  [int]$Size = 1024,
  [double]$Bump = 3.0                           # strength of the bump map made from the image's light and dark
)
# Turns one image into a game texture set: assets\tex\<Id>\col.jpg (resized) and nrm.jpg (a normal map
# worked out from brightness). Prints the average colour to add to TEX_MEAN in scripts\landmarks.gd.
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$dir = Join-Path $root "assets\tex\$Id"
New-Item -ItemType Directory -Force $dir | Out-Null
$srcImg = [System.Drawing.Image]::FromFile((Resolve-Path $Src))
$bmp = New-Object System.Drawing.Bitmap $Size, $Size, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = 'HighQualityBicubic'
$side = [math]::Min($srcImg.Width, $srcImg.Height)
$g.DrawImage($srcImg, (New-Object System.Drawing.Rectangle 0, 0, $Size, $Size), (New-Object System.Drawing.Rectangle ([int](($srcImg.Width - $side) / 2)), ([int](($srcImg.Height - $side) / 2)), $side, $side), [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose(); $srcImg.Dispose()
$enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$ep = New-Object System.Drawing.Imaging.EncoderParameters 1
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 90L
$bmp.Save((Join-Path $dir "col.jpg"), $enc, $ep)
# brightness, then a wrapped Sobel filter for the normal map
$rect = New-Object System.Drawing.Rectangle 0, 0, $Size, $Size
$data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$stride = $data.Stride
$buf = New-Object byte[] ($stride * $Size)
[Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buf, 0, $buf.Length)
$bmp.UnlockBits($data)
$lum = New-Object 'double[]' ($Size * $Size)
$sr = 0.0; $sg = 0.0; $sb = 0.0
for ($y = 0; $y -lt $Size; $y++) {
  $o = $y * $stride
  for ($x = 0; $x -lt $Size; $x++) {
    $b = $buf[$o]; $gg = $buf[$o + 1]; $r = $buf[$o + 2]; $o += 3
    $lum[$y * $Size + $x] = (0.299 * $r + 0.587 * $gg + 0.114 * $b) / 255.0
    $sr += $r; $sg += $gg; $sb += $b
  }
}
$out = New-Object byte[] ($stride * $Size)
$m = $Size - 1
for ($y = 0; $y -lt $Size; $y++) {
  $yu = (($y - 1) -band $m) * $Size; $yd = (($y + 1) -band $m) * $Size; $yc = $y * $Size
  $o = $y * $stride
  for ($x = 0; $x -lt $Size; $x++) {
    $xl = ($x - 1) -band $m; $xr = ($x + 1) -band $m
    $dx = ($lum[$yc + $xr] - $lum[$yc + $xl]) * $Bump
    $dy = ($lum[$yd + $x] - $lum[$yu + $x]) * $Bump
    $len = [math]::Sqrt($dx * $dx + $dy * $dy + 1.0)
    $out[$o] = [byte](255.0 * (1.0 / $len * 0.5 + 0.5))            # blue: out of the wall
    $out[$o + 1] = [byte](255.0 * ($dy / $len * 0.5 + 0.5))        # green: up (OpenGL convention)
    $out[$o + 2] = [byte](255.0 * (-$dx / $len * 0.5 + 0.5))       # red
    $o += 3
  }
}
$nb = New-Object System.Drawing.Bitmap $Size, $Size, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$nd = $nb.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
[Runtime.InteropServices.Marshal]::Copy($out, 0, $nd.Scan0, $out.Length)
$nb.UnlockBits($nd)
$nb.Save((Join-Path $dir "nrm.jpg"), $enc, $ep)
$nb.Dispose(); $bmp.Dispose()
$n = $Size * $Size
"made assets\tex\$Id (col.jpg, nrm.jpg); average colour #{0:x2}{1:x2}{2:x2}" -f [int]($sr / $n), [int]($sg / $n), [int]($sb / $n)
