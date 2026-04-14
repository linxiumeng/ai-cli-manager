. "$PSScriptRoot/InstallNode.ps1"

function Test-CodexInstalled {
    $codexCommand = Get-Command codex -ErrorAction SilentlyContinue
    if (-not $codexCommand) {
        return $false
    }

    try {
        & $codexCommand.Source --version | Out-Null
        return $true
    } catch {
        return $false
    }
}

function Ensure-CodexInstalled {
    if (Test-CodexInstalled) {
        return $true
    }

    if (-not (Test-NodeToolchain)) {
        if (-not (Install-NodeUserSpace)) {
            throw 'node/npm are not available after Node.js installation attempt'
        }
    }

    if (-not $env:NPM_CONFIG_PREFIX) {
        $env:NPM_CONFIG_PREFIX = Join-Path $HOME '.codex-configurator/npm-global'
    }

    if (-not (Test-Path -LiteralPath $env:NPM_CONFIG_PREFIX -PathType Container)) {
        New-Item -ItemType Directory -Path $env:NPM_CONFIG_PREFIX -Force | Out-Null
    }

    if (-not ($env:Path -split ';' | Where-Object { $_ -eq $env:NPM_CONFIG_PREFIX })) {
        $env:Path = "$($env:NPM_CONFIG_PREFIX);$($env:Path)"
    }

    & npm install -g @openai/codex
    Update-ProcessPathFromWindowsEnvironment
    if (-not ($env:Path -split ';' | Where-Object { $_ -eq $env:NPM_CONFIG_PREFIX })) {
        $env:Path = "$($env:NPM_CONFIG_PREFIX);$($env:Path)"
    }
    return (Test-CodexInstalled)
}
