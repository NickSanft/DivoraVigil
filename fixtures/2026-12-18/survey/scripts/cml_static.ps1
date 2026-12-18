$ErrorActionPreference = 'Continue'
$d = 'C:\Users\USER\AppData\Local\Temp\claude\s\SESSION-ID\scratchpad\survey'
$out = Join-Path $d 'cpu-memory-live.txt'
function Sec($t) { "`n==================== $t ====================" | Out-File $out -Append -Encoding utf8 }
function W($o) { $o | Out-String -Width 300 | Out-File $out -Append -Encoding utf8 }

"cpu-memory-live survey  started $(Get-Date -Format o)  user=$env:USERNAME  elevated=$(([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))" | Out-File $out -Encoding utf8

Sec 'Win32_Processor (Get-CimInstance)'
try { W (Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object Name, Manufacturer, NumberOfCores, NumberOfEnabledCore, NumberOfLogicalProcessors, MaxClockSpeed, CurrentClockSpeed, ExtClock, LoadPercentage, L2CacheSize, L3CacheSize, VirtualizationFirmwareEnabled, ThreadCount, Status, ProcessorId, Revision, SocketDesignation | Format-List) } catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Registry HKLM CentralProcessor\0 (~MHz = nominal)'
try { W (Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -ErrorAction Stop | Select-Object ProcessorNameString, '~MHz', Identifier, VendorIdentifier, 'Update Revision', 'Previous Update Revision' | Format-List)
  $ur = (Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0').'Update Revision'
  if ($ur) { W ("Microcode Update Revision (hex bytes): " + (($ur | ForEach-Object { $_.ToString('X2') }) -join ' ')) }
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Win32_OperatingSystem uptime + memory'
try { $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
  W ($os | Select-Object Caption, Version, BuildNumber, LastBootUpTime, LocalDateTime, @{n='UptimeDays';e={[math]::Round(((Get-Date)-$_.LastBootUpTime).TotalDays,2)}}, @{n='TotalVisibleMemGB';e={[math]::Round($_.TotalVisibleMemorySize/1MB,2)}}, @{n='FreePhysMemGB';e={[math]::Round($_.FreePhysicalMemory/1MB,2)}}, @{n='TotalVirtualMemGB';e={[math]::Round($_.TotalVirtualMemorySize/1MB,2)}}, @{n='FreeVirtualMemGB';e={[math]::Round($_.FreeVirtualMemory/1MB,2)}}, @{n='SizeStoredInPagingFilesGB';e={[math]::Round($_.SizeStoredInPagingFiles/1MB,2)}}, @{n='FreeSpaceInPagingFilesGB';e={[math]::Round($_.FreeSpaceInPagingFiles/1MB,2)}}, NumberOfProcesses | Format-List)
} catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Win32_ComputerSystem'
try { W (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop | Select-Object Manufacturer, Model, SystemType, NumberOfProcessors, NumberOfLogicalProcessors, @{n='TotalPhysicalMemoryGB';e={[math]::Round($_.TotalPhysicalMemory/1GB,2)}}, AutomaticManagedPagefile, HypervisorPresent | Format-List) } catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Win32_PageFileUsage / Win32_PageFileSetting'
try { W (Get-CimInstance Win32_PageFileUsage -ErrorAction Stop | Select-Object Name, AllocatedBaseSize, CurrentUsage, PeakUsage, TempPageFile | Format-Table -AutoSize) } catch { W "ERROR PageFileUsage: $($_.Exception.Message)" }
try { W (Get-CimInstance Win32_PageFileSetting -ErrorAction Stop | Select-Object Name, InitialSize, MaximumSize | Format-Table -AutoSize) } catch { W "ERROR PageFileSetting: $($_.Exception.Message)" }

Sec 'Win32_PhysicalMemory (RAM modules)'
try { $pm = Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop
  W ($pm | Select-Object BankLabel, DeviceLocator, @{n='GB';e={[math]::Round($_.Capacity/1GB,1)}}, Speed, ConfiguredClockSpeed, ConfiguredVoltage, MinVoltage, MaxVoltage, Manufacturer, PartNumber, SerialNumber, FormFactor, SMBIOSMemoryType, DataWidth, TotalWidth, Rank, InterleavePosition | Format-Table -AutoSize)
  W ("Module count: " + @($pm).Count + "; total GB: " + [math]::Round((($pm | Measure-Object Capacity -Sum).Sum)/1GB,1))
} catch { W "ERROR: $($_.Exception.Message)" }
Sec 'Win32_PhysicalMemoryArray (slots)'
try { W (Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction Stop | Select-Object MemoryDevices, @{n='MaxCapacityGB';e={[math]::Round($_.MaxCapacityEx/1MB,0)}}, MemoryErrorCorrection | Format-List) } catch { W "ERROR: $($_.Exception.Message)" }

Sec 'powercfg /getactivescheme'
W (powercfg /getactivescheme 2>&1)
Sec 'powercfg /list'
W (powercfg /list 2>&1)
Sec 'powercfg /q SCHEME_CURRENT SUB_PROCESSOR (read-only query, incl. hidden aliases where shown)'
W (powercfg /q SCHEME_CURRENT SUB_PROCESSOR 2>&1)
Sec 'powercfg /qh SCHEME_CURRENT SUB_PROCESSOR (hidden settings incl. core parking)'
W (powercfg /qh SCHEME_CURRENT SUB_PROCESSOR 2>&1)
Sec 'powercfg /q SCHEME_CURRENT SUB_SLEEP + SUB_PCIEXPRESS + SUB_DISK (context)'
W (powercfg /q SCHEME_CURRENT SUB_PCIEXPRESS 2>&1)
W (powercfg /q SCHEME_CURRENT SUB_DISK 2>&1)
Sec 'powercfg /availablesleepstates'
W (powercfg /availablesleepstates 2>&1)
Sec 'Power overlay (PowerSchemePersonality / ActiveOverlay) registry read'
try { W (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes' -ErrorAction Stop | Select-Object ActivePowerScheme, ActiveOverlayAcPowerScheme, ActiveOverlayDcPowerScheme | Format-List) } catch { W "ERROR: $($_.Exception.Message)" }
try { W (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power' -ErrorAction Stop | Select-Object HibernateEnabled, HibernateEnabledDefault, CsEnabled, PlatformAoAcOverride | Format-List) } catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Thermal: MSAcpi_ThermalZoneTemperature (root\wmi)'
try { W (Get-CimInstance -Namespace root\wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction Stop | Select-Object InstanceName, CurrentTemperature, @{n='C';e={[math]::Round($_.CurrentTemperature/10-273.15,1)}}, CriticalTripPoint, PassiveTripPoint, Active | Format-Table -AutoSize) } catch { W "ERROR (CIM): $($_.Exception.GetType().FullName): $($_.Exception.Message)" }
try { W (Get-WmiObject -Namespace root\wmi -Class MSAcpi_ThermalZoneTemperature -ErrorAction Stop | Select-Object InstanceName, CurrentTemperature | Format-Table -AutoSize) } catch { W "ERROR (WMI): $($_.Exception.GetType().FullName): $($_.Exception.Message)" }
Sec 'Thermal: Get-Counter Thermal Zone Information'
try { W ((Get-Counter '\Thermal Zone Information(*)\Temperature','\Thermal Zone Information(*)\High Precision Temperature','\Thermal Zone Information(*)\% Passive Limit','\Thermal Zone Information(*)\Throttle Reasons' -ErrorAction Stop).CounterSamples | Select-Object Path, CookedValue, @{n='C(from K)';e={[math]::Round($_.CookedValue-273.15,1)}} | Format-Table -AutoSize) } catch { W "ERROR: $($_.Exception.Message)" }
try { W ((Get-Counter -ListSet 'Thermal Zone Information' -ErrorAction Stop).PathsWithInstances) } catch { W "ListSet ERROR: $($_.Exception.Message)" }
Sec 'Thermal: Win32_TemperatureProbe (cimv2)'
try { $tp = Get-CimInstance Win32_TemperatureProbe -ErrorAction Stop; W ("count=" + @($tp).Count); W ($tp | Select-Object Name, CurrentReading, Status | Format-Table -AutoSize) } catch { W "ERROR: $($_.Exception.Message)" }
Sec 'Win32_PerfFormattedData_Counters_ThermalZoneInformation'
try { W (Get-CimInstance Win32_PerfFormattedData_Counters_ThermalZoneInformation -ErrorAction Stop | Select-Object Name, Temperature, HighPrecisionTemperature, PercentPassiveLimit, ThrottleReasons | Format-Table -AutoSize) } catch { W "ERROR: $($_.Exception.Message)" }

Sec 'Win32_PerfFormattedData_Counters_ProcessorInformation (per-core snapshot)'
try { W (Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -ErrorAction Stop | Select-Object Name, PercentProcessorTime, PercentProcessorPerformance, PercentofMaximumFrequency, ProcessorFrequency, PercentPerformanceLimit, ParkingStatus, PercentIdleTime, PercentC1Time, PercentC2Time, PercentC3Time | Format-Table -AutoSize) } catch { W "ERROR: $($_.Exception.Message)" }

"`nstatic section done $(Get-Date -Format o)" | Out-File $out -Append -Encoding utf8
