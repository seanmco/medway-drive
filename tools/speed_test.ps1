# The speed test, a few rounds, and what got slower (docs\PLAN_FULL.md, phase 2 point 6). About 12 minutes a round and version.
#   powershell -File tools\speed_test.ps1 -Out new.tsv                          measure this copy
#   powershell -File tools\speed_test.ps1 -Out new.tsv -Base old.tsv            and compare with a table saved before
#   powershell -File tools\speed_test.ps1 -Out new.tsv -Old C:\path\old         and measure another copy in turn with it (best: same hour,
#                                                                               same warm computer); its table goes beside -Out as *_old.tsv
#   powershell -File tools\speed_test.ps1 -Compare new.tsv -Base old.tsv        only compare two tables
# -Gpu 1 takes the laptop's small Intel graphics (stands in for a weak PC; use with -A '--q=0'). -A passes more to
# speed_test.gd: '--places=gfc,hoo', '--q=2', '--hours=14', '--drives', '--people'. Nothing else should run meanwhile.
param([string]$Out='',[string]$Base='',[string]$Old='',[string]$Compare='',[int]$Rounds=2,[string]$A='',[int]$Gpu=0,[string]$Game='',
 [double]$Slower=0.08,[double]$LeastMs=0.4,[string]$Work="$env:TEMP\medway_speed",[double]$Minutes=25)
$ErrorActionPreference='Stop'; $inv=[Globalization.CultureInfo]::InvariantCulture; $enc=New-Object Text.UTF8Encoding $false
if(-not $Game){$Game=Split-Path $PSScriptRoot -Parent}
$cols='median','worst1','card','draws','shadow_draws','tris_k','shadow_tris_k'
function Get-Middle($v){ $a=@($v|Sort-Object); $n=$a.Count; if($n%2){$a[($n-1)/2]}else{($a[$n/2-1]+$a[$n/2])/2} }
function Read-Table($f){ $t=[ordered]@{}; foreach($l in [IO.File]::ReadAllLines($f)){ $c=$l -split "`t"; if($c.Count -lt 10 -or $c[0] -eq 'place'){continue}; $t["$($c[0])|$($c[1])|$($c[2])"]=@($c[3..9]|ForEach-Object{[double]::Parse($_,$inv)}) }; $t }
function Start-One($folder,$tag){
 $exe=@(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine*\Godot_v4*_console.exe" -ErrorAction SilentlyContinue)[0].FullName
 $null=New-Item -ItemType Directory -Force "$Work\$tag"; $was=$env:APPDATA; $env:APPDATA="$Work\$tag"      # own settings: the standard ones
 try{ $q=Start-Process $exe -ArgumentList "--position -4000,100 --resolution 1920x1080 --max-fps 1000 --gpu-index $Gpu --audio-driver Dummy --path `"$folder`" --script `"$PSScriptRoot\speed_test.gd`" -- $A" -PassThru -WindowStyle Hidden -RedirectStandardOutput "$Work\$tag.txt" -RedirectStandardError "$Work\$tag.err.txt"
 }finally{$env:APPDATA=$was}
 $null=$q.Handle
 if(-not $q.WaitForExit([int]($Minutes*60000))){ foreach($k in @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($q.Id)")){Stop-Process -Id $k.ProcessId -Force}; try{Stop-Process -Id $q.Id -Force}catch{}; Write-Warning "$tag was stopped after $Minutes minutes" }
 $l=@([IO.File]::ReadAllLines("$Work\$tag.txt")|Where-Object{$_ -like "SPEED`t*"}); if(-not ([IO.File]::ReadAllText("$Work\$tag.txt")).Contains('SPEED END')){Write-Warning "$tag did not finish: see $Work\$tag.txt"}
 ,$l }
function Save-Table($lines,$f){ $g=[ordered]@{}; foreach($l in $lines){ $c=$l -split "`t"; $k="$($c[1])`t$($c[2])`t$($c[3])"; if(-not $g.Contains($k)){$g[$k]=New-Object Collections.ArrayList}; $null=$g[$k].Add(@($c[5..11]|ForEach-Object{[double]::Parse($_,$inv)})) }
 $o=@("place`tquality`thour`t"+($cols -join "`t")+"`trounds"); foreach($k in $g.Keys){ $r=$g[$k]; $v=for($i=0;$i -lt 7;$i++){ (Get-Middle @($r|ForEach-Object{$_[$i]})).ToString($(if($i -lt 3){'0.000'}else{'0'}),$inv) }; $o+="$k`t"+($v -join "`t")+"`t$($r.Count)" }
 [IO.File]::WriteAllText($f,(($o -join "`n")+"`n"),$enc) }
if($Compare){ $new=$Compare }else{
 if(-not $Out){throw 'Give -Out <file> (or -Compare <file> -Base <file>).'}
 $new=[IO.Path]::GetFullPath($Out); $null=New-Item -ItemType Directory -Force $Work; $ln=@(); $lo=@()
 for($r=1;$r -le $Rounds;$r++){ # turn and turn about, the other way round every second time
  if($Old -and $r%2 -eq 0){$lo+=Start-One $Old "old$r"}
  $ln+=Start-One $Game "new$r"
  if($Old -and $r%2){$lo+=Start-One $Old "old$r"} }
 Save-Table $ln $new
 if($Old){ $of=$new -replace '\.[^.\\]*$',''; Save-Table $lo "${of}_old.tsv"; if(-not $Base){$Base="${of}_old.tsv"} }
 "Table: $new" }
if(-not $Base){return}
$n=Read-Table $new; $b=Read-Table $Base; $slow=@(); $fast=@(); $gone=@($b.Keys|Where-Object{-not $n.Contains($_)})
foreach($k in $n.Keys){ if(-not $b.Contains($k)){continue}; $x=$n[$k]; $y=$b[$k]
 # slower: the whole frame AND the graphics card's or the computer's share grew clearly, not one odd figure
 $d=$x[0]-$y[0]; $p=$d/$y[0]; $dc=$x[2]-$y[2]; $t='{0,-24} {1,-6} {2,5} h   {3,6:0.0} -> {4,5:0.0} ms ({5:+0;-0} %)   card {6:0.0} -> {7:0.0}   worst 1 % {8:0.0} -> {9:0.0}   draws {10:0} -> {11:0}' -f ($k -split '\|')[0],($k -split '\|')[1],($k -split '\|')[2],$y[0],$x[0],($p*100),$y[2],$x[2],$y[1],$x[1],($y[3]+$y[4]),($x[3]+$x[4])
 if($p -gt $Slower -and $d -gt $LeastMs){$slow+=$t}elseif($p -lt -$Slower -and $d -lt -$LeastMs){$fast+=$t} }
"`nSLOWER than $Base (over $($Slower*100) % and $LeastMs ms): $($slow.Count) of $($n.Count)"; $slow
"`nFASTER: $($fast.Count)"; $fast
if($gone.Count){"`nIn the saved table but not measured now: $($gone -join ', ')"}
if($slow.Count -or $gone.Count){"`nRESULT: FAIL"; exit 1}else{"`nRESULT: PASS, nothing got slower"}
