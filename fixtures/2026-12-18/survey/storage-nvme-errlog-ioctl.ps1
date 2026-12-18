Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class NvmeErr {
  [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)]
  public static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr sa, uint disp, uint flags, IntPtr tmpl);
  [DllImport("kernel32.dll", SetLastError=true)]
  public static extern bool DeviceIoControl(SafeFileHandle h, uint code, byte[] inBuf, int inSize, byte[] outBuf, int outSize, out int ret, IntPtr ov);
  public static string Log(int disk, int entries) {
    using (var h = CreateFile(@"\\.\PhysicalDrive" + disk, 0, 3, IntPtr.Zero, 3, 0, IntPtr.Zero)) {
      if (h.IsInvalid) return "CreateFile failed err=" + Marshal.GetLastWin32Error();
      int dataLen = 64 * entries; byte[] buf = new byte[8 + 40 + dataLen];
      BitConverter.GetBytes(50).CopyTo(buf, 0); BitConverter.GetBytes(0).CopyTo(buf, 4);
      BitConverter.GetBytes(3).CopyTo(buf, 8); BitConverter.GetBytes(2).CopyTo(buf, 12);
      BitConverter.GetBytes(1).CopyTo(buf, 16); BitConverter.GetBytes(0).CopyTo(buf, 20);
      BitConverter.GetBytes(40).CopyTo(buf, 24); BitConverter.GetBytes(dataLen).CopyTo(buf, 28);
      int ret;
      if (!DeviceIoControl(h, 0x2D1400, buf, buf.Length, buf, buf.Length, out ret, IntPtr.Zero)) return "IOCTL failed err=" + Marshal.GetLastWin32Error();
      int d = 8 + BitConverter.ToInt32(buf, 24);
      var sb = new System.Text.StringBuilder("ret=" + ret + "\n");
      for (int i = 0; i < entries; i++) {
        int o = d + i * 64;
        ulong cnt = BitConverter.ToUInt64(buf, o);
        if (cnt == 0) continue;
        ushort sqid = BitConverter.ToUInt16(buf, o + 8); ushort cid = BitConverter.ToUInt16(buf, o + 10);
        ushort st = BitConverter.ToUInt16(buf, o + 12); ushort pel = BitConverter.ToUInt16(buf, o + 14);
        ulong lba = BitConverter.ToUInt64(buf, o + 16); uint ns = BitConverter.ToUInt32(buf, o + 24);
        int sc = (st >> 1) & 0xFF; int sct = (st >> 9) & 0x7;
        sb.Append("ErrCount=" + cnt + " SQID=" + sqid + " CID=0x" + cid.ToString("X4") + " SCT=" + sct + " SC=0x" + sc.ToString("X2") + " ParamErrLoc=0x" + pel.ToString("X4") + " LBA=" + lba + " NSID=" + ns + "\n");
      }
      return sb.ToString();
    }
  }
}
"@
[NvmeErr]::Log(1, 16)
