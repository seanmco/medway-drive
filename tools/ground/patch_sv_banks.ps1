# Sets the terrain heights in sv_banks_nodes.csv (x, z, metres) in one height tile of the game. Safe to run twice.
#   powershell -File tools\ground\patch_sv_banks.ps1 -File <project>\data\terrain\h_-2_0.bin
param([Parameter(Mandatory=$true)][string]$File)
$inv=[Globalization.CultureInfo]::InvariantCulture
$f=[IO.File]::OpenRead($File); $g=New-Object IO.Compression.GZipStream $f,([IO.Compression.CompressionMode]::Decompress); $ms=New-Object IO.MemoryStream; $g.CopyTo($ms); $g.Close(); $f.Close(); $B=$ms.ToArray()
if($B.Length -ne 201*201*2){ throw "not a 201 x 201 height tile" }
$n=0
foreach($q in Import-Csv "$PSScriptRoot\sv_banks_nodes.csv"){
  $k=2*(([int]$q.z/5)*201+([int]$q.x+2000)/5); $h=[int16][math]::Round([double]::Parse($q.h,$inv)*10)
  if([BitConverter]::ToInt16($B,$k) -ne $h){ $bb=[BitConverter]::GetBytes($h); $B[$k]=$bb[0]; $B[$k+1]=$bb[1]; $n++ }
}
$o=[IO.File]::Create($File); $g=New-Object IO.Compression.GZipStream $o,([IO.Compression.CompressionMode]::Compress); $g.Write($B,0,$B.Length); $g.Close(); $o.Close()
"$n heights changed"