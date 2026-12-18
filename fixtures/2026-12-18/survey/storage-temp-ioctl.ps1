# Read-only probe: can disk temperature / NVMe SMART be read without admin via IOCTL_STORAGE_QUERY_PROPERTY?
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class StorProbe {
  [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)]
  public static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr sa, uint disp, uint flags, IntPtr tmpl);
  [DllImport("kernel32.dll", SetLastError=true)]
  public static extern bool DeviceIoControl(SafeFileHandle h, uint code, byte[] inBuf, int inSize, byte[] outBuf, int outSize, out int ret, IntPtr ov);
  const uint IOCTL_STORAGE_QUERY_PROPERTY = 0x2D1400;
  // StorageDeviceTemperatureProperty = 52 (56 = StorageDeviceManagementStatus) ; PropertyStandardQuery = 0
  public static string Temp(int disk, uint access) {
    using (var h = CreateFile(@"\\.\PhysicalDrive" + disk, access, 3, IntPtr.Zero, 3, 0, IntPtr.Zero)) {
      if (h.IsInvalid) return "CreateFile failed err=" + Marshal.GetLastWin32Error();
      byte[] q = new byte[12]; BitConverter.GetBytes(52).CopyTo(q,0); BitConverter.GetBytes(0).CopyTo(q,4);
      byte[] o = new byte[1024]; int ret;
      if (!DeviceIoControl(h, IOCTL_STORAGE_QUERY_PROPERTY, q, q.Length, o, o.Length, out ret, IntPtr.Zero)) return "IOCTL failed err=" + Marshal.GetLastWin32Error();
      // STORAGE_TEMPERATURE_DATA_DESCRIPTOR: Version(4) Size(4) CriticalTemperature(short) WarningTemperature(short) InfoCount(ushort) Reserved0[2] Reserved1[2]x? then STORAGE_TEMPERATURE_INFO[]
      short crit = BitConverter.ToInt16(o,8); short warn = BitConverter.ToInt16(o,10); ushort cnt = BitConverter.ToUInt16(o,12);
      string s = "ret=" + ret + " Critical=" + crit + "C Warning=" + warn + "C InfoCount=" + cnt;
      int off = 24; // header is 24 bytes (Version,Size,Crit,Warn,InfoCount,Reserved0[2],Reserved1[2] ULONG)
      for (int i=0;i<cnt && off+16<=ret;i++) {
        ushort idx = BitConverter.ToUInt16(o,off); short t = BitConverter.ToInt16(o,off+2); short over = BitConverter.ToInt16(o,off+4); short under = BitConverter.ToInt16(o,off+6);
        s += " | Sensor" + idx + " Temp=" + t + "C OverThr=" + over + " UnderThr=" + under;
        off += 16;
      }
      s += " RAW=" + BitConverter.ToString(o,0,ret); return s;
    }
  }
}
"@
foreach ($d in 0,1) {
  "PhysicalDrive$d access=0        : " + [StorProbe]::Temp($d, 0)
  "PhysicalDrive$d access=GENERIC_READ : " + [StorProbe]::Temp($d, [uint32]2147483648)
}


