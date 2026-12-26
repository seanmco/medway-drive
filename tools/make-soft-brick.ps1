# Makes assets\tex\<Id>_soft\col.jpg from assets\tex\<Id>\col.jpg: the same brick photo with its pale mortar and dark
# joints pulled towards the average, and the average colour (in linear light) unchanged. Used by LmRochA.soft_brick().
# After the first import set mipmaps/generate=true and compress/mode=2 in the new col.jpg.import and import again.
param([string[]]$Ids = @("Bricks097", "stock_brick_gemini", "brick_bridge_gemini"), [double]$Light = 0.4, [double]$Dark = 0.62)
$ErrorActionPreference = "Stop"
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public class SoftBrickTool {
 static double L(double s){ return s<=0.04045? s/12.92 : Math.Pow((s+0.055)/1.055,2.4); }
 static double U(double x){ return x<=0.0031308? x*12.92 : 1.055*Math.Pow(x,1/2.4)-0.055; }
 public static void Run(string src,string dst,double up,double down){
  var b0=new Bitmap(src); int w=b0.Width,h=b0.Height; var b=new Bitmap(w,h,PixelFormat.Format24bppRgb);
  using(var g=Graphics.FromImage(b)) g.DrawImage(b0,0,0,w,h); b0.Dispose();
  var d=b.LockBits(new Rectangle(0,0,w,h),ImageLockMode.ReadWrite,PixelFormat.Format24bppRgb);
  var q=new byte[d.Stride*h]; Marshal.Copy(d.Scan0,q,0,q.Length);
  double[] m=new double[3], lm=new double[3], ln=new double[3]; double n=w*(double)h; var o=new double[w*h*3];
  for(int y=0;y<h;y++)for(int x=0;x<w;x++)for(int c=0;c<3;c++){ double v=q[y*d.Stride+x*3+c]/255.0; m[c]+=v/n; lm[c]+=L(v)/n; }
  double ml=0.114*m[0]+0.587*m[1]+0.299*m[2];
  for(int y=0;y<h;y++)for(int x=0;x<w;x++){ int i=y*d.Stride+x*3; double k=(0.114*q[i]+0.587*q[i+1]+0.299*q[i+2])/255.0>ml?up:down;
   for(int c=0;c<3;c++){ double v=m[c]+(q[i+c]/255.0-m[c])*k; o[(y*w+x)*3+c]=v; ln[c]+=L(v)/n; } }
  for(int y=0;y<h;y++)for(int x=0;x<w;x++)for(int c=0;c<3;c++)
   q[y*d.Stride+x*3+c]=(byte)Math.Max(0,Math.Min(255,Math.Round(255*U(Math.Min(1,L(o[(y*w+x)*3+c])*lm[c]/ln[c])))));
  Marshal.Copy(q,0,d.Scan0,q.Length); b.UnlockBits(d);
  ImageCodecInfo e=null; foreach(var c in ImageCodecInfo.GetImageEncoders()) if(c.MimeType=="image/jpeg") e=c;
  var p=new EncoderParameters(1); p.Param[0]=new EncoderParameter(System.Drawing.Imaging.Encoder.Quality,90L); b.Save(dst,e,p); b.Dispose(); } }
"@
$root = Split-Path $PSScriptRoot -Parent
foreach ($id in $Ids) {
  $out = "$root\assets\tex\$($id)_soft"
  New-Item -ItemType Directory -Force $out | Out-Null
  [SoftBrickTool]::Run("$root\assets\tex\$id\col.jpg", "$out\col.jpg", $Light, $Dark)
}