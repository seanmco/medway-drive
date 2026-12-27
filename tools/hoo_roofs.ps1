# Reads from the LIDAR surface model (cached by build-tiles.ps1, 2.5 m cells) which way the roofs of the Hoo house types lie:
# on which side of the middle a pair has its front gable, and for a block of 16 x 12 m which end is the plain house.
#   1. godot --headless --path . --script res://tools/sv_hoo_bake.gd -- --ask > ask.txt
#   2. hoo_roofs.ps1 -Ask ask.txt -Lidar <folder of dsm_*.tif> -Out tools\hoo_roofs.gd      3. the bake once more
param([string]$Ask,[string]$Lidar,[string]$Out,[string]$Truth)
$ErrorActionPreference='Stop'
$cs=@"
public static class Roofs {
 static float[] v; static int w,h; static double e0,n0,res;
 public static void Load(string p){ var m=typeof(Lidar).GetMethod("ReadTiff",System.Reflection.BindingFlags.NonPublic|System.Reflection.BindingFlags.Static); var ra=(Lidar.Raster)m.Invoke(null,new object[]{System.IO.File.ReadAllBytes(p)}); v=ra.v;w=ra.w;h=ra.h;e0=ra.e0;n0=ra.n0;res=ra.res; }
 public static void En(double x,double z,out double e,out double n){ Lidar.ToBng(51.39-z/110540.0,0.53+x/(111320.0*Math.Cos(51.39*Math.PI/180)),out e,out n); }
 // height of the model over the ground at u across, q behind the front; type 0 = plain gabled pair, 1 = gable right of the middle, -1 = left
 public static double Model(int type,double u,double q,double W,double D,double uh,double Wh){
  double x=u-uh; double best=0;
  if(Math.Abs(u)<W/2&&q>=0&&q<D) best=2.8;                       // additions: one storey
  double y0=type==0?0:0.95, y1=type==0?8.1:8.55;
  if(Math.Abs(x)<Wh/2&&q>=y0&&q<=y1){ double mid=(y0+y1)/2; best=Math.Max(best,4.95+2.65*(1-Math.Abs(q-mid)/(mid-y0))); }
  if(type!=0){ double g=2.2*type; if(Math.Abs(x-g)<2.25&&q>=0&&q<3.6) best=Math.Max(best,4.95+1.7*(1-Math.Abs(x-g)/2.25)); }
  return best; }
 // least squares of the cells round the house against ground + model, both averaged over a cell; the picture may lie sx, sz off
 public static double Fit(int type,double fx,double fz,double nx,double nz,double W,double D,double uh,double Wh,double sx,double sz){
  double tx=nz,tz=-nx, cx=fx-nx*D/2+sx, cz=fz-nz*D/2+sz, e,n; En(cx,cz,out e,out n);
  int X0=(int)Math.Floor((e-e0)/res), Y0=(int)Math.Floor((n0-n)/res), R=(int)Math.Ceiling((Math.Max(W,D)/2+2.5)/res);
  double sm=0,sh=0,smm=0,smh=0,shh=0; int k=0;
  for(int Y=Y0-R;Y<=Y0+R;Y++) for(int X=X0-R;X<=X0+R;X++){
   double dx=e0+(X+0.5)*res-e, dn=n0-(Y+0.5)*res-n; double m=0; bool near=false;
   for(int a=0;a<4;a++) for(int b=0;b<4;b++){ double px=dx+((a+0.5)/4-0.5)*res, pz=-(dn+((b+0.5)/4-0.5)*res);
     double u=px*tx+pz*tz, q=D/2-(px*nx+pz*nz); if(Math.Abs(u)<W/2+0.8&&q>-0.8&&q<D+0.8) near=true; m+=Model(type,u,q,W,D,uh,Wh)/16; }
   if(!near) continue; double hh=v[Y*w+X]; sm+=m;sh+=hh;smm+=m*m;smh+=m*hh;shh+=hh*hh;k++; }
  double vm=smm-sm*sm/k, vh=shh-sh*sh/k, c=smh-sm*sh/k; return c<=0?0:c*c/(vm*vh); }
}
"@
Add-Type -TypeDefinition ([IO.File]::ReadAllText("$PSScriptRoot\lidar.cs")+"`n"+$cs)
$rows=[IO.File]::ReadAllLines($Ask) | ?{$_ -match '^ASK;'} | %{ $c=$_.Split(';'); [pscustomobject]@{key=$c[1];type=$c[2];fx=[double]$c[3];fz=[double]$c[4];nx=[double]$c[5];nz=[double]$c[6];w=[double]$c[7];d=[double]$c[8]} }
$e=0.0;$n=0.0;[Roofs]::En($rows[0].fx,$rows[0].fz,[ref]$e,[ref]$n)
[Roofs]::Load((Join-Path $Lidar ("dsm_{0}_{1}.tif" -f ([math]::Floor($e/4000)*4000),([math]::Floor($n/4000)*4000))))
# how far the picture lies off the map here: the best for all plain pairs together
$plain=@($rows | ?{$_.type -eq 'a' -and $_.d -lt 8.6 -and $_.w -lt 14}); $best=-1;$sx=0;$sz=0
for($x=-3.0;$x -le 3;$x+=0.5){ for($z=-3.0;$z -le 3;$z+=0.5){ $t=0.0; foreach($q in $plain){ $t+=[Roofs]::Fit(0,$q.fx,$q.fz,$q.nx,$q.nz,$q.w,$q.d,0,$q.w,$x,$z) }; if($t -gt $best){$best=$t;$sx=$x;$sz=$z} } }
"picture off by $sx, $sz (mean fit $([math]::Round($best/$plain.Count,3)) over $($plain.Count) plain pairs)"
$o=@()
foreach($q in $rows){
 $c=@()
 if($q.type -eq '?'){ foreach($end in -1,1){ foreach($ty in 0,-1,1){ $wh=if($ty -eq 0){13.4}else{12.7}; $uh=($q.w-$wh)*0.5*(-$end); $c+=,@($ty,$end,$uh,$wh) } } }
 else { foreach($ty in 0,-1,1){ $c+=,@($ty,1,0.0,$q.w) } }
 $res=foreach($k in $c){ $f=0.0; foreach($ax in -1.0,-0.5,0.0,0.5,1.0){ foreach($az in -1.0,-0.5,0.0,0.5,1.0){ $f=[math]::Max($f,[Roofs]::Fit($k[0],$q.fx,$q.fz,$q.nx,$q.nz,$q.w,$q.d,$k[2],$k[3],($sx+$ax),($sz+$az))) } }; [pscustomobject]@{t=$k[0];end=$k[1];f=$f} }
 $res=$res | sort f -Descending
 "{0} {1} {2:F1}x{3:F1}  {4}" -f $q.key,$q.type,$q.w,$q.d,(($res | %{ "{0}{1}:{2:F3}" -f @{'0'='A';'-1'='BL';'1'='BR'}["$($_.t)"],$(if($q.type -eq '?'){"/$($_.end)"}),$_.f }) -join '  ')
 $g=$res[0]; if($q.type -eq 'b'){ $g=($res | ?{$_.t -ne 0})[0] }
 if($q.type -ne 'a'){ $o+="	`"$($q.key)`": [`"$(if($g.t -eq 0){'a'}else{'b'})`", $(if($g.t -eq -1){1}else{0}), $($g.end)]," }
}
[IO.File]::WriteAllText($Out,"extends RefCounted`n## Written by tools/hoo_roofs.ps1 from the LIDAR surface model (Environment Agency, Open Government Licence).`n## outline -> [type, 1 = front gable left of the middle, which end of a grown-together block is an addition's (1 right, -1 left)]`nconst ROOFS := {`n"+(($o|select -Unique) -join "`n")+"`n}`n")