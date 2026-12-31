# CPU-Optimizer core. Works with Windows PowerShell 5.1 and later.
# Only documented Windows power-plan settings are used: no voltage, multiplier
# or power-limit changes, and no drivers.
Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'

if (-not ('CpuOptimizer.Power' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace CpuOptimizer {
    public static class Power {
        static Guid Sub = new Guid("54533251-82be-4824-96c1-47b60b740d00"); // processor power management
        [DllImport("powrprof.dll")] static extern uint PowerGetActiveScheme(IntPtr root, out IntPtr scheme);
        [DllImport("powrprof.dll")] static extern uint PowerSetActiveScheme(IntPtr root, ref Guid scheme);
        [DllImport("powrprof.dll")] static extern uint PowerReadACValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, out uint value);
        [DllImport("powrprof.dll")] static extern uint PowerReadDCValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, out uint value);
        [DllImport("powrprof.dll")] static extern uint PowerWriteACValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, uint value);
        [DllImport("powrprof.dll")] static extern uint PowerWriteDCValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, uint value);
        [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr mem);

        static void Check(uint rc) { if (rc != 0) throw new Win32Exception((int)rc); }

        public static Guid GetActive() {
            IntPtr p; Check(PowerGetActiveScheme(IntPtr.Zero, out p));
            try { return (Guid)Marshal.PtrToStructure(p, typeof(Guid)); } finally { LocalFree(p); }
        }
        public static void SetActive(Guid scheme) { Check(PowerSetActiveScheme(IntPtr.Zero, ref scheme)); }

        // Returns -1 when this version of Windows does not have the setting.
        public static long Read(Guid scheme, Guid setting, bool ac) {
            uint v;
            uint rc = ac ? PowerReadACValueIndex(IntPtr.Zero, ref scheme, ref Sub, ref setting, out v)
                         : PowerReadDCValueIndex(IntPtr.Zero, ref scheme, ref Sub, ref setting, out v);
            if (rc == 2) return -1;
            Check(rc); return v;
        }
        public static void Write(Guid scheme, Guid setting, bool ac, uint value) {
            Check(ac ? PowerWriteACValueIndex(IntPtr.Zero, ref scheme, ref Sub, ref setting, value)
                     : PowerWriteDCValueIndex(IntPtr.Zero, ref scheme, ref Sub, ref setting, value));
        }
    }
}
'@
}

# The "1" settings cover the second core type (P-cores) on hybrid Intel CPUs.
$script:Settings = [ordered]@{
    MaxState  = [guid]'bc5038f7-23e0-4960-96da-33abaf5935ec'
    MaxState1 = [guid]'bc5038f7-23e0-4960-96da-33abaf5935ed'
    MinState  = [guid]'893dee8e-2bef-41e0-89c6-b55d0929964c'
    MinState1 = [guid]'893dee8e-2bef-41e0-89c6-b55d0929964d'
    BoostMode = [guid]'be337238-0d82-4146-a960-4f3749d470c7'
    MaxFreq   = [guid]'75b0ae3f-bce0-45a7-8c89-c9611c25e100'   # MHz, 0 = no limit
    MaxFreq1  = [guid]'75b0ae3f-bce0-45a7-8c89-c9611c25e101'
}
$script:DefaultBackup = Join-Path $env:LOCALAPPDATA 'CPU-Optimizer\backup.json'

function Get-CpuSettings {
    param([guid]$Scheme = [CpuOptimizer.Power]::GetActive())
    $result = [ordered]@{}
    foreach ($name in $script:Settings.Keys) {
        $result[$name] = [pscustomobject]@{
            AC = [CpuOptimizer.Power]::Read($Scheme, $script:Settings[$name], $true)
            DC = [CpuOptimizer.Power]::Read($Scheme, $script:Settings[$name], $false)
        }
    }
    [pscustomobject]$result
}

# Frequency limit for the 150% mode, in MHz.
function Get-CpuLimitMHz { [int]([math]::Round((Get-CpuInfo).BaseMHz / 100) * 150) }

