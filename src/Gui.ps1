Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$modulePath = Join-Path $PSScriptRoot 'CpuOptimizer.psm1'
Import-Module $modulePath -Force

$cpu = Get-CpuInfo
$safety = Get-CpuSafety $cpu

$form = New-Object System.Windows.Forms.Form -Property @{
    Text = 'CPU-Optimizer'; ClientSize = '440,350'; StartPosition = 'CenterScreen'
    FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; BackColor = 'White'
    Font = New-Object System.Drawing.Font('Segoe UI', 10)
}
function Add-Control($Type, $Props) {
    $c = New-Object "System.Windows.Forms.$Type" -Property $Props
    $form.Controls.Add($c)
    $c
}
$null       = Add-Control Label @{ Text = $cpu.Name; Location = '20,15'; Size = '400,24' }
$modeLabel  = Add-Control Label @{ Location = '20,42'; Size = '400,32'; Font = New-Object System.Drawing.Font('Segoe UI Semibold', 14) }
$speedLabel = Add-Control Label @{ Text = 'Speed: measuring...'; Location = '20,78'; Size = '400,24' }
$ecoButton  = Add-Control Button @{ Text = "99%`nTurbo off"; Location = '20,112'; Size = '126,80' }
$midButton  = Add-Control Button @{ Text = "Up to 150%`nLimited turbo"; Location = '157,112'; Size = '126,80' }
$maxButton  = Add-Control Button @{ Text = "Up to 180%`nFull turbo"; Location = '294,112'; Size = '126,80' }
$undoButton = Add-Control Button @{ Text = 'Restore original settings'; Location = '20,204'; Size = '400,34' }
$safeLabel  = Add-Control Label @{ Text = $safety.Message; Location = '20,250'; Size = '400,90' }
$safeLabel.ForeColor = switch ($safety.Level) { 'OK' { 'DarkGreen' } 'Warning' { 'DarkOrange' } default { 'Firebrick' } }
$midButton.Enabled = $maxButton.Enabled = $safety.Level -ne 'Blocked'

function Update-Mode {
    $mode = Get-CpuMode
    $modeLabel.Text = switch ($mode) { '99' { 'Mode: 99% (turbo off)' } '150' { 'Mode: 150% (limited turbo)' } '180' { 'Mode: 180% (full turbo)' } default { 'Mode: custom' } }
    $ecoButton.BackColor = if ($mode -eq '99') { 'LightGreen' } else { 'WhiteSmoke' }
    $midButton.BackColor = if ($mode -eq '150') { 'LightGreen' } else { 'WhiteSmoke' }
    $maxButton.BackColor = if ($mode -eq '180') { 'LightGreen' } else { 'WhiteSmoke' }
}
function Invoke-Change([scriptblock]$Change) {
    try { & $Change } catch {
        [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'CPU-Optimizer', 'OK', 'Warning')
    }
    Update-Mode
}
$ecoButton.Add_Click({ Invoke-Change { Set-CpuMode -Mode 99 } })
$midButton.Add_Click({ Invoke-Change { Set-CpuMode -Mode 150 } })
$maxButton.Add_Click({ Invoke-Change { Set-CpuMode -Mode 180 } })
$undoButton.Add_Click({ Invoke-Change { Restore-CpuSettings } })

# Measure in the background so that the window never freezes.
$shared = [hashtable]::Synchronized(@{ Speed = $null; Stop = $false })
$worker = [powershell]::Create()
[void]$worker.AddScript({
    param($modulePath, $shared)
    Import-Module $modulePath
    while (-not $shared.Stop) {
        try { $shared.Speed = Get-CpuPerformance } catch { $shared.Speed = $null }
        Start-Sleep -Milliseconds 1000
    }
}).AddArgument($modulePath).AddArgument($shared)
$handle = $worker.BeginInvoke()

$timer = New-Object System.Windows.Forms.Timer -Property @{ Interval = 1000 }
$timer.Add_Tick({
    if ($null -ne $shared.Speed) {
        $ghz = $cpu.BaseMHz * $shared.Speed / 100000
        $speedLabel.Text = 'Speed: {0}% of base clock (about {1:N1} GHz, fastest core)' -f $shared.Speed, $ghz
    }
    Update-Mode   # also notices changes made outside this window
})
Update-Mode
$timer.Start()
try { [void]$form.ShowDialog() } finally {
    $timer.Stop()
    $shared.Stop = $true
    [void]$handle.AsyncWaitHandle.WaitOne(5000)
    $worker.Dispose()
    $form.Dispose()
}
