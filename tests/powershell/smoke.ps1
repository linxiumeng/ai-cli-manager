$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Output = "8`n" | & (Join-Path $Root 'powershell/Main.ps1') | Out-String

if ($Output -notmatch 'Welcome|欢迎') {
    throw 'PowerShell main menu did not print a welcome banner'
}
