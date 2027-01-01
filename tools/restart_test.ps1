# restart_test.ps1 : "Restart now" in the whole game, twice side by side: closing as usual, and closing that hangs (see restart_test.gd).
# Good = exactly two starts each, by two different processes, with the same arguments, and nothing left running.
param([Parameter(Mandatory=$true)][string]$Godot,[Parameter(Mandatory=$true)][string]$Game,[Parameter(Mandatory=$true)][string]$Work)
$bad=0; $run=@()
foreach($n in 'usual','stuck'){
  $ad="$Work\restart_$n"; New-Item -ItemType Directory -Force $ad | Out-Null; Get-ChildItem $ad -Recurse -Filter restart_test.txt | ForEach-Object { [IO.File]::Delete($_.FullName) }
  $env:APPDATA=$ad; $more=if($n -eq 'stuck'){' -- --stuck'}else{''}
  $p=Start-Process $Godot "--headless --audio-driver Dummy --path `"$Game`" res://tools/restart_test.tscn$more" -PassThru -WindowStyle Hidden -RedirectStandardOutput "$ad\out.txt" -RedirectStandardError "$ad\err.txt"; $null=$p.Handle; $run+=,@($n,$p,$ad) }
foreach($x in $run){ if(-not $x[1].WaitForExit(120000)){ "$($x[0]): never closed"; $bad++; $x[1].Kill() } }
Start-Sleep 15
foreach($x in $run){ $m=Get-ChildItem $x[2] -Recurse -Filter restart_test.txt | Select-Object -First 1; $l=@(if($m){ [IO.File]::ReadAllLines($m.FullName) | Where-Object { $_ } })
  $ids=@($l | ForEach-Object { $_.Split(' ')[1] } | Select-Object -Unique); $args2=@($l | ForEach-Object { ($_ -split ' args ')[1] } | Select-Object -Unique)
  $ok=$l.Count -eq 2 -and $ids.Count -eq 2 -and $args2.Count -eq 1; if(-not $ok){ $bad++ }; "$($x[0]): $(if($ok){'PASS'}else{'FAIL'}) starts $($l.Count), processes $($ids.Count)" }
$left=@(Get-CimInstance Win32_Process -Filter "Name like 'Godot%'" | Where-Object { $_.CommandLine -match 'restart_test\.tscn' }).Count; if($left){ $bad++ }; "left running $left"
"TEST restart $(if($bad){"FAIL ($bad)"}else{'PASS'})"; exit $bad