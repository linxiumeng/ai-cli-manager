$ErrorActionPreference = 'Stop'

. "$PSScriptRoot/Common.ps1"
. "$PSScriptRoot/Detect.ps1"
. "$PSScriptRoot/InstallNode.ps1"
. "$PSScriptRoot/InstallCodex.ps1"
. "$PSScriptRoot/Config.ps1"
. "$PSScriptRoot/Backup.ps1"
. "$PSScriptRoot/Restore.ps1"
. "$PSScriptRoot/InstallRtk.ps1"

$Script:QueuedInputs = @($input | ForEach-Object { [string]$_ } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
$Script:QueuedInputIndex = 0
$Script:QuickStartCancelledForCcSwitch = $false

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
    Write-Output "1. $(Get-Message -Key 'MENU_QUICK')"
    Write-Output "2. $(Get-Message -Key 'MENU_ENV')"
    Write-Output "3. $(Get-Message -Key 'MENU_INSTALL')"
    Write-Output "4. $(Get-Message -Key 'MENU_CONFIG')"
    Write-Output "5. $(Get-Message -Key 'MENU_MANUAL')"
    Write-Output "6. $(Get-Message -Key 'MENU_BACKUP')"
    Write-Output "7. $(Get-Message -Key 'MENU_RESTORE')"
    Write-Output "8. $(Get-Message -Key 'MENU_LANGUAGE')"
    Write-Output "9. $(Get-Message -Key 'MENU_EXIT')"
}

function Format-BannerLine {
    param(
        [Parameter(Mandatory)]
        [string]$Text
    )

    return ("║ {0,-52}║" -f $Text)
}

