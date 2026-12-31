# Safe to run: changes are made on a temporary copy of the active power plan,
# which is never activated and is deleted at the end.
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\CpuOptimizer.psm1') -Force
$script:failed = 0
function Assert-Equal($Expected, $Actual, $What) {
    if ("$Expected" -eq "$Actual") { Write-Host "ok    $What" }
    else { $script:failed++; Write-Host "FAIL  $What (expected '$Expected', got '$Actual')" -ForegroundColor Red }
}
function New-Cpu($Name, $Model, $Microcode) { [pscustomobject]@{ Name = $Name; Model = $Model; Microcode = $Microcode } }

$i9 = '13th Gen Intel(R) Core(TM) i9-13900K'
Assert-Equal 'Blocked' (Get-CpuSafety (New-Cpu $i9 '6/183' 0x129)).Level 'old microcode blocks turbo'
Assert-Equal 'OK'      (Get-CpuSafety (New-Cpu $i9 '6/183' 0x12B)).Level 'fixed microcode allows turbo'
Assert-Equal 'Warning' (Get-CpuSafety (New-Cpu $i9 '6/183' 0)).Level 'unknown microcode warns'
Assert-Equal 'Blocked' (Get-CpuSafety (New-Cpu 'Intel(R) Core(TM) i7-14700KF' '6/183' 0x11D)).Level '14th gen is covered'
Assert-Equal 'OK'      (Get-CpuSafety (New-Cpu 'AMD Ryzen 7 7800X3D 8-Core Processor' '25/97' 0)).Level 'AMD is not affected'

$active = (powercfg /getactivescheme) -join ' '
$before = Get-CpuSettings | ConvertTo-Json -Compress
$copy = [guid]::NewGuid()
$backup = Join-Path $env:TEMP "cpu-optimizer-test-$copy\backup.json"
powercfg /duplicatescheme SCHEME_CURRENT $copy | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not create the temporary power plan.' }
try {
    # Start from settings that differ from both modes, and between AC and DC.
    powercfg /setacvalueindex $copy SUB_PROCESSOR PROCTHROTTLEMAX 80
    powercfg /setdcvalueindex $copy SUB_PROCESSOR PROCTHROTTLEMAX 70
    powercfg /setacvalueindex $copy SUB_PROCESSOR PROCTHROTTLEMIN 100
    powercfg /setacvalueindex $copy SUB_PROCESSOR PERFBOOSTMODE 0
    $original = Get-CpuSettings -Scheme $copy | ConvertTo-Json -Compress
    foreach ($src in 'AC', 'DC') { Assert-Equal 'Custom' (Get-CpuMode -Scheme $copy -Source $src) "other settings are reported as custom ($src)" }

    Set-CpuMode -Mode 99 -Scheme $copy -BackupPath $backup
    $s = Get-CpuSettings -Scheme $copy
    foreach ($src in 'AC', 'DC') { Assert-Equal '99' (Get-CpuMode -Scheme $copy -Source $src) "99 mode is applied ($src)" }
    Assert-Equal '99 99' "$($s.MaxState.AC) $($s.MaxState.DC)" '99 mode caps AC and battery'
    Assert-Equal '99' $s.MinState.AC 'minimum never exceeds maximum'

    # Make the backup look like one from the first version, which had no frequency values.
    $old = Get-Content $backup -Raw | ConvertFrom-Json
    foreach ($name in 'MaxFreq', 'MaxFreq1') { $old."$copy".PSObject.Properties.Remove($name) }
    $old | ConvertTo-Json -Depth 5 | Set-Content $backup -Encoding UTF8

    $limit = [int]([math]::Round((Get-CpuInfo).BaseMHz / 100) * 150)
    Set-CpuMode -Mode 150 -Scheme $copy -BackupPath $backup -Force
    $s = Get-CpuSettings -Scheme $copy
    foreach ($src in 'AC', 'DC') {
        Assert-Equal '150' (Get-CpuMode -Scheme $copy -Source $src) "150 mode is applied ($src)"
        Assert-Equal "$limit $limit" "$($s.MaxFreq.$src) $($s.MaxFreq1.$src)" "150 mode limits both core types to $limit MHz ($src)"
    }

    Set-CpuMode -Mode 180 -Scheme $copy -BackupPath $backup -Force
    $s = Get-CpuSettings -Scheme $copy
    foreach ($src in 'AC', 'DC') { Assert-Equal '180' (Get-CpuMode -Scheme $copy -Source $src) "180 mode is applied ($src)" }
    Assert-Equal '100 100' "$($s.MaxState.AC) $($s.MaxState.DC)" '180 mode removes the cap'
    Assert-Equal '0 0' "$($s.MaxFreq.AC) $($s.MaxFreq1.AC)" '180 mode removes the frequency limit'
    Assert-Equal '2' $s.BoostMode.AC '180 mode turns disabled boost back on'

    Restore-CpuSettings -Scheme $copy -BackupPath $backup
    Assert-Equal $original (Get-CpuSettings -Scheme $copy | ConvertTo-Json -Compress) 'restore returns the exact original'
} finally {
    powercfg /delete $copy
    if (Test-Path (Split-Path $backup)) { Remove-Item (Split-Path $backup) -Recurse -Force }
}
Assert-Equal $active ((powercfg /getactivescheme) -join ' ') 'active plan is unchanged'
Assert-Equal $before (Get-CpuSettings | ConvertTo-Json -Compress) 'active settings are unchanged'

if ($script:failed) { Write-Host "$script:failed test(s) failed"; exit 1 }
Write-Host 'All tests passed'