# Which mode the settings amount to on the current power source: 99, 150, 180 or Custom.
function Get-CpuMode {
    param(
        [guid]$Scheme = [CpuOptimizer.Power]::GetActive(),
        [ValidateSet('AC', 'DC')][string]$Source = $(if (Test-OnBattery) { 'DC' } else { 'AC' })
    )
    $s = Get-CpuSettings -Scheme $Scheme
    $max = @($s.MaxState.$Source, $s.MaxState1.$Source | Where-Object { $_ -ge 0 })
    if (@($max | Where-Object { $_ -ne 99 }).Count -eq 0) { return '99' }
    if (@($max | Where-Object { $_ -ne 100 }).Count -eq 0 -and $s.BoostMode.$Source -ne 0) {
        $freq = @($s.MaxFreq.$Source, $s.MaxFreq1.$Source | Where-Object { $_ -ge 0 })
        if (@($freq | Where-Object { $_ -ne 0 }).Count -eq 0) { return '180' }
        $limit = Get-CpuLimitMHz
        if (@($freq | Where-Object { $_ -ne $limit }).Count -eq 0) { return '150' }
    }
    'Custom'
}

function Test-OnBattery {
    Add-Type -AssemblyName System.Windows.Forms
    "$([System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus)" -eq 'Offline'
}

function Set-CpuValue {
    param([guid]$Scheme, [string]$Name, [bool]$AC, [long]$Value)
    $id = $script:Settings[$Name]
    $current = [CpuOptimizer.Power]::Read($Scheme, $id, $AC)
    if ($current -lt 0 -or $current -eq $Value) { return }
    [CpuOptimizer.Power]::Write($Scheme, $id, $AC, [uint32]$Value)
    if ([CpuOptimizer.Power]::Read($Scheme, $id, $AC) -ne $Value) {
        throw "Windows did not keep the new value for $Name. A group policy may be controlling it."
    }
}

function Read-CpuBackup {
    param([string]$Path)
    $all = @{}
    if (Test-Path -LiteralPath $Path) {
        $json = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
        foreach ($p in $json.PSObject.Properties) { $all[$p.Name] = $p.Value }
    }
    $all
}

function Update-ActiveScheme {
    param([guid]$Scheme)
    # Windows only picks up changed values when the active plan is set again.
    if ($Scheme -eq [CpuOptimizer.Power]::GetActive()) { [CpuOptimizer.Power]::SetActive($Scheme) }
}

function Set-CpuMode {
    param(
        [Parameter(Mandatory)][ValidateSet('99', '150', '180')][string]$Mode,
        [guid]$Scheme = [CpuOptimizer.Power]::GetActive(),
        [string]$BackupPath = $script:DefaultBackup,
        [switch]$Force
    )
    if ($Mode -ne '99' -and -not $Force) {
        $safety = Get-CpuSafety
        if ($safety.Level -eq 'Blocked') { throw $safety.Message }
    }

    if ($Mode -eq '150' -and [CpuOptimizer.Power]::Read($Scheme, $script:Settings.MaxFreq, $true) -lt 0) {
        throw 'This version of Windows has no frequency limit setting, so 150% mode is not available.'
    }

    # Save the original values once per power plan, before the first change.
    $backup = Read-CpuBackup $BackupPath
    if (-not $backup.ContainsKey("$Scheme")) {
        $backup["$Scheme"] = Get-CpuSettings -Scheme $Scheme
        New-Item -ItemType Directory -Force (Split-Path $BackupPath) | Out-Null
        $backup | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $BackupPath -Encoding UTF8
    } elseif (-not $backup["$Scheme"].PSObject.Properties['MaxFreq']) {
        # Backup from a version without 150% mode, which never changed these two.
        $now = Get-CpuSettings -Scheme $Scheme
        foreach ($name in 'MaxFreq', 'MaxFreq1') {
            $backup["$Scheme"] | Add-Member -NotePropertyName $name -NotePropertyValue $now.$name
        }
        $backup | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $BackupPath -Encoding UTF8
    }

    $max = if ($Mode -eq '99') { 99 } else { 100 }
    foreach ($ac in $true, $false) {
        # Set the limit before allowing turbo, so a failure here never leaves turbo unlimited.
        if ($Mode -ne '99') {
            $limit = if ($Mode -eq '150') { Get-CpuLimitMHz } else { 0 }
            Set-CpuValue $Scheme 'MaxFreq' $ac $limit
            Set-CpuValue $Scheme 'MaxFreq1' $ac $limit
        }
        foreach ($name in 'MinState', 'MinState1') {
            # A minimum above the maximum would contradict it.
            if ([CpuOptimizer.Power]::Read($Scheme, $script:Settings[$name], $ac) -gt $max) {
                Set-CpuValue $Scheme $name $ac $max
            }
        }
        Set-CpuValue $Scheme 'MaxState' $ac $max
        Set-CpuValue $Scheme 'MaxState1' $ac $max
        if ($Mode -ne '99' -and [CpuOptimizer.Power]::Read($Scheme, $script:Settings.BoostMode, $ac) -eq 0) {
            Set-CpuValue $Scheme 'BoostMode' $ac 2   # Aggressive, the usual Windows default
        }
    }
    Update-ActiveScheme $Scheme
}

