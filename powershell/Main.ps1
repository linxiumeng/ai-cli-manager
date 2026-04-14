$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/Common.ps1"
. "$PSScriptRoot/Detect.ps1"
. "$PSScriptRoot/InstallNode.ps1"
. "$PSScriptRoot/InstallCodex.ps1"
. "$PSScriptRoot/Config.ps1"
. "$PSScriptRoot/Backup.ps1"
. "$PSScriptRoot/Restore.ps1"

$Script:QueuedSelections = @($input | ForEach-Object { [string]$_ } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
$Script:QueuedSelectionIndex = 0

function Get-CodexDir {
    if ($env:CODEX_HOME) {
        return $env:CODEX_HOME
    }
    return (Join-Path $HOME '.codex')
}

function Show-MainMenu {
    Write-Output "1. $(Get-Message -Key 'MENU_INSTALL')"
    Write-Output "2. $(Get-Message -Key 'MENU_CONFIG')"
    Write-Output "3. $(Get-Message -Key 'MENU_TEST')"
    Write-Output "4. $(Get-Message -Key 'MENU_BACKUP')"
    Write-Output "5. $(Get-Message -Key 'MENU_RESTORE')"
    Write-Output "6. $(Get-Message -Key 'MENU_LANGUAGE')"
    Write-Output "7. $(Get-Message -Key 'MENU_ENV')"
    Write-Output "8. $(Get-Message -Key 'MENU_EXIT')"
}

function Read-MenuSelection {
    if ($Script:QueuedSelectionIndex -lt $Script:QueuedSelections.Count) {
        $selection = $Script:QueuedSelections[$Script:QueuedSelectionIndex]
        $Script:QueuedSelectionIndex += 1
        return $selection.Trim()
    }

    try {
        if ([Console]::IsInputRedirected) {
            return '8'
        }
    } catch {
        return '8'
    }

    try {
        return (Read-Host (Get-Message -Key 'PROMPT_SELECT'))
    } catch {
        return $null
    }
}

function Test-EndpointConnectivity {
    param(
        [string]$Endpoint = 'https://api.openai.com/v1'
    )

    try {
        $request = [System.Net.WebRequest]::Create($Endpoint)
        $request.Method = 'HEAD'
        $request.Timeout = 5000
        $response = $request.GetResponse()
        $statusCode = [int]$response.StatusCode
        $response.Close()
        return [pscustomobject]@{
            ok       = $true
            endpoint = $Endpoint
            status   = $statusCode
        }
    } catch [System.Net.WebException] {
        if ($_.Exception.Response) {
            $statusCode = [int]$_.Exception.Response.StatusCode
            $_.Exception.Response.Close()
            return [pscustomobject]@{
                ok       = $true
                endpoint = $Endpoint
                status   = $statusCode
            }
        }

        return [pscustomobject]@{
            ok       = $false
            endpoint = $Endpoint
            status   = 'network-error'
        }
    }
}

function Invoke-ConfigureFlow {
    $codexDir = Get-CodexDir
    $model = Read-Host 'Model (default: gpt-5.4)'
    if ([string]::IsNullOrWhiteSpace($model)) {
        $model = 'gpt-5.4'
    }

    $endpoint = Read-Host 'Endpoint (default: https://api.openai.com/v1)'
    if ([string]::IsNullOrWhiteSpace($endpoint)) {
        $endpoint = 'https://api.openai.com/v1'
    }

    $apiKey = Read-Host 'API key (leave blank to keep current)'
    $configPreview = Render-ConfigToml -Model $model -Endpoint $endpoint

    $existingAuth = '{}'
    $authPath = Join-Path $codexDir 'auth.json'
    if (Test-Path -LiteralPath $authPath -PathType Leaf) {
        $existingAuth = Get-Content -LiteralPath $authPath -Raw
    }
    $authPreview = Render-AuthJson -Existing $existingAuth -ApiKey $apiKey

    Write-Output 'Configuration preview (config.toml):'
    Write-Output $configPreview
    Write-Output 'Configuration preview (auth.json):'
    Write-Output $authPreview

    $confirmation = Read-Host 'Apply these changes? [y/N]'
    if ($confirmation -notin @('y', 'Y', 'yes', 'YES')) {
        Write-Output 'Configuration update cancelled.'
        return
    }

    $backupDir = New-CodexBackup -CodexDir $codexDir -Reason 'before-configure-flow'
    $written = Write-CodexConfig -CodexDir $codexDir -Model $model -Endpoint $endpoint -ApiKey $apiKey
    Write-Output "Configuration updated in $codexDir"
    Write-Output "Backup created at $backupDir"
    Write-Output "Wrote $($written.configPath) and $($written.authPath)"
}

function Invoke-RestoreFlow {
    $codexDir = Get-CodexDir
    $backups = Get-CodexBackups

    if ($backups.Count -eq 0) {
        Write-Output 'No backups found.'
        return
    }

    Write-Output 'Available backups:'
    for ($i = 0; $i -lt $backups.Count; $i += 1) {
        Write-Output "  $($i + 1)) $($backups[$i])"
    }

    $rawSelection = Read-Host 'Select backup number to restore'
    $selection = 0
    if (-not [int]::TryParse($rawSelection, [ref]$selection) -or $selection -lt 1 -or $selection -gt $backups.Count) {
        Write-Output 'Invalid backup selection.'
        return
    }

    $result = Restore-CodexBackup -BackupPath $backups[$selection - 1] -CodexDir $codexDir
    Write-Output "Restore completed from $($result.backupPath)"
}

function Show-EnvironmentSummary {
    $summary = Get-EnvironmentSummary
    foreach ($property in $summary.PSObject.Properties) {
        Write-Output "$($property.Name)=$($property.Value)"
    }
}

Initialize-Language

while ($true) {
    Write-Output (Get-Message -Key 'WELCOME')
    Show-MainMenu

    $selection = Read-MenuSelection
    if ([string]::IsNullOrWhiteSpace($selection)) {
        break
    }

    switch ($selection.Trim()) {
        '1' {
            Ensure-CodexInstalled | Out-Null
            Write-Output 'Codex installation check completed.'
        }
        '2' {
            Invoke-ConfigureFlow
        }
        '3' {
            $endpointResult = Test-EndpointConnectivity
            if ($endpointResult.ok) {
                Write-Output "Endpoint check: [OK] $($endpointResult.endpoint) ($($endpointResult.status))"
            } else {
                Write-Output "Endpoint check: [FAIL] $($endpointResult.endpoint)"
            }
        }
        '4' {
            $backupDir = New-CodexBackup -CodexDir (Get-CodexDir) -Reason 'manual-menu-backup'
            Write-Output "Backup created at $backupDir"
        }
        '5' {
            Invoke-RestoreFlow
        }
        '6' {
            if ($Script:CurrentLanguage -eq 'zh_CN') {
                Set-Language -Language 'en_US'
            } else {
                Set-Language -Language 'zh_CN'
            }
            Save-LanguagePreference
            Write-Output "Language switched to $Script:CurrentLanguage"
        }
        '7' {
            Show-EnvironmentSummary
        }
        '8' {
            Write-Output (Get-Message -Key 'MENU_EXIT')
            break
        }
        default {
            Write-Output "Invalid selection: $selection"
        }
    }

    Write-Output ''
}
