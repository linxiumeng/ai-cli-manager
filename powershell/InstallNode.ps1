function Update-ProcessPathFromWindowsEnvironment {
    $segments = New-Object System.Collections.Generic.List[string]

    foreach ($pathValue in @(
        [Environment]::GetEnvironmentVariable('Path', 'Machine'),
        [Environment]::GetEnvironmentVariable('Path', 'User'),
        $env:Path
    )) {
        if ([string]::IsNullOrWhiteSpace($pathValue)) {
            continue
        }

        foreach ($segment in ($pathValue -split ';')) {
            if ([string]::IsNullOrWhiteSpace($segment)) {
                continue
            }
            if (-not $segments.Contains($segment)) {
                [void]$segments.Add($segment)
            }
        }
    }

    if ($segments.Count -gt 0) {
        $env:Path = $segments -join ';'
    }
}

function Test-NodeToolchain {
    $nodeCommand = Get-Command node -ErrorAction SilentlyContinue
    $npmCommand = Get-Command npm -ErrorAction SilentlyContinue
    if (-not $nodeCommand -or -not $npmCommand) {
        return $false
    }

    try {
        & $nodeCommand.Source --version | Out-Null
        & $npmCommand.Source --version | Out-Null
        return $true
    } catch {
        return $false
    }
}

function Install-NodeUserSpace {
    $managerAttempts = @(
        [pscustomobject]@{
            Name      = 'winget'
            Label     = 'Install Node.js with winget'
            Operation = {
                & winget install --id OpenJS.NodeJS.LTS --exact --silent --accept-package-agreements --accept-source-agreements | Out-Null
            }
        },
        [pscustomobject]@{
            Name      = 'choco'
            Label     = 'Install Node.js with Chocolatey'
            Operation = {
                & choco install nodejs-lts -y | Out-Null
            }
        },
        [pscustomobject]@{
            Name      = 'scoop'
            Label     = 'Install Node.js with Scoop'
            Operation = {
                & scoop install nodejs-lts | Out-Null
            }
        }
    )

    if (Test-NodeToolchain) {
        return $true
    }

    $foundManager = $false
    foreach ($attempt in $managerAttempts) {
        if (-not (Get-Command $attempt.Name -ErrorAction SilentlyContinue)) {
            continue
        }

        $foundManager = $true
        try {
            Invoke-WithBackoffRetry -Action $attempt.Label -Operation $attempt.Operation | Out-Null
            Update-ProcessPathFromWindowsEnvironment
            if (Test-NodeToolchain) {
                return $true
            }
        } catch {
            Write-Warning ("{0} failed after {1}; trying the next available installer. Details: {2}" -f $attempt.Label, (Format-RetryTimeoutSequence), $_.Exception.Message)
        }
    }

    if (-not $foundManager) {
        Write-Warning 'No supported package manager found (winget/choco/scoop); install Node.js manually.'
        return $false
    }

    Write-Warning 'Node install failed: all available package manager installers failed. The process stopped at the runtime bootstrap stage.'
    return $false
}
