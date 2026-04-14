$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/Common.ps1"
. "$PSScriptRoot/Detect.ps1"
. "$PSScriptRoot/InstallNode.ps1"
. "$PSScriptRoot/InstallCodex.ps1"
. "$PSScriptRoot/Config.ps1"
. "$PSScriptRoot/Backup.ps1"
. "$PSScriptRoot/Restore.ps1"

$Script:QueuedInputs = @($input | ForEach-Object { [string]$_ } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
$Script:QueuedInputIndex = 0

function Get-ProjectRoot {
    return (Split-Path -Parent $PSScriptRoot)
}

function Get-CodexDir {
    if ($env:CODEX_HOME) {
        return $env:CODEX_HOME
    }
    return (Join-Path $HOME '.codex')
}

function Read-InputValue {
    param(
        [Parameter(Mandatory)]
        [string]$Prompt,
        [string]$Default = ''
    )

    if ($Script:QueuedInputIndex -lt $Script:QueuedInputs.Count) {
        $value = $Script:QueuedInputs[$Script:QueuedInputIndex]
        $Script:QueuedInputIndex += 1
        return $value.Trim()
    }

    try {
        if ([Console]::IsInputRedirected) {
            return $Default
        }
    } catch {
        return $Default
    }

    try {
        return (Read-Host $Prompt)
    } catch {
        return $Default
    }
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
    return (Read-InputValue -Prompt (Get-Message -Key 'PROMPT_SELECT'))
}

function Get-EndpointCatalogPath {
    return (Join-Path (Get-ProjectRoot) 'scripts/data/built_in_nodes.json')
}

function Load-EndpointCatalogFromPath {
    param(
        [Parameter(Mandatory)]
        [string]$CatalogPath
    )

    if (-not (Test-Path -LiteralPath $catalogPath -PathType Leaf)) {
        throw "Endpoint catalog missing: $catalogPath"
    }

    $catalog = Get-Content -LiteralPath $catalogPath -Raw | ConvertFrom-Json -ErrorAction Stop
    $entries = @($catalog)
    if ($entries.Count -eq 0) {
        throw "No endpoints available in catalog: $catalogPath"
    }

    return ($entries | Sort-Object @{ Expression = { if ($_.isDefault) { 0 } else { 1 } } }, @{ Expression = { [string]$_.id } })
}

function Get-EndpointCatalog {
    return (Load-EndpointCatalogFromPath -CatalogPath (Get-EndpointCatalogPath))
}

function Select-DefaultEndpointRecord {
    param(
        [Parameter(Mandatory)]
        [object[]]$Catalog
    )

    return ($Catalog | Select-Object -First 1)
}

function Get-DefaultEndpointRecord {
    return (Select-DefaultEndpointRecord -Catalog (Get-EndpointCatalog))
}

function Get-EndpointProbeUri {
    param(
        [Parameter(Mandatory)]
        $EndpointRecord
    )

    $baseUrl = [string]$EndpointRecord.baseURL
    $healthcheckPath = [string]$EndpointRecord.healthcheckPath
    if ([string]::IsNullOrWhiteSpace($healthcheckPath)) {
        $healthcheckPath = '/'
    }

    return ('{0}/{1}' -f $baseUrl.TrimEnd('/'), $healthcheckPath.TrimStart('/'))
}

function Test-EndpointStatusIsSuccess {
    param(
        [Parameter(Mandatory)]
        [int]$StatusCode
    )

    return ($StatusCode -ge 200 -and $StatusCode -lt 400)
}

function Test-EndpointRecord {
    param(
        [Parameter(Mandatory)]
        $EndpointRecord
    )

    $uri = Get-EndpointProbeUri -EndpointRecord $EndpointRecord
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    try {
        $request = [System.Net.HttpWebRequest]::Create($uri)
        $request.Method = 'GET'
        $request.Timeout = 8000
        $request.AllowAutoRedirect = $false
        $response = $request.GetResponse()
        $statusCode = [int]$response.StatusCode
        $response.Close()
    } catch [System.Net.WebException] {
        if ($_.Exception.Response) {
            $statusCode = [int]$_.Exception.Response.StatusCode
            $_.Exception.Response.Close()
        } else {
            $statusCode = 0
        }
    } catch {
        $statusCode = 0
    } finally {
        $stopwatch.Stop()
    }

    $ok = Test-EndpointStatusIsSuccess -StatusCode $statusCode
    return [pscustomobject]@{
        name      = [string]$EndpointRecord.displayName
        baseUrl   = [string]$EndpointRecord.baseURL
        probeUrl  = $uri
        ok        = $ok
        status    = if ($statusCode -eq 0) { 'network-error' } else { [string]$statusCode }
        latencyMs = [int][Math]::Round($stopwatch.Elapsed.TotalMilliseconds)
    }
}

function Invoke-ConfigureFlow {
    $codexDir = Get-CodexDir
    $existingConfig = ''
    $existingAuth = '{}'
    $configPath = Join-Path $codexDir 'config.toml'
    $authPath = Join-Path $codexDir 'auth.json'
    $endpointRecord = Get-DefaultEndpointRecord
    $endpointProbe = Test-EndpointRecord -EndpointRecord $endpointRecord

    if (Test-Path -LiteralPath $configPath -PathType Leaf) {
        $existingConfig = Get-Content -LiteralPath $configPath -Raw
    }
    if (Test-Path -LiteralPath $authPath -PathType Leaf) {
        $existingAuth = Get-Content -LiteralPath $authPath -Raw
    }

    if ($endpointProbe.ok) {
        Write-Output "Endpoint check: [OK] $($endpointProbe.name) ($($endpointProbe.baseUrl)) $($endpointProbe.latencyMs)ms"
    } else {
        Write-Output "Endpoint check: [FAIL] $($endpointProbe.name) ($($endpointProbe.baseUrl)) status=$($endpointProbe.status)"
    }

    $selectedModel = Read-InputValue -Prompt 'Model (default: gpt-5.4)' -Default 'gpt-5.4'
    if ([string]::IsNullOrWhiteSpace($selectedModel)) {
        $selectedModel = 'gpt-5.4'
    }

    $selectedEndpoint = [string]$endpointRecord.baseURL
    $apiKey = Read-InputValue -Prompt 'API key (leave blank to keep current)'
    $renderedConfig = Render-ConfigToml -Existing $existingConfig -Model $selectedModel -Endpoint $selectedEndpoint
    $renderedAuth = if ([string]::IsNullOrWhiteSpace($apiKey)) { $existingAuth } else { Render-AuthJson -Existing $existingAuth -ApiKey $apiKey }

    Write-Output 'Configuration preview (config.toml):'
    Write-Output ($renderedConfig.TrimEnd([char[]]"`r`n"))
    Write-Output 'Configuration preview (auth.json):'
    Write-Output $renderedAuth

    $confirmation = Read-InputValue -Prompt 'Apply these changes? [y/N]'
    if ($confirmation -notin @('y', 'Y', 'yes', 'YES')) {
        Write-Output 'Configuration update cancelled.'
        return
    }

    $backupDir = New-CodexBackup -CodexDir $codexDir -Reason 'before-configure-flow'
    $written = Write-CodexConfig -CodexDir $codexDir -Model $selectedModel -Endpoint $selectedEndpoint -ApiKey $apiKey
    Write-Output "Configuration updated in $codexDir"
    Write-Output "Backup created at $backupDir"
    Write-Output "Wrote $($written.configPath) and $($written.authPath)"
}

function Invoke-EndpointFlow {
    $endpointRecord = Get-DefaultEndpointRecord
    $endpointProbe = Test-EndpointRecord -EndpointRecord $endpointRecord

    if ($endpointProbe.ok) {
        Write-Output "Endpoint check: [OK] $($endpointProbe.name) ($($endpointProbe.baseUrl)) $($endpointProbe.latencyMs)ms"
    } else {
        Write-Output "Endpoint check: [FAIL] $($endpointProbe.name) ($($endpointProbe.baseUrl)) status=$($endpointProbe.status)"
    }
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

    $rawSelection = Read-InputValue -Prompt 'Select backup number to restore'
    $selection = 0
    if (-not [int]::TryParse($rawSelection, [ref]$selection) -or $selection -lt 1 -or $selection -gt $backups.Count) {
        Write-Output 'Invalid backup selection.'
        return
    }

    $firstConfirmation = Read-InputValue -Prompt 'Restore will overwrite local config/auth files. Continue? [y/N]'
    if ($firstConfirmation -notin @('y', 'Y', 'yes', 'YES')) {
        Write-Output 'Restore cancelled.'
        return
    }

    $secondConfirmation = Read-InputValue -Prompt 'Type RESTORE to confirm restore'
    if ($secondConfirmation -cne 'RESTORE') {
        Write-Output 'Restore cancelled.'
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

function Invoke-Main {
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
                Invoke-EndpointFlow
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
}

if ($MyInvocation.InvocationName -ne '.') {
    Invoke-Main
}