function Restore-CpuSettings {
    param(
        [guid]$Scheme = [CpuOptimizer.Power]::GetActive(),
        [string]$BackupPath = $script:DefaultBackup
    )
    $backup = Read-CpuBackup $BackupPath
    if (-not $backup.ContainsKey("$Scheme")) {
        throw 'There is nothing to restore: CPU-Optimizer has not changed the current power plan.'
    }
    $saved = $backup["$Scheme"]
    foreach ($name in $script:Settings.Keys) {
        if (-not $saved.PSObject.Properties[$name]) { continue }
        if ($saved.$name.AC -ge 0) { Set-CpuValue $Scheme $name $true  $saved.$name.AC }
        if ($saved.$name.DC -ge 0) { Set-CpuValue $Scheme $name $false $saved.$name.DC }
    }
    Update-ActiveScheme $Scheme
}

function Get-CpuInfo {
    $reg = Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0'
    $microcode = 0
    $prop = $reg.PSObject.Properties['Update Revision']
    if ($prop -and $prop.Value -is [byte[]]) {
        $b = $prop.Value
        # 4 bytes hold the revision. With 8 bytes it is normally in the upper half.
        if ($b.Length -ge 8) { $microcode = [BitConverter]::ToUInt32($b, 4) }
        if ($microcode -eq 0 -and $b.Length -ge 4) { $microcode = [BitConverter]::ToUInt32($b, 0) }
    }
    $model = if ($reg.Identifier -match 'Family (\d+) Model (\d+)') { "$($Matches[1])/$($Matches[2])" } else { '' }
    [pscustomobject]@{
        Name      = $reg.ProcessorNameString.Trim()
        BaseMHz   = [int]$reg.'~MHz'
        Model     = $model
        Microcode = [long]$microcode
    }
}

# Desktop 13th/14th gen Intel Core CPUs can be damaged by a voltage fault that
# Intel fixed in microcode 0x12B, so turbo is held back on older microcode.
function Get-CpuSafety {
    param($Cpu = (Get-CpuInfo))
    $affected = $Cpu.Name -match 'i[579]-1[34]\d{3}(K|KF|KS|F|T)?(\s|$)'
    if (-not $affected) {
        return [pscustomobject]@{ Level = 'OK'; Message = 'No known turbo problem for this CPU model.' }
    }
    $hex = '0x{0:X}' -f $Cpu.Microcode
    if ($Cpu.Model -ne '6/183' -or $Cpu.Microcode -eq 0) {
        return [pscustomobject]@{ Level = 'Warning'; Message = "13th/14th gen Intel desktop CPU: could not confirm that microcode $hex has Intel's voltage fix. Make sure your BIOS is up to date." }
    }
    if ($Cpu.Microcode -lt 0x12B) {
        return [pscustomobject]@{ Level = 'Blocked'; Message = "Turbo is not considered safe here: microcode $hex is older than 0x12B, which has Intel's fix for 13th/14th gen voltage damage. Update your motherboard BIOS first." }
    }
    [pscustomobject]@{ Level = 'OK'; Message = "Microcode $hex includes Intel's 13th/14th gen voltage fix (0x12B or newer). It cannot undo damage that already happened." }
}

# Speed of the fastest core right now, as a percentage of base clock.
function Get-CpuPerformance {
    $rows = Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Property Name, PercentProcessorPerformance
    [int]($rows | Where-Object { $_.Name -notlike '*_Total' } | Measure-Object PercentProcessorPerformance -Maximum).Maximum
}

Export-ModuleMember -Function Get-CpuSettings, Get-CpuMode, Set-CpuMode, Restore-CpuSettings, Get-CpuInfo, Get-CpuSafety, Get-CpuPerformance
