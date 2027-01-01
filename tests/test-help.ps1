# Regression check for issue #3. Run the public launcher without the CPU module
# present: help must not import it, inspect hardware or change power settings.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$isolated = Join-Path ([System.IO.Path]::GetTempPath()) ('cpu-help-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $isolated | Out-Null
try {
    Copy-Item (Join-Path $root 'cpu-optimizer.ps1') $isolated
    Copy-Item (Join-Path $root 'cpu-optimizer.cmd') $isolated
    $output = & (Join-Path $isolated 'cpu-optimizer.cmd') help 2>&1
    if ($LASTEXITCODE -ne 0) { throw 'help must exit successfully' }
    $text = $output -join "`n"
    foreach ($command in @('99', '150', '180', 'status', 'restore', 'help')) {
        if ($text -notmatch [regex]::Escape("cpu-optimizer.cmd $command")) {
            throw "help output is missing command: $command"
        }
    }
    if ($text -notmatch '(?im)cpu-optimizer\.cmd\s+Open the graphical interface') {
        throw 'help output must document the GUI'
    }
    if ($text -match '(?im)^Error:') { throw 'help must not produce an error' }
    Write-Output 'Help command smoke test passed.'
} finally {
    Remove-Item -LiteralPath $isolated -Recurse -Force
}
