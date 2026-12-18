# Read-only probe: NVMe SMART/Health log page (0x02) via IOCTL_STORAGE_QUERY_PROPERTY StorageDeviceProtocolSpecificProperty, CreateFile access=0 (non-admin)
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class NvmeProbe {
  [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)]
  public static extern SafeFileHandle CreateFile(string name, uint access, uint share, IntPtr sa, uint disp, uint flags, IntPtr tmpl);
  [DllImport("kernel32.dll", SetLastError=true)]
  public static extern bool DeviceIoControl(SafeFileHandle h, uint code, byte[] inBuf, int inSize, byte[] outBuf, int outSize, out int ret, IntPtr ov);
  const uint IOCTL_STORAGE_QUERY_PROPERTY = 0x2D1400;
  static ulong U64(byte[] b, int off) { return BitConverter.ToUInt64(b, off); }
  public static string Health(int disk) {
    using (var h = CreateFile(@"\\.\PhysicalDrive" + disk, 0, 3, IntPtr.Zero, 3, 0, IntPtr.Zero)) {
      if (h.IsInvalid) return "CreateFile failed err=" + Marshal.GetLastWin32Error();
      int dataLen = 512; int hdr = 8; int psd = 40;
      byte[] buf = new byte[hdr + psd + dataLen];
      BitConverter.GetBytes(50).CopyTo(buf, 0);   // StorageDeviceProtocolSpecificProperty
      BitConverter.GetBytes(0).CopyTo(buf, 4);    // PropertyStandardQuery
      BitConverter.GetBytes(3).CopyTo(buf, 8);    // ProtocolTypeNvme
      BitConverter.GetBytes(2).CopyTo(buf, 12);   // NVMeDataTypeLogPage
      BitConverter.GetBytes(2).CopyTo(buf, 16);   // NVME_LOG_PAGE_HEALTH_INFO
      BitConverter.GetBytes(0).CopyTo(buf, 20);   // SubValue
      BitConverter.GetBytes(psd).CopyTo(buf, 24); // ProtocolDataOffset
      BitConverter.GetBytes(dataLen).CopyTo(buf, 28); // ProtocolDataLength
      int ret;
      if (!DeviceIoControl(h, IOCTL_STORAGE_QUERY_PROPERTY, buf, buf.Length, buf, buf.Length, out ret, IntPtr.Zero)) return "IOCTL failed err=" + Marshal.GetLastWin32Error();
      int d = 8 + BitConverter.ToInt32(buf, 8 + 16); // descriptor header(8) + ProtocolDataOffset
      byte[] b = new byte[dataLen]; Array.Copy(buf, d, b, 0, dataLen);
      int tempK = BitConverter.ToUInt16(b, 1);
      ulong duw = U64(b,48), dur = U64(b,32);
      return "ret=" + ret +
        " CriticalWarning=0x" + b[0].ToString("X2") +
        " CompositeTempC=" + (tempK - 273) +
        " AvailableSpare%=" + b[3] + " SpareThreshold%=" + b[4] +
        " PercentageUsed=" + b[5] +
        " DataUnitsRead=" + dur + " (~" + Math.Round(dur*512000.0/1e12,2) + " TB)" +
        " DataUnitsWritten=" + duw + " (~" + Math.Round(duw*512000.0/1e12,2) + " TB)" +
        " PowerCycles=" + U64(b,112) +
        " PowerOnHours=" + U64(b,128) +
        " UnsafeShutdowns=" + U64(b,144) +
        " MediaErrors=" + U64(b,160) +
        " ErrorLogEntries=" + U64(b,176) +
        " WarnTempTimeMin=" + BitConverter.ToUInt32(b,192) +
        " CritTempTimeMin=" + BitConverter.ToUInt32(b,196) +
        " Sensor1C=" + (BitConverter.ToUInt16(b,200) > 0 ? (BitConverter.ToUInt16(b,200)-273).ToString() : "n/a") +
        " Sensor2C=" + (BitConverter.ToUInt16(b,202) > 0 ? (BitConverter.ToUInt16(b,202)-273).ToString() : "n/a") +
        " TMT1Transitions=" + BitConverter.ToUInt32(b,216) + " TMT2Transitions=" + BitConverter.ToUInt32(b,220) +
        " TMT1TimeSec=" + BitConverter.ToUInt32(b,224) + " TMT2TimeSec=" + BitConverter.ToUInt32(b,228);
    }
  }
}
"@
"PhysicalDrive1 (NVMe FireCuda 520): " + [NvmeProbe]::Health(1)
