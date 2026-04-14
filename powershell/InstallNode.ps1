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

    return (Test-NodeToolchain)
}
