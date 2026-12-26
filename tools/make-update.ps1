param(
  [Parameter(Mandatory = $true)][string]$Version,   # e.g. 1.0.1
  [string]$Repo = "",                               # GitHub "owner/name": sets both addresses below for GitHub Releases
  [string]$BaseUrl = "",                            # where the .pck will be downloadable from, without the file name
  [string]$Notes = ""
)
# Builds a release: sets the version, exports build\MedwayDrive.exe (for new players) and
# build\update\MedwayDrive-<version>.pck + latest.json (for the in-game updater).
# With -Repo, the game checks https://github.com/<owner>/<name>/releases/latest/download/latest.json,
# so every release must carry latest.json and the .pck (see RELEASING.md), tagged v<version>.
$ErrorActionPreference = "Stop"
if ($Version -notmatch '^\d+(\.\d+){1,3}$') { throw "Version must look like 1.0.1" }
if ($Repo) {
  if ($Repo -notmatch '^[\w.-]+/[\w.-]+$') { throw "Repo must look like owner/name" }
  $BaseUrl = "https://github.com/$Repo/releases/download/v$Version"
  $cfgPath = Join-Path (Split-Path $PSScriptRoot -Parent) "update.cfg"
  $cfg = [IO.File]::ReadAllText($cfgPath, [Text.Encoding]::UTF8)
  $cfg = [regex]::Replace($cfg, '(?m)^url=.*$', "url=`"https://github.com/$Repo/releases/latest/download/latest.json`"")
  [IO.File]::WriteAllText($cfgPath, $cfg, (New-Object Text.UTF8Encoding $false))
}
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$godot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe"
if (-not (Test-Path $godot)) { $godot = $godot.Replace($env:LOCALAPPDATA, "$HOME\AppData\Local") }
if (-not (Test-Path $godot)) { throw "Godot 4.8 not found at $godot" }
$utf8 = New-Object Text.UTF8Encoding $false

# the data made in advance (data\terrain\b_*.bin) must belong to these scripts and this map: an exported game cannot tell
if (-not (Test-Path "$root\data\terrain\b_*.bin")) { throw "No baked tile data: run tools/ld_bake.gd -- bake first" }
$check = @(& $godot --headless --path . --script res://tools/ld_bake.gd -- check)
$checkExit = $LASTEXITCODE
$check | Where-Object { $_ -like "BAKE check*" }
if ($checkExit -ne 0 -or -not ($check -like "BAKE check*")) { throw "The baked tile data is old or could not be checked: run tools/ld_bake.gd -- bake, then try again" }

function Set-Text($file, $pattern, $value) {
  $p = Join-Path $root $file
  $t = [IO.File]::ReadAllText($p, [Text.Encoding]::UTF8)
  $t = [regex]::Replace($t, $pattern, $value)
  [IO.File]::WriteAllText($p, $t, $utf8)
}
Set-Text "project.godot" 'config/version="[^"]*"' "config/version=`"$Version`""
$windowsVersion = (($Version.Split('.') + @('0','0','0'))[0..3] -join '.')
Set-Text "export_presets.cfg" 'application/(file|product)_version="[^"]*"' "application/`$1_version=`"$windowsVersion`""

if (Test-Path "build\update") {
  Rename-Item -LiteralPath "build\update" -NewName ("previous-" + [guid]::NewGuid().ToString("N"))
}
New-Item -ItemType Directory -Force "build\update" | Out-Null
& $godot --headless --path . --import | Out-Null
& $godot --headless --path . --export-release "Windows Desktop" "$root\build\MedwayDrive.exe" | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Windows export failed" }
& "$PSScriptRoot\set-exe-icon.ps1" -Exe "$root\build\MedwayDrive.exe" -Ico "$root\icon\icon.ico"
$pck = "build\update\MedwayDrive-$Version.pck"
& $godot --headless --path . --export-pack "Windows Desktop" "$root\$pck" | Out-Null
if (-not (Test-Path $pck)) { throw "export failed" }

$url = if ($BaseUrl) { "$($BaseUrl.TrimEnd('/'))/MedwayDrive-$Version.pck" } else { "MedwayDrive-$Version.pck" }
$manifest = [ordered]@{
  version = $Version
  pck     = $url
  sha256  = (Get-FileHash $pck -Algorithm SHA256).Hash.ToLower()
  size    = (Get-Item $pck).Length
  notes   = $Notes
}
[IO.File]::WriteAllText("$root\build\update\latest.json", ($manifest | ConvertTo-Json), $utf8)
Copy-Item "build\MedwayDrive.exe" "build\update\MedwayDrive.exe" -Force
"Built version $Version. Upload everything in build\update to a release tagged v${Version}:"
Get-ChildItem "build\update" | ForEach-Object { "  {0}  ({1:N1} MB)" -f $_.Name, ($_.Length / 1MB) }
if (-not $BaseUrl) { "Note: no -Repo given, so the game won't find this update online." }
