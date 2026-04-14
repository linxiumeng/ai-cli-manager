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

    $globalBinDir = Join-Path $env:NPM_CONFIG_PREFIX 'bin'
    if (-not (Test-Path -LiteralPath $globalBinDir -PathType Container)) {
        New-Item -ItemType Directory -Path $globalBinDir -Force | Out-Null
    }

    if (-not ($env:Path -split ';' | Where-Object { $_ -eq $globalBinDir })) {
        $env:Path = "$globalBinDir;$($env:Path)"
    }

    & npm install -g @openai/codex
    return (Test-CodexInstalled)
}
