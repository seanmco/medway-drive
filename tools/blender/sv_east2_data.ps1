# joins lettering, outlines and SKIP points into scripts/lm_sv_roch_east2.gd
$m=(Resolve-Path "$PSScriptRoot\..\..").Path; $u=New-Object Text.UTF8Encoding $false
$j=[IO.File]::ReadAllText("$m\tools\blender\sv_east2.json")|ConvertFrom-Json
$rings=@{}; $first=@{}
foreach($l in [IO.File]::ReadAllLines("$m\tools\blender\sv_e2_rings.py")){ if($l -match '^\s+(\d+): \[(.*)\],'){ $n=$Matches[1]; $nums=[regex]::Matches($Matches[2],'-?\d+\.\d')|%{$_.Value}; $rings[$n]=$nums } }
# #300 is drawn with a straight yard side, so it is solid along the same line
$rings['300']=@('-1595.6','404.7','-1604.1','391.6','-1588.0','379.8','-1577.4','392.6')
# the pub door of #132 stands on the cut-off corner
$rings['132']=@('-1588.1','416.5','-1591.37','411.55','-1590.97','409.44','-1568.1','393.5','-1565.4','397.9','-1566.7','398.7','-1576.8','405.2','-1574.7','407.8')
$rings['chalet']=@('-1652.18','291.87','-1649.60','296.95','-1656.82','300.63','-1659.40','295.55')
# railings are solid up to 1.2 m: thin strips either side of the gate by Eastgate House, and before the villa #129
function Get-Strip([double]$a,[double]$b,[double]$c,[double]$d){ $l=[math]::Sqrt(($c-$a)*($c-$a)+($d-$b)*($d-$b)); $nx=-($d-$b)/$l*0.05; $nz=($c-$a)/$l*0.05; $i=[Globalization.CultureInfo]::InvariantCulture; @(($a+$nx),($b+$nz),($c+$nx),($d+$nz),($c-$nx),($d-$nz),($a-$nx),($b-$nz)) | %{ $_.ToString('0.00',$i) } }
$rings['rail 1']=Get-Strip -1652.33 317.66 -1649.82 321.25; $rings['rail 2']=Get-Strip -1647.86 324.05 -1645.4 327.6; $rings['rail 3']=Get-Strip -1586.6 438.8 -1579.3 447.0
# group -> number, bottom, top
$g=[ordered]@{
 wall=@(,@(99,4.5,17)); crow=@(@(102,5.5,12),@(86,5.5,12),@(104,5.5,17.5),@(105,5.5,16)); green=@(@(115,5.2,15.5),@(114,5,15.8),@(117,5,13.5),@(95,5,13.5),@(113,5,16),@(112,5,16));
 gables=@(@(94,4.5,14.5),@(118,4.5,15.5)); stock=@(@(119,4.3,15),@(120,4.3,15),@(121,4.3,15),@(122,4.2,14.5)); bishop=@(@(123,4.1,13.5),@(125,4,15),@(124,3.9,15));
 boar=@(@(106,4.8,16),@(93,4.8,16),@(286,4.6,16.8),@(288,4.6,13.5)); garden=@(@(299,4.4,15.6),@(298,4.4,15),@(297,4.3,11),@(296,4.3,11),@('rail 1',5.2,6.92),@('rail 2',5.2,6.85)); yellow=@(@(295,4.2,15.5),@(294,3.6,15.5),@(293,3.8,13));
 lion=@(@(290,3.9,14.6),@(291,3.8,14.6),@(292,3.6,12)); almon=@(@(300,3.3,13.4),@(132,3.2,11.2),@(279,3.2,11.2)); range=@(@(137,3.8,12.4),@(135,3.7,11.6),@(134,3.6,12.2),@(133,1.0,15.6));
 villa=@(@(130,3.7,10.4),@(129,3.8,12.4),@(128,3.8,10.9),@('rail 3',4.2,5.85)); post=@(@(280,3.2,14.3),@(281,3.2,14),@(282,3.6,11.4)); corner=@(@(283,3.6,11.3),@(284,3.6,14.5),@(285,3.6,14.5));
 star=@(@(127,3.9,15),@(154,3.9,15),@(153,4,15.2),@(152,4.2,15.5)); office=@(,@(513,4.6,22.6)); across=@(@(147,4.6,15),@(148,4.2,15),@(149,4,15),@(150,3.8,15)); chalet=@(,@('chalet',5.4,12.6)) }
$R="";$skip=@()
foreach($k in $g.Keys){ $R+="`t`"$k`": [`n"; foreach($b in $g[$k]){ $n="$($b[0])"; $v=$rings[$n]; $R+="`t`t[`"#$n`", $([double]$b[1]), $([double]$b[2]), "+($v -join ', ')+"],`n"; $s="`tVector2($($v[0]), $($v[1])),"; if($n -match '^\d+$' -and $skip -notcontains $s){$skip+=$s} }; $R+="`t],`n" }
$R=$R.TrimEnd("`n")
# Eastgate Court runs through under #121: its outline without the way, and the storeys over it (the way: "way" in sv_east2.log)
$R=[regex]::Replace($R,'\["#121", [^\]]*\],',"[`"#121`", 4.3, 15, -1633.99, 361.73, -1642.44, 367.16, -1642.0, 367.8, -1646.2, 370.3, -1644.2, 373.4, -1639.4, 370.3, -1631.7, 365.3, -1633.6, 362.3],`n`t`t[`"#121 over Eastgate Court`", 8.08, 15, -1635.1, 360.0, -1643.5, 365.5, -1642.44, 367.16, -1633.99, 361.73],")
$o="const DATA := {`n"
foreach($k in $g.Keys){ $d=$j.$k
 $o+="`t`"$k`": {`"origin`": Vector2($($d.origin[0]), $($d.origin[1])), `"signs`": [`n"
 foreach($s in $d.signs){ $o+="`t`t[`"$($s[0].Replace("`n",'\n'))`", $($s[1]), $($s[2]), $($s[3]), $($s[4]), $($s[5]), $($s[6]), `"$($s[7])`", $($s[8])],`n" }
 $o+="`t], `"lamps`": [" + (($d.lamps | %{ "[" + ($_ -join ', ') + "]" }) -join ', ') + "]},`n" }
$o+="}"
$t=[IO.File]::ReadAllText("$PSScriptRoot\lm_sv_roch_east2.src.txt").Replace("#SKIP",($skip -join "`n")).Replace("#RINGS",$R).Replace("#DATA",$o)
[IO.File]::WriteAllText("$m\scripts\lm_sv_roch_east2.gd",$t.Replace("`r`n","`n"),$u); "skip $($skip.Count)"