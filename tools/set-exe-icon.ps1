param([Parameter(Mandatory)][string]$Exe, [Parameter(Mandatory)][string]$Ico)
# Replaces the icon inside a Windows .exe using the Win32 resource API (no rcedit needed).
# Writes the images of the .ico over the exe's RT_ICON entries and its GODOT_ICON group.
$ErrorActionPreference = "Stop"
Add-Type @"
using System;
using System.IO;
using System.Runtime.InteropServices;
public static class ExeIcon2 {
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr BeginUpdateResource(string file, bool deleteExisting);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool UpdateResource(IntPtr h, IntPtr type, IntPtr name, ushort lang, byte[] data, uint size);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool UpdateResource(IntPtr h, IntPtr type, string name, ushort lang, byte[] data, uint size);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool EndUpdateResource(IntPtr h, bool discard);

    public static int Set(string exe, string icoPath) {
        byte[] ico = File.ReadAllBytes(icoPath);
        int n = BitConverter.ToUInt16(ico, 4);
        IntPtr h = BeginUpdateResource(exe, false);
        if (h == IntPtr.Zero) throw new Exception("can't open exe: " + Marshal.GetLastWin32Error());
        var grp = new MemoryStream();
        var gw = new BinaryWriter(grp);
        gw.Write((ushort)0); gw.Write((ushort)1); gw.Write((ushort)n);
        for (int i = 0; i < n; i++) {
            int e = 6 + 16 * i;
            uint len = BitConverter.ToUInt32(ico, e + 8);
            uint off = BitConverter.ToUInt32(ico, e + 12);
            byte[] img = new byte[len];
            Array.Copy(ico, off, img, 0, len);
            int id = 1 + i;   // replaces Godot's own images in place
            foreach (ushort lang in new ushort[] { 0, 1033 })
                if (!UpdateResource(h, (IntPtr)3, (IntPtr)id, lang, img, len)) throw new Exception("RT_ICON failed");
            gw.Write(ico, e, 8);
            gw.Write(len); gw.Write((ushort)id);
        }
        byte[] gd = grp.ToArray();
        foreach (ushort lang in new ushort[] { 0, 1033 })
            if (!UpdateResource(h, (IntPtr)14, "GODOT_ICON", lang, gd, (uint)gd.Length)) throw new Exception("RT_GROUP_ICON failed");
        if (!EndUpdateResource(h, false)) throw new Exception("writing resources failed: " + Marshal.GetLastWin32Error());
        return n;
    }
}
"@
$n = [ExeIcon2]::Set((Resolve-Path $Exe).Path, (Resolve-Path $Ico).Path)
"icon set on $Exe ($n images)"