function Show-WelcomeBanner {
    Write-Output '╔══════════════════════════════════════════════════════╗'
    Write-Output (Format-BannerLine -Text (Get-Message -Key 'BANNER_TITLE'))
    Write-Output (Format-BannerLine -Text (Get-Message -Key 'BANNER_SUB'))
    Write-Output (Format-BannerLine -Text (Get-Message -Key 'BANNER_HINT'))
    Write-Output (Format-BannerLine -Text (Get-Message -Key 'BANNER_FOOTER'))
    Write-Output '╚══════════════════════════════════════════════════════╝'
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

function Test-EndpointCatalog {
    param(
        [Parameter(Mandatory)]
        [object[]]$Catalog
    )

    $results = foreach ($entry in $Catalog) {
        $result = Invoke-EndpointProbeWithBackoff -EndpointRecord $entry
        [pscustomobject]@{
            id        = [string]$entry.id
            name      = $result.name
            baseUrl   = $result.baseUrl
            probeUrl  = $result.probeUrl
            ok        = [bool]$result.ok
            status    = [string]$result.status
            latencyMs = [int]$result.latencyMs
            priority  = if ($null -ne $entry.priority) { [int]$entry.priority } else { [int]::MaxValue }
            isDefault = [bool]$entry.isDefault
        }
    }

    return @(Sort-EndpointTestResults -Results $results)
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

    return (($StatusCode -ge 200 -and $StatusCode -lt 400) -or $StatusCode -eq 401)
}

function Test-EndpointRecord {
    param(
        [Parameter(Mandatory)]
        $EndpointRecord,
        [int]$TimeoutSeconds = 8
    )

    $uri = Get-EndpointProbeUri -EndpointRecord $EndpointRecord
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

    try {
        $request = [System.Net.HttpWebRequest]::Create($uri)
        $request.Method = 'GET'
        $request.Timeout = $TimeoutSeconds * 1000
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

function Invoke-EndpointProbeWithBackoff {
    param(
        [Parameter(Mandatory)]
        $EndpointRecord
    )

    $timeouts = @(Get-RetryTimeouts)
    $lastResult = $null

    for ($index = 0; $index -lt $timeouts.Count; $index += 1) {
        $timeout = [int]$timeouts[$index]
        $lastResult = Test-EndpointRecord -EndpointRecord $EndpointRecord -TimeoutSeconds $timeout

        if ($lastResult.ok) {
            return $lastResult
        }

        if ($index -lt ($timeouts.Count - 1)) {
            Write-Warning ('Endpoint "{0}" did not respond within {1}s during connectivity check. Retrying ({2}/{3})...' -f $lastResult.name, $timeout, ($index + 2), $timeouts.Count)
        }
    }

    Write-Warning ('Endpoint connection failed for "{0}": tried {1} and got stuck at the endpoint connectivity check stage.' -f $lastResult.name, (Format-RetryTimeoutSequence))
    return $lastResult
}

function Sort-EndpointTestResults {
    param(
        [Parameter(Mandatory)]
        [object[]]$Results
    )

    return @(
        $Results | Sort-Object `
            @{ Expression = { if ($_.ok) { 0 } else { 1 } } }, `
            @{ Expression = { if ($_.ok) { [int]$_.latencyMs } else { [int]::MaxValue } } }, `
            @{ Expression = { [int]$_.priority } }, `
            @{ Expression = { if ($_.isDefault) { 0 } else { 1 } } }, `
            @{ Expression = { [string]$_.id } }
    )
}

function Get-RecommendedEndpointResult {
    param(
        [Parameter(Mandatory)]
        [object[]]$Results
    )

    $sorted = @(Sort-EndpointTestResults -Results $Results)
    if ($sorted.Count -eq 0) {
        return $null
    }

    return $sorted[0]
}

function Get-OrderedEndpointFallbackBaseUrls {
    param(
        [Parameter(Mandatory)]
        [object[]]$Results
    )

    $ordered = New-Object System.Collections.Generic.List[string]

    foreach ($result in (Sort-EndpointTestResults -Results $Results)) {
        $baseUrl = [string]$result.baseUrl
        if ([string]::IsNullOrWhiteSpace($baseUrl)) {
            continue
        }

        if (-not $ordered.Contains($baseUrl)) {
            [void]$ordered.Add($baseUrl)
        }
    }

    return @($ordered)
}

function Format-EndpointTestSummary {
    param(
        [Parameter(Mandatory)]
        [object[]]$Results
    )

    $lines = New-Object System.Collections.Generic.List[string]
    $sorted = @(Sort-EndpointTestResults -Results $Results)

    foreach ($result in $sorted) {
        if ($result.ok) {
            [void]$lines.Add(("  [OK] {0} ({1}) {2}ms" -f $result.name, $result.baseUrl, $result.latencyMs))
        } else {
            [void]$lines.Add(("  [FAIL] {0} ({1}) status={2}" -f $result.name, $result.baseUrl, $result.status))
        }
    }

    $recommended = Get-RecommendedEndpointResult -Results $sorted
    if ($null -ne $recommended) {
        [void]$lines.Add(("Recommended endpoint: {0}" -f $recommended.baseUrl))
    }

    return @($lines)
}

function Invoke-ConfigureFlow {
    $codexDir = Get-CodexDir
    $existingConfig = ''
    $existingAuth = '{}'
    $configPath = Join-Path $codexDir 'config.toml'
    $authPath = Join-Path $codexDir 'auth.json'
    $endpointResults = @(Test-EndpointCatalog -Catalog (Get-EndpointCatalog))
    $recommendedEndpoint = Get-RecommendedEndpointResult -Results $endpointResults

    if (Test-Path -LiteralPath $configPath -PathType Leaf) {
        $existingConfig = Get-Content -LiteralPath $configPath -Raw
    }
    if (Test-Path -LiteralPath $authPath -PathType Leaf) {
        $existingAuth = Get-Content -LiteralPath $authPath -Raw
    }

    foreach ($line in (Format-EndpointTestSummary -Results $endpointResults)) {
        Write-Output $line
    }

    $selectedModel = 'gpt-5.4'
    $selectedEndpoint = [string]$recommendedEndpoint.baseUrl
    $apiKey = Read-InputValue -Prompt (Get-Message -Key 'API_KEY_PROMPT')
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
    Write-Output (Get-Message -Key 'RESTART_NOTICE')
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
        Write-Output "  $($i + 1)) $($backups[$i]) [$(Format-BackupTimestamp -BackupPath $backups[$i])]"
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

function Resolve-TargetConfigDir {
    param(
        [string]$RawPath
    )

    if ([string]::IsNullOrWhiteSpace($RawPath)) {
        return ''
    }

    $expandedPath = $RawPath.Trim()
    if ($expandedPath.StartsWith('~/')) {
        $expandedPath = Join-Path $HOME $expandedPath.Substring(2)
    } elseif ($expandedPath -eq '~') {
        $expandedPath = $HOME
    }

    return [IO.Path]::GetFullPath($expandedPath)
}

function Test-CcSwitchInstalled {
    return (Test-Path -LiteralPath (Join-Path $HOME '.cc-switch') -PathType Container)
}

function Get-CcSwitchProviderName {
    param(
        [Parameter(Mandatory)]
        [string]$Endpoint,
        [ValidateSet('codex', 'claude')]
        [string]$App = 'codex'
    )

    try {
        $uri = [Uri]$Endpoint
        $label = if ($App -eq 'claude') { 'Claude 配置助手' } else { 'Codex 配置助手' }
        if (-not [string]::IsNullOrWhiteSpace($uri.Host)) {
            return "$label - $($uri.Host)"
        }
    } catch {
    }

    if ($App -eq 'claude') {
        return 'Claude 配置助手'
    }
    return 'Codex 配置助手'
}

function Get-CcSwitchNormalizedEndpoint {
    param(
        [Parameter(Mandatory)]
        [string]$Endpoint,
        [ValidateSet('codex', 'claude')]
        [string]$App = 'codex'
    )

    $trimmed = $Endpoint.Trim()
    if ([string]::IsNullOrWhiteSpace($trimmed)) {
        return $trimmed
    }

    if ($App -ne 'codex') {
        return $trimmed
    }

    try {
        $builder = [UriBuilder]$trimmed
        $path = $builder.Path.TrimEnd('/')
        if ($path -notmatch '/v1$') {
            if ([string]::IsNullOrWhiteSpace($path)) {
                $path = '/v1'
            } else {
                $path = "$path/v1"
            }
        }
        $builder.Path = $path
        $builder.Fragment = ''
        return $builder.Uri.AbsoluteUri.TrimEnd('/')
    } catch {
        if ($trimmed -match '/v1/?$') {
            return $trimmed.TrimEnd('/')
        }
        return ($trimmed.TrimEnd('/') + '/v1')
    }
}

function Get-CcSwitchImportUrl {
    param(
        [Parameter(Mandatory)]
        [string]$Model,
        [Parameter(Mandatory)]
        [string]$Endpoint,
        [Parameter(Mandatory)]
        [string]$ApiKey,
        [ValidateSet('codex', 'claude')]
        [string]$App = 'codex'
    )

    $normalizedEndpoint = Get-CcSwitchNormalizedEndpoint -Endpoint $Endpoint -App $App
    $providerName = Get-CcSwitchProviderName -Endpoint $normalizedEndpoint -App $App
    $homepage = 'https://dev.leapmotor.work/codex-configurator'
    $pairs = [ordered]@{
        resource = 'provider'
        app = $App
        name = $providerName
        homepage = $homepage
        endpoint = $normalizedEndpoint
        apiKey = $ApiKey
        enabled = 'true'
    }

    $query = ($pairs.GetEnumerator() | ForEach-Object {
        '{0}={1}' -f [Uri]::EscapeDataString([string]$_.Key), [Uri]::EscapeDataString([string]$_.Value)
    }) -join '&'

    return "ccswitch://v1/import?$query"
}

function Invoke-CcSwitchImportOffer {
    param(
        [Parameter(Mandatory)]
        [string]$Model,
        [Parameter(Mandatory)]
        [string]$Endpoint,
        [string]$ApiKey
    )

    if (-not (Test-CcSwitchInstalled)) {
        return
    }

    if ([string]::IsNullOrWhiteSpace($ApiKey)) {
        Write-Output (Get-Message -Key 'CCSWITCH_IMPORT_APIKEY_MISSING')
        return
    }

    $confirmation = Read-InputValue -Prompt (Get-Message -Key 'CCSWITCH_IMPORT_PROMPT')
    if ($confirmation -notin @('y', 'Y', 'yes', 'YES')) {
        Write-Output (Get-Message -Key 'CCSWITCH_IMPORT_SKIPPED')
        return
    }

    try {
        $importUrl = Get-CcSwitchImportUrl -Model $Model -Endpoint $Endpoint -ApiKey $ApiKey
        Start-Process $importUrl | Out-Null
        Write-Output (Get-Message -Key 'CCSWITCH_IMPORT_STARTED')
    } catch {
        Write-Warning ((Get-Message -Key 'CCSWITCH_IMPORT_FAILED') + ' ' + $_.Exception.Message)
    }
}

function Invoke-ManualConfigureFlow {
    $targetDir = Resolve-TargetConfigDir -RawPath (Read-InputValue -Prompt (Get-Message -Key 'MANUAL_TARGET_PROMPT'))
    if ([string]::IsNullOrWhiteSpace($targetDir)) {
        Write-Output (Get-Message -Key 'MANUAL_TARGET_EMPTY')
        return
    }

    $existingConfig = ''
    $existingAuth = '{}'
    $configPath = Join-Path $targetDir 'config.toml'
    $authPath = Join-Path $targetDir 'auth.json'
    $endpointResults = @(Test-EndpointCatalog -Catalog (Get-EndpointCatalog))
    $recommendedEndpoint = Get-RecommendedEndpointResult -Results $endpointResults

    if (Test-Path -LiteralPath $configPath -PathType Leaf) {
        $existingConfig = Get-Content -LiteralPath $configPath -Raw
    }
    if (Test-Path -LiteralPath $authPath -PathType Leaf) {
        $existingAuth = Get-Content -LiteralPath $authPath -Raw
    }

    foreach ($line in (Format-EndpointTestSummary -Results $endpointResults)) {
        Write-Output $line
    }

    $selectedModel = 'gpt-5.4'
    $selectedEndpoint = [string]$recommendedEndpoint.baseUrl
    $apiKey = Read-InputValue -Prompt (Get-Message -Key 'API_KEY_PROMPT')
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

    $backupDir = New-CodexBackup -CodexDir $targetDir -Reason 'manual-target-configure'
    $written = Write-CodexConfig -CodexDir $targetDir -Model $selectedModel -Endpoint $selectedEndpoint -ApiKey $apiKey
    Write-Output "Configuration updated in $targetDir"
    Write-Output "Backup created at $backupDir"
    Write-Output "Wrote $($written.configPath) and $($written.authPath)"
    Write-Output (Get-Message -Key 'RESTART_NOTICE')
    Invoke-CcSwitchImportOffer -Model $selectedModel -Endpoint $selectedEndpoint -ApiKey $apiKey
}

function Invoke-QuickStartFlow {
    $Script:QuickStartCancelledForCcSwitch = $false
    $codexDir = Get-CodexDir
    $configPath = Join-Path $codexDir 'config.toml'
    $authPath = Join-Path $codexDir 'auth.json'
    $existingConfig = ''
    $existingAuth = '{}'
    $selectedModel = 'gpt-5.4'

    Show-EnvironmentSummary
    if (Test-CcSwitchInstalled) {
        Write-Output (Get-Message -Key 'CCSWITCH_DETECTED')
        Write-Output (Get-Message -Key 'CCSWITCH_QUICK_SCOPE')
        Write-Output (Get-Message -Key 'CCSWITCH_QUICK_HINT')
        $quickStartConfirmation = Read-InputValue -Prompt (Get-Message -Key 'CCSWITCH_QUICK_CONFIRM')
        if ($quickStartConfirmation -notin @('y', 'Y', 'yes', 'YES')) {
            $Script:QuickStartCancelledForCcSwitch = $true
            Write-Output 'Quick start cancelled.'
            return
        }
    }

    Ensure-CodexInstalled | Out-Null
    Write-Output 'Codex installation check completed.'

    $endpointResults = @(Test-EndpointCatalog -Catalog (Get-EndpointCatalog))
    $recommendedEndpoint = Get-RecommendedEndpointResult -Results $endpointResults
    $fallbackBaseUrls = @(Get-OrderedEndpointFallbackBaseUrls -Results $endpointResults)
    Write-Output 'Endpoint test results:'
    foreach ($line in (Format-EndpointTestSummary -Results $endpointResults)) {
        Write-Output $line
    }
    if ($fallbackBaseUrls.Count -gt 0) {
        Write-Output ("Fallback order: {0}" -f ($fallbackBaseUrls -join ' -> '))
    }

    $backupDir = New-CodexBackup -CodexDir $codexDir -Reason 'quick-start-before-configure'
    Write-Output "Backup created at $backupDir"

    if (Test-Path -LiteralPath $configPath -PathType Leaf) {
        $existingConfig = Get-Content -LiteralPath $configPath -Raw
    }
    if (Test-Path -LiteralPath $authPath -PathType Leaf) {
        $existingAuth = Get-Content -LiteralPath $authPath -Raw
    }

    $apiKey = Read-InputValue -Prompt (Get-Message -Key 'API_KEY_PROMPT')
    $renderedConfig = Render-ConfigToml -Existing $existingConfig -Model $selectedModel -Endpoint ([string]$recommendedEndpoint.baseUrl)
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

    $written = Write-CodexConfig -CodexDir $codexDir -Model $selectedModel -Endpoint ([string]$recommendedEndpoint.baseUrl) -ApiKey $apiKey
    Write-Output "Configuration updated in $codexDir"
    Write-Output "Wrote $($written.configPath) and $($written.authPath)"
    Write-Output (Get-Message -Key 'RESTART_NOTICE')
    Invoke-CcSwitchImportOffer -Model $selectedModel -Endpoint ([string]$recommendedEndpoint.baseUrl) -ApiKey $apiKey

    # Offer RTK installation after successful Codex setup
    try {
        Install-RtkFlow | Out-Null
    }
    catch {
        Write-Warning "RTK installation flow encountered an error: $_"
    }

    Write-Output (Get-Message -Key 'MENU_EXIT')
}

function Invoke-Main {
    Initialize-Language

    while ($true) {
        Show-WelcomeBanner
        Write-Output (Get-Message -Key 'WELCOME')
        Show-MainMenu

        $selection = Read-MenuSelection
        if ([string]::IsNullOrWhiteSpace($selection)) {
            break
        }

        switch ($selection.Trim()) {
            '1' {
                Invoke-QuickStartFlow
                if (-not $Script:QuickStartCancelledForCcSwitch) {
                    break
                }
            }
            '2' {
                Show-EnvironmentSummary
            }
            '3' {
                Ensure-CodexInstalled | Out-Null
                Write-Output 'Codex installation check completed.'
            }
            '4' {
                Invoke-ConfigureFlow
            }
            '5' {
                Invoke-ManualConfigureFlow
            }
            '6' {
                $backupDir = New-CodexBackup -CodexDir (Get-CodexDir) -Reason 'manual-menu-backup'
                Write-Output "Backup created at $backupDir"
            }
            '7' {
                Invoke-RestoreFlow
            }
            '8' {
                if ($Script:CurrentLanguage -eq 'zh_CN') {
                    Set-Language -Language 'en_US'
                } else {
                    Set-Language -Language 'zh_CN'
                }
                Save-LanguagePreference
                Write-Output "Language switched to $Script:CurrentLanguage"
            }
            '9' {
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
