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

function Get-CodexRegistryCandidates {
    $registries = New-Object System.Collections.Generic.List[string]

    foreach ($registry in @(
        $env:NPM_REGISTRY_URL,
        'https://registry.npmjs.org',
        $env:NPM_REGISTRY_MIRROR_URL,
        'https://registry.npmmirror.com',
        $env:NPM_REGISTRY_FALLBACK_URL,
        'https://mirrors.cloud.tencent.com/npm'
    )) {
        if ([string]::IsNullOrWhiteSpace($registry)) {
            continue
        }

        if (-not $registries.Contains($registry)) {
            [void]$registries.Add($registry)
        }
    }

    return @($registries)
}

function Invoke-CodexInstallAgainstRegistry {
    param(
        [Parameter(Mandatory)]
        [string]$Registry
    )

    Invoke-WithBackoffRetry -Action "Install Codex from $Registry" -Operation {
        & npm install -g @openai/codex --registry $Registry | Out-Null
    } | Out-Null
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

    $installErrors = New-Object System.Collections.Generic.List[string]

    foreach ($registry in (Get-CodexRegistryCandidates)) {
        try {
            Invoke-CodexInstallAgainstRegistry -Registry $registry
            Update-ProcessPathFromWindowsEnvironment
            if (-not ($env:Path -split ';' | Where-Object { $_ -eq $env:NPM_CONFIG_PREFIX })) {
                $env:Path = "$($env:NPM_CONFIG_PREFIX);$($env:Path)"
            }

            if (Test-CodexInstalled) {
                return $true
            }
        } catch {
            [void]$installErrors.Add(("{0}: {1}" -f $registry, $_.Exception.Message))
        }
    }

    $combinedErrors = $installErrors -join ' | '
    throw "Codex install failed: all npm registries timed out or returned errors. The process stopped at the package download/install stage. Please check network access, npm proxy settings, or registry availability and retry. Details: $combinedErrors"
}
