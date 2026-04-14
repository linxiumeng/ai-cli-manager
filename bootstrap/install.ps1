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

Write-Host "Bootstrap ready"
Write-Host "Project root: $ProjectRoot"
