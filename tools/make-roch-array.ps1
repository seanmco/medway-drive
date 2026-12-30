# Makes assets\tex\roch_array\col.jpg and nrm.jpg: the photos of the Rochester and Chatham High Street models (and four drawn
# patterns: cut blocks, setts, hung tiles, herringbone) as the 20 squares of one picture, 4 across and 5 down, which Godot
# imports as a texture array, so that every wall of a building is one draw call. Each photo's colour is divided by its average
# (in linear light) and halved: the shader doubles it and multiplies by the wall's own average colour.
# Prints the photos' averages in linear light: AVG in scripts\roch_look.gd. The order is LAYERS there.
$ErrorActionPreference = "Stop"
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Drawing2D; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public class RochArray {
 const int S=1024; public Bitmap C=new Bitmap(S*4,S*5,PixelFormat.Format24bppRgb), N=new Bitmap(S*4,S*5,PixelFormat.Format24bppRgb);
 static double L(double s){ return s<=0.04045? s/12.92 : Math.Pow((s+0.055)/1.055,2.4); }
 static double U(double x){ return x<=0.0031308? x*12.92 : 1.055*Math.Pow(x,1/2.4)-0.055; }
 static byte[] Get(string f){ using(var b0=new Bitmap(f)) using(var b=new Bitmap(S,S,PixelFormat.Format24bppRgb)){ using(var g=Graphics.FromImage(b)){ g.InterpolationMode=InterpolationMode.HighQualityBicubic; g.PixelOffsetMode=PixelOffsetMode.HighQuality; var ia=new ImageAttributes(); ia.SetWrapMode(WrapMode.TileFlipXY); g.DrawImage(b0,new Rectangle(0,0,S,S),0,0,b0.Width,b0.Height,GraphicsUnit.Pixel,ia); }
  var d=b.LockBits(new Rectangle(0,0,S,S),ImageLockMode.ReadOnly,PixelFormat.Format24bppRgb); var q=new byte[S*S*3]; for(int y=0;y<S;y++) Marshal.Copy(new IntPtr(d.Scan0.ToInt64()+(long)y*d.Stride),q,y*S*3,S*3); b.UnlockBits(d); return q; } }
 static void Put(Bitmap b,int k,byte[] q){ var d=b.LockBits(new Rectangle(k%4*S,k/4*S,S,S),ImageLockMode.WriteOnly,PixelFormat.Format24bppRgb); for(int y=0;y<S;y++) Marshal.Copy(q,y*S*3,new IntPtr(d.Scan0.ToInt64()+(long)y*d.Stride),S*3); b.UnlockBits(d); }
 public string Photo(int k,string col,string nrm){ var q=Get(col); var m=new double[3]; for(int i=0;i<q.Length;i++) m[i%3]+=L(q[i]/255.0)/(S*(double)S);
  for(int i=0;i<q.Length;i++) q[i]=(byte)Math.Round(255*U(Math.Min(1,L(q[i]/255.0)/m[i%3]*0.5))); Put(C,k,q); Put(N,k,Get(nrm)); return string.Format(System.Globalization.CultureInfo.InvariantCulture,"{0:0.0000}, {1:0.0000}, {2:0.0000}",m[2],m[1],m[0]); }
 static double H(int x,int y){ double v=Math.Sin(x*41.3+y*289.1)*4375.85; return v-Math.Floor(v); }
 static double Sm(double a,double b,double x){ x=Math.Max(0,Math.Min(1,(x-a)/(b-a))); return x*x*(3-2*x); }
 // kind 0: blocks in half bond, 1: hung tiles, 2: herringbone; n cells each way, joint width as a part of a cell across and up
 public void Drawn(int k,int kind,int n,double ju,double jv,double vary,double dark){ var h=new double[S*S]; var t=new double[S*S]; double sum=0;
  for(int y=0;y<S;y++)for(int x=0;x<S;x++){ double qx=(x+0.5)*n/S, qy=(y+0.5)*n/S; int cy=(int)qy; double e,tone;
   if(kind==2){ int cx=(int)qx; double fx=qx-cx, fy=qy-cy; int m=((cx-cy)%4+4)%4, ix=cx, iy=cy; double ex,ey;
     if(m==0){ex=fx;ey=Math.Min(fy,1-fy);} else if(m==1){ix--;ex=1-fx;ey=Math.Min(fy,1-fy);} else if(m==2){ex=1-fy;ey=Math.Min(fx,1-fx);iy--;ix+=0;} else {ex=fy;ey=Math.Min(fx,1-fx);}
     e=Sm(ju*0.4,ju*1.2,Math.Min(ex,ey)); tone=1+(H((ix+n)%n,(iy+n)%n)-0.5)*vary; }
   else { qx+=0.5*(cy%2); int cx=((int)Math.Floor(qx))%n; double fx=qx-Math.Floor(qx), fy=qy-cy; e=Math.Min(Sm(ju*0.4,ju*1.2,Math.Min(fx,1-fx)),kind==1?1:Sm(jv*0.4,jv*1.2,Math.Min(fy,1-fy))); tone=1+(H(cx,cy)-0.5)*vary; if(kind==1) tone*=1-0.6*(1-Sm(0,0.35,fy)); }
   int i=y*S+x; h[i]=kind==1? e*0.6+0.4*(1-(qy-cy)) : e; t[i]=dark+(tone-dark)*e; sum+=t[i]/(S*(double)S); }
  var c=new byte[S*S*3]; var nq=new byte[S*S*3];
  for(int y=0;y<S;y++)for(int x=0;x<S;x++){ int i=y*S+x; byte v=(byte)Math.Round(255*U(Math.Min(1,t[i]/sum*0.5))); c[i*3]=c[i*3+1]=c[i*3+2]=v;
   double dx=(h[y*S+(x+1)%S]-h[y*S+(x+S-1)%S])*1.5, dy=(h[((y+1)%S)*S+x]-h[((y+S-1)%S)*S+x])*1.5, l=Math.Sqrt(dx*dx+dy*dy+1); nq[i*3+2]=(byte)(127.5-dx/l*127.5); nq[i*3+1]=(byte)(127.5+dy/l*127.5); nq[i*3]=(byte)(127.5+127.5/l); }
  Put(C,k,c); Put(N,k,nq); }
 public void Save(string dir){ ImageCodecInfo e=null; foreach(var c in ImageCodecInfo.GetImageEncoders()) if(c.MimeType=="image/jpeg") e=c; var p=new EncoderParameters(1); p.Param[0]=new EncoderParameter(System.Drawing.Imaging.Encoder.Quality,92L); C.Save(dir+"\\col.jpg",e,p); N.Save(dir+"\\nrm.jpg",e,p); } }
