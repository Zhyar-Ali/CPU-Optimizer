<#
.SYNOPSIS
Switch the CPU between 99% (turbo off), 150% (limited turbo) and up to 180% (full turbo).
.EXAMPLE
.\cpu-optimizer.cmd            Opens the window
.\cpu-optimizer.cmd 99         Turbo off
.\cpu-optimizer.cmd 150        Limited turbo
.\cpu-optimizer.cmd 180        Full turbo
.\cpu-optimizer.cmd status     Shows the current mode and speed
.\cpu-optimizer.cmd restore    Puts the original settings back
#>
param(
    [Parameter(Position = 0)][ValidateSet('gui', '99', '150', '180', 'status', 'restore')][string]$Action = 'gui',
    [switch]$Force
)
$ErrorActionPreference = 'Stop'
try {
    Import-Module (Join-Path $PSScriptRoot 'src\CpuOptimizer.psm1') -Force
    switch ($Action) {
        'gui'     { & (Join-Path $PSScriptRoot 'src\Gui.ps1'); exit 0 }
        'restore' { Restore-CpuSettings; Write-Host 'Original settings restored.' }
        'status'  { }
        default   {
            Set-CpuMode -Mode $Action -Force:$Force
            Write-Host "Switched to $Action% mode."
        }
    }
    $cpu = Get-CpuInfo
    $safety = Get-CpuSafety $cpu
    Write-Host "CPU:     $($cpu.Name)"
    Write-Host "Mode:    $(switch (Get-CpuMode) { '99' { '99% (turbo off)' } '150' { '150% (limited turbo)' } '180' { '180% (full turbo)' } default { 'Custom' } })"
    Write-Host "Speed:   $(Get-CpuPerformance)% of base clock right now (fastest core)"
    Write-Host "Safety:  [$($safety.Level)] $($safety.Message)"
    exit 0
} catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
