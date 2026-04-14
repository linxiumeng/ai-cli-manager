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
    if (Test-NodeToolchain) {
        return $true
    }

    if (Get-Command winget -ErrorAction SilentlyContinue) {
        & winget install --id OpenJS.NodeJS.LTS --exact --silent --accept-package-agreements --accept-source-agreements | Out-Null
    } elseif (Get-Command choco -ErrorAction SilentlyContinue) {
        & choco install nodejs-lts -y | Out-Null
    } else {
        Write-Warning 'No supported package manager found (winget/choco); install Node.js manually.'
        return $false
    }

    Update-ProcessPathFromWindowsEnvironment
    return (Test-NodeToolchain)
}