"@
$root = Split-Path $PSScriptRoot -Parent; $out = "$root\assets\tex\roch_array"; New-Item -ItemType Directory -Force $out | Out-Null
$a = New-Object RochArray; $k = 0
foreach ($id in "Bricks097_soft", "stock_brick_gemini_soft", "brick_bridge_gemini_soft", "Plaster001", "weatherboard_gemini", "clay_roof_tiles_02", "roof_slates_02", "slate_gemini",
  "castle_wall_slates", "large_sandstone_blocks_01", "flint_gemini", "Concrete048", "PavingStones099", "yellow_brick", "grass_bank_gemini") {
  "`t`"$($id -replace '_soft$','')`": [$k, " + $a.Photo($k, "$root\assets\tex\$id\col.jpg", "$root\assets\tex\$($id -replace '_soft$','')\nrm.jpg") + "],"; $k++ }
$a.Drawn(15, 0, 16, 0.02, 0.025, 0.3, 0.5)      # cut blocks, slabs, glazed tiles, painted brick: thin joints
$a.Drawn(16, 0, 16, 0.09, 0.09, 0.56, 0.28)     # setts
$a.Drawn(17, 1, 16, 0.03, 0.0, 0.6, 0.4)        # hung tiles
$a.Drawn(18, 2, 16, 0.075, 0.075, 0.5, 0.4)     # herringbone
$a.Drawn(19, 0, 4, 0.001, 0.001, 0.0, 1.0)      # plain
$a.Save($out)