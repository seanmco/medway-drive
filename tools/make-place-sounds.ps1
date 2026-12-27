# Makes the sounds of places (tools/place_sounds.cs) into assets/audio/pl_*.ogg. Needs ffmpeg on PATH.
# Run: powershell -File tools\make-place-sounds.ps1 -Work <an empty folder for the .wav files> [-Only bed_reeds,owl]
# Then: Godot --headless --path . --import
# Writes <Work>\made.tsv (numbers of every sound as made) and <Work>\checked.tsv (the same, read back from the .ogg).
param([Parameter(Mandatory = $true)][string]$Work, [string]$Only = '')
$ErrorActionPreference = 'Stop'
$proj = Split-Path -Parent $PSScriptRoot
$out = Join-Path $proj 'assets\audio'
$kn = Join-Path $proj 'third_party\sfx'
foreach ($d in 'src', 'wav', 'back') { New-Item -ItemType Directory -Force (Join-Path $Work $d) | Out-Null }
# the Kenney CC0 recordings some sounds are layered from, as raw 32 kHz mono
$cs = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'place_sounds.cs'))
$want = 'creak1 creak2 creak3 doorOpen_1 doorClose_1 doorClose_2 doorClose_3 doorClose_4 metalLatch metalClick knifeSlice knifeSlice2 impactSoft_heavy_000 impactSoft_heavy_001 impactSoft_heavy_002 impactSoft_heavy_003 impactSoft_medium_000 impactSoft_medium_001 impactMetal_heavy_000 impactMetal_heavy_001 impactMetal_medium_000 impactMetal_medium_001 impactMetal_medium_002 impactMetal_light_000 impactMetal_light_001 impactMetal_light_002 impactPlate_heavy_000 impactPlate_heavy_001 impactPlate_heavy_002 impactPlate_medium_000 impactPlate_medium_001 impactPlate_medium_002 impactPlate_light_000 impactPlate_light_001 impactPlate_light_002 impactPlate_light_003 impactWood_heavy_000 impactWood_heavy_001 impactPunch_medium_000 impactPunch_medium_001 impactPunch_medium_002 impactPunch_medium_003'.Split(' ')
foreach ($i in 0..4) { $want += "impactWood_medium_00$i", "impactPlank_medium_00$i", "footstep_grass_00$i", "footstep_concrete_00$i", "footstep0$i" }
$have = @{}
Get-ChildItem $kn -Recurse -Filter *.ogg | ForEach-Object { $have[$_.BaseName] = $_.FullName }
foreach ($n in $want) {
	$to = Join-Path $Work "src\$n.f32"
	if (-not (Test-Path $to)) { & ffmpeg -y -loglevel error -i $have[$n] -ac 1 -ar 32000 -f f32le $to; if ($LASTEXITCODE) { throw "ffmpeg: $n" } }
}
Add-Type -TypeDefinition $cs -ReferencedAssemblies System.Core
$rows = [PlaceSounds]::Run((Join-Path $Work 'src'), (Join-Path $Work 'wav'), $Only)
[IO.File]::WriteAllText((Join-Path $Work 'made.tsv'), $rows)
$loops = @()
foreach ($r in ($rows.Trim() -split "`n" | Select-Object -Skip 1)) {
	$c = $r -split "`t"
	if ($c[2] -eq '1') { $loops += $c[0] }
	$ogg = Join-Path $out ($c[0] + '.ogg')
	& ffmpeg -y -loglevel error -i (Join-Path $Work "wav\$($c[0]).wav") -map_metadata -1 -fflags +bitexact -flags:a +bitexact -c:a libvorbis -q:a 3 $ogg
	if ($LASTEXITCODE) { throw "ffmpeg: $($c[0])" }
	& ffmpeg -y -loglevel error -i $ogg -f f32le (Join-Path $Work "back\$($c[0]).f32")
}
[IO.File]::WriteAllText((Join-Path $Work 'checked.tsv'), [PlaceSounds]::Check((Join-Path $Work 'back'), [string[]]$loops))
$all = Get-ChildItem $out -Filter pl_*.ogg | Measure-Object Length -Sum
"$($all.Count) files, $([Math]::Round($all.Sum / 1MB, 2)) MB"
