$ErrorActionPreference = 'Stop'

$RootDir = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Output = & (Join-Path $RootDir 'bootstrap/install.ps1') | Out-String

if ($Output -notmatch 'Bootstrap ready') {
    throw 'PowerShell bootstrap should print readiness'
}

if ($Output -notmatch [regex]::Escape("Project root: $RootDir")) {
    throw 'PowerShell bootstrap should print project root'
}
