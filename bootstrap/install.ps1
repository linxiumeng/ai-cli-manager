$ErrorActionPreference = 'Stop'
$scriptRoot = $null

if ($PSScriptRoot) {
    $scriptRoot = $PSScriptRoot
} elseif ($MyInvocation.MyCommand.Path) {
    $scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
}

if ($scriptRoot) {
    $ProjectRoot = Split-Path -Parent $scriptRoot
} else {
    $ProjectRoot = (Get-Location).Path
}

Write-Output "Bootstrap ready"
Write-Output "Project root: $ProjectRoot"

$mainScript = Join-Path $ProjectRoot 'powershell/Main.ps1'
if (-not (Test-Path -LiteralPath $mainScript -PathType Leaf)) {
    throw "Main runner not found: $mainScript"
}

& $mainScript @args
