# RTK Installation Module for PowerShell

function Test-RtkInstalled {
    return (Get-Command rtk -ErrorAction SilentlyContinue) -ne $null
}

function Test-ChocoInstalled {
    return (Get-Command choco -ErrorAction SilentlyContinue) -ne $null
}

function Test-WingetInstalled {
    return (Get-Command winget -ErrorAction SilentlyContinue) -ne $null
}

function Install-RtkViaChoco {
    Write-Host "Installing RTK via Chocolatey..." -ForegroundColor Cyan

    try {
        choco install rtk -y 2>&1 | Out-Null
        Write-Host "RTK installed successfully." -ForegroundColor Green
        return $true
    }
    catch {
        Write-Host "RTK installation failed: $_" -ForegroundColor Red
        return $false
    }
}

function Install-RtkViaWinget {
    Write-Host "Installing RTK via winget..." -ForegroundColor Cyan

    try {
        winget install rtk --silent 2>&1 | Out-Null
        Write-Host "RTK installed successfully." -ForegroundColor Green
        return $true
    }
    catch {
        Write-Host "RTK installation failed: $_" -ForegroundColor Red
        return $false
    }
}

function Install-RtkViaScript {
    Write-Host "Installing RTK via installation script..." -ForegroundColor Cyan

    try {
        $installScript = Invoke-WebRequest -Uri "https://raw.githubusercontent.com/reachingforthejack/rtk/main/install.ps1" -UseBasicParsing
        Invoke-Expression $installScript.Content
        Write-Host "RTK installed successfully." -ForegroundColor Green
        return $true
    }
    catch {
        Write-Host "RTK installation failed: $_" -ForegroundColor Red
        return $false
    }
}

function Initialize-RtkForCodex {
    Write-Host "Initializing RTK for Codex..." -ForegroundColor Cyan

    try {
        rtk init -g --codex 2>&1 | Out-Null
        Write-Host "RTK initialized for Codex successfully." -ForegroundColor Green
        return $true
    }
    catch {
        Write-Host "RTK initialization failed: $_" -ForegroundColor Red
        return $false
    }
}

function Show-RtkVerificationGuide {
    Write-Host ""
    Write-Host "To verify RTK setup, run:" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  rtk init --show"
    Write-Host "  rtk gain"
    Write-Host ""
    Write-Host "Restart Codex to apply the new RTK configuration." -ForegroundColor Yellow
    Write-Host ""
}

function Install-RtkFlow {
    if (Test-RtkInstalled) {
        Write-Host "RTK is already installed:" -ForegroundColor Green
        rtk --version
        return $true
    }

    # Ask user if they want to install RTK
    Write-Host ""
    Write-Host "RTK (Rust Token Killer) is an optional optimization tool for Codex." -ForegroundColor Cyan
    Write-Host ""
    Write-Host "It can help reduce noisy shell context in terminal-output-heavy workflows." -ForegroundColor Cyan
    Write-Host "It does not reduce every kind of token usage." -ForegroundColor Cyan
    Write-Host ""

    $choice = Read-Host "Install RTK to optimize terminal-output-heavy Codex workflows? [y/N]"

    if ($choice -notmatch '^[yY]') {
        Write-Host "RTK installation skipped." -ForegroundColor Yellow
        return $true
    }

    # Try different installation methods
    $installed = $false

    if (Test-WingetInstalled) {
        $installed = Install-RtkViaWinget
        if ($installed) {
            if (Initialize-RtkForCodex) {
                Show-RtkVerificationGuide
                return $true
            }
            return $false
        }
    }

    if (Test-ChocoInstalled) {
        $installed = Install-RtkViaChoco
        if ($installed) {
            if (Initialize-RtkForCodex) {
                Show-RtkVerificationGuide
                return $true
            }
            return $false
        }
    }

    # Fallback to script installation
    $installed = Install-RtkViaScript
    if ($installed) {
        if (Initialize-RtkForCodex) {
            Show-RtkVerificationGuide
            return $true
        }
        return $false
    }

    Write-Host "RTK installation failed. Please install manually." -ForegroundColor Red
    return $false
}

Export-ModuleMember -Function Install-RtkFlow
