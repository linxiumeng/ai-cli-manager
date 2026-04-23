$ErrorActionPreference = 'Stop'

function Assert-Contains {
    param(
        [Parameter(Mandatory)]
        [string]$Haystack,
        [Parameter(Mandatory)]
        [string]$Needle,
        [Parameter(Mandatory)]
        [string]$Message
    )

    if ($Haystack -notmatch $Needle) {
        throw $Message
    }
}

function Assert-True {
    param(
        [Parameter(Mandatory)]
        [bool]$Condition,
        [Parameter(Mandatory)]
        [string]$Message
    )

    if (-not $Condition) {
        throw $Message
    }
}

function Invoke-WithSimulatedCopyFailure {
    param(
        [Parameter(Mandatory)]
        [string]$FailDestinationPattern,
        [Parameter(Mandatory)]
        [scriptblock]$Body
    )

    $script:SimulatedCopyFailurePattern = $FailDestinationPattern
    $script:SimulatedCopyFailureTriggered = $false

    function global:Copy-Item {
        param(
            [string]$LiteralPath,
            [string]$Destination,
            [switch]$Force,
            [switch]$Recurse
        )

        if ($Destination -match $script:SimulatedCopyFailurePattern) {
            $script:SimulatedCopyFailureTriggered = $true
            throw "simulated copy failure for $Destination"
        }

        Microsoft.PowerShell.Management\Copy-Item @PSBoundParameters
    }

    try {
        & $Body
    } finally {
        Remove-Item Function:\Copy-Item -ErrorAction SilentlyContinue
        Remove-Variable SimulatedCopyFailurePattern -Scope Script -ErrorAction SilentlyContinue
        Remove-Variable SimulatedCopyFailureTriggered -Scope Script -ErrorAction SilentlyContinue
    }
}

$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$MainScript = Join-Path $Root 'powershell/Main.ps1'
$CommonScript = Join-Path $Root 'powershell/Common.ps1'
$ConfigScript = Join-Path $Root 'powershell/Config.ps1'
$RestoreScript = Join-Path $Root 'powershell/Restore.ps1'
$InstallNodeScript = Join-Path $Root 'powershell/InstallNode.ps1'
$InstallCodexScript = Join-Path $Root 'powershell/InstallCodex.ps1'

$Output = "8`n" | & $MainScript | Out-String
Assert-Contains -Haystack $Output -Needle 'Welcome|欢迎' -Message 'PowerShell main menu did not print a welcome banner'
Assert-Contains -Haystack $Output -Needle 'Quick start|一键速通' -Message 'PowerShell main menu should keep the current quick-start label'
Assert-Contains -Haystack $Output -Needle 'Configure endpoint and speed test|配置节点与测速' -Message 'PowerShell main menu should keep the current configure label'
Assert-Contains -Haystack $Output -Needle 'Manual config target|手动添加配置' -Message 'PowerShell main menu should expose the manual target configuration option'

. $CommonScript
. $MainScript
. $ConfigScript
. $RestoreScript

$script:RetryAttemptCount = 0
$script:RetrySleepDelays = New-Object System.Collections.Generic.List[int]
$RetryValue = Invoke-WithBackoffRetry -Action 'test action' -Operation {
    $script:RetryAttemptCount += 1
    if ($script:RetryAttemptCount -lt 4) {
        throw "transient-$($script:RetryAttemptCount)"
    }
    return 'retry-success'
} -SleepAction {
    param([int]$Seconds)
    [void]$script:RetrySleepDelays.Add($Seconds)
}
Assert-True -Condition ($RetryValue -eq 'retry-success') -Message 'Invoke-WithBackoffRetry should return the successful value from the final retry'
Assert-True -Condition ($script:RetryAttemptCount -eq 4) -Message 'Invoke-WithBackoffRetry should attempt the operation once plus the three 10/20/30 retries'
Assert-True -Condition (($script:RetrySleepDelays -join ',') -eq '10,20,30') -Message 'Invoke-WithBackoffRetry should use the 10/20/30 second backoff sequence'

$RetryFailureMessage = ''
try {
    Invoke-WithBackoffRetry -Action 'permanent failure' -Operation {
        throw 'still failing'
    } -SleepAction {
        param([int]$Seconds)
    } | Out-Null
} catch {
    $RetryFailureMessage = $_.Exception.Message
}
Assert-Contains -Haystack $RetryFailureMessage -Needle 'permanent failure' -Message 'Invoke-WithBackoffRetry should include the action name in failure messages'
Assert-Contains -Haystack $RetryFailureMessage -Needle '4 attempts' -Message 'Invoke-WithBackoffRetry should report the full attempt count in failure messages'
Assert-Contains -Haystack $RetryFailureMessage -Needle 'still failing' -Message 'Invoke-WithBackoffRetry should preserve the final underlying error'

$ExistingConfig = @"
model = "old-model"
endpoint = "https://old.example.invalid"
other = "keep-me"

[profiles.dev]
model = "nested-model"
"@
$RenderedConfig = Render-ConfigToml -Existing $ExistingConfig -Model 'gpt-5.4' -Endpoint 'https://api.openai.com/v1'
Assert-Contains -Haystack $RenderedConfig -Needle 'model = "gpt-5.4"' -Message 'Render-ConfigToml should upsert the top-level model'
Assert-Contains -Haystack $RenderedConfig -Needle 'endpoint = "https://api\.openai\.com/v1"' -Message 'Render-ConfigToml should upsert the top-level endpoint'
Assert-Contains -Haystack $RenderedConfig -Needle 'other = "keep-me"' -Message 'Render-ConfigToml should preserve unrelated top-level keys'
Assert-Contains -Haystack $RenderedConfig -Needle '\[profiles\.dev\]' -Message 'Render-ConfigToml should preserve nested sections'
Assert-Contains -Haystack $RenderedConfig -Needle 'nested-model' -Message 'Render-ConfigToml should preserve nested values'

$ProxyConfig = @"
model = "old-model"
endpoint = "https://old.example.invalid"
model_provider = "yunyi"
other = "keep-me"

[model_providers.yunyi]
base_url = "http://127.0.0.1:15721/v1"
experimental_bearer_token = "secret"

[features]
multi_agent = true
"@
$RenderedProxyConfig = Render-ConfigToml -Existing $ProxyConfig -Model 'gpt-5.4' -Endpoint 'https://api.openai.com/v1'
Assert-Contains -Haystack $RenderedProxyConfig -Needle 'other = "keep-me"' -Message 'Render-ConfigToml should preserve unrelated keys while sanitizing old proxy config'
Assert-Contains -Haystack $RenderedProxyConfig -Needle '\[features\]' -Message 'Render-ConfigToml should preserve unrelated tables while sanitizing old proxy config'
if ($RenderedProxyConfig -match 'model_provider = "yunyi"') {
    throw 'Render-ConfigToml should remove stale top-level model_provider when switching to direct endpoint mode'
}
if ($RenderedProxyConfig -match '\[model_providers\.yunyi\]') {
    throw 'Render-ConfigToml should remove stale yunyi provider block when switching to direct endpoint mode'
}
if ($RenderedProxyConfig -match '127\.0\.0\.1:15721') {
    throw 'Render-ConfigToml should remove the stale localhost yunyi endpoint when switching to direct endpoint mode'
}

$CustomProviderConfig = @"
model = "old-model"
endpoint = "https://old.example.invalid"
model_provider = "acme"
other = "keep-me"

[model_providers.acme]
base_url = "https://acme.example/v1"
api_style = "custom"
"@
$RenderedCustomProviderConfig = Render-ConfigToml -Existing $CustomProviderConfig -Model 'gpt-5.4' -Endpoint 'https://api.openai.com/v1'
Assert-Contains -Haystack $RenderedCustomProviderConfig -Needle 'model_provider = "acme"' -Message 'Render-ConfigToml should preserve user-defined model_provider values'
Assert-Contains -Haystack $RenderedCustomProviderConfig -Needle '\[model_providers\.acme\]' -Message 'Render-ConfigToml should preserve user-defined provider tables'
Assert-Contains -Haystack $RenderedCustomProviderConfig -Needle 'base_url = "https://acme\.example/v1"' -Message 'Render-ConfigToml should preserve user-defined provider base_url values'

$CustomYunyiConfig = @"
model = "old-model"
endpoint = "https://old.example.invalid"
model_provider = "yunyi"
other = "keep-me"

[model_providers.yunyi]
base_url = "https://user-managed.example/v1"
api_style = "custom"
"@
$RenderedCustomYunyiConfig = Render-ConfigToml -Existing $CustomYunyiConfig -Model 'gpt-5.4' -Endpoint 'https://api.openai.com/v1'
Assert-Contains -Haystack $RenderedCustomYunyiConfig -Needle 'model_provider = "yunyi"' -Message 'Render-ConfigToml should preserve non-stale user-defined yunyi providers'
Assert-Contains -Haystack $RenderedCustomYunyiConfig -Needle 'base_url = "https://user-managed\.example/v1"' -Message 'Render-ConfigToml should preserve non-stale yunyi provider endpoints'

$RenderedAuth = Render-AuthJson -Existing '{"apiKey":"old","token":"old","extra":1,"auth_mode":"chatgpt","OPENAI_API_KEY":"PROXY_MANAGED","tokens":{"access_token":"old"}}' -ApiKey 'new-key'
Assert-Contains -Haystack $RenderedAuth -Needle '"apiKey":"new-key"' -Message 'Render-AuthJson should update apiKey'
Assert-Contains -Haystack $RenderedAuth -Needle '"token":"new-key"' -Message 'Render-AuthJson should mirror token only when token already exists'
Assert-Contains -Haystack $RenderedAuth -Needle '"extra":1' -Message 'Render-AuthJson should preserve unrelated keys'
Assert-Contains -Haystack $RenderedAuth -Needle '"auth_mode":"apikey"' -Message 'Render-AuthJson should switch auth_mode to apikey when an API key is provided'
if ($RenderedAuth -match '"OPENAI_API_KEY"') {
    throw 'Render-AuthJson should remove stale OPENAI_API_KEY when switching to API key auth'
}
if ($RenderedAuth -match '"tokens"') {
    throw 'Render-AuthJson should remove stale chatgpt token payloads when switching to API key auth'
}

$RenderedCustomAuth = Render-AuthJson -Existing '{"apiKey":"old","token":"keep-token","extra":1,"auth_mode":"custom-service","OPENAI_API_KEY":"user-managed","tokens":{"custom":1}}' -ApiKey 'new-key'
Assert-Contains -Haystack $RenderedCustomAuth -Needle '"apiKey":"new-key"' -Message 'Render-AuthJson should still update apiKey for custom auth payloads'
Assert-Contains -Haystack $RenderedCustomAuth -Needle '"token":"keep-token"' -Message 'Render-AuthJson should preserve custom token values when the payload is not our stale chatgpt session'
Assert-Contains -Haystack $RenderedCustomAuth -Needle '"auth_mode":"custom-service"' -Message 'Render-AuthJson should preserve custom auth_mode values'
Assert-Contains -Haystack $RenderedCustomAuth -Needle '"OPENAI_API_KEY":"user-managed"' -Message 'Render-AuthJson should preserve custom OPENAI_API_KEY values'
Assert-Contains -Haystack $RenderedCustomAuth -Needle '"tokens":{"custom":1}' -Message 'Render-AuthJson should preserve custom token payloads'

$RenderedAuthWithoutToken = Render-AuthJson -Existing '{"apiKey":"old","extra":1}' -ApiKey 'new-key'
if ($RenderedAuthWithoutToken -match '"token":') {
    throw 'Render-AuthJson should not add token when it was not already present'
}
if ($RenderedAuthWithoutToken -match '"auth_mode":') {
    throw 'Render-AuthJson should not add auth_mode to otherwise custom payloads'
}

$MalformedRejected = $false
try {
    Render-AuthJson -Existing '{"apiKey":' -ApiKey 'x' | Out-Null
} catch {
    $MalformedRejected = $true
}
Assert-True -Condition $MalformedRejected -Message 'Render-AuthJson should reject malformed JSON input'

$WriteWorkspace = Join-Path ([IO.Path]::GetTempPath()) ("codex-ps-write-smoke-{0}" -f [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $WriteWorkspace -Force | Out-Null
try {
    $CodexDir = Join-Path $WriteWorkspace '.codex'
    New-Item -ItemType Directory -Path $CodexDir -Force | Out-Null
    Set-Content -LiteralPath (Join-Path $CodexDir 'config.toml') -Value @"
model = "before-model"
endpoint = "https://before.example.invalid"
other = "persist"
"@ -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $CodexDir 'auth.json') -Value '{"apiKey":"before","token":"before","extra":"persist"}' -Encoding UTF8

    $script:WriteFailed = $false
    Invoke-WithSimulatedCopyFailure -FailDestinationPattern 'auth\.json$' -Body {
        try {
            Write-CodexConfig -CodexDir $CodexDir -Model 'after-model' -Endpoint 'https://after.example.invalid' -ApiKey 'after-key' | Out-Null
        } catch {
            $script:WriteFailed = $true
        }
    }

    Assert-True -Condition $script:WriteFailed -Message 'Write-CodexConfig smoke test should hit the simulated failure path'
    Assert-Contains -Haystack (Get-Content -LiteralPath (Join-Path $CodexDir 'config.toml') -Raw) -Needle 'before-model' -Message 'Write-CodexConfig should roll back config.toml on mid-write failure'
    Assert-Contains -Haystack (Get-Content -LiteralPath (Join-Path $CodexDir 'auth.json') -Raw) -Needle '"apiKey":"before"' -Message 'Write-CodexConfig should roll back auth.json on mid-write failure'
} finally {
    Remove-Item -LiteralPath $WriteWorkspace -Recurse -Force -ErrorAction SilentlyContinue
}

$RestoreWorkspace = Join-Path ([IO.Path]::GetTempPath()) ("codex-ps-restore-smoke-{0}" -f [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $RestoreWorkspace -Force | Out-Null
try {
    $RestoreCodexDir = Join-Path $RestoreWorkspace '.codex'
    $BackupDir = Join-Path $RestoreWorkspace 'backup'
    New-Item -ItemType Directory -Path $RestoreCodexDir -Force | Out-Null
    New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null

    Set-Content -LiteralPath (Join-Path $RestoreCodexDir 'config.toml') -Value 'model = "current-model"' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $RestoreCodexDir 'auth.json') -Value '{"apiKey":"current-key"}' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $BackupDir 'config.toml') -Value 'model = "restored-model"' -Encoding UTF8
    Set-Content -LiteralPath (Join-Path $BackupDir 'auth.json') -Value '{"apiKey":"restored-key"}' -Encoding UTF8

    $script:RestoreFailed = $false
    Invoke-WithSimulatedCopyFailure -FailDestinationPattern 'auth\.json$' -Body {
        try {
            Restore-CodexBackup -BackupPath $BackupDir -CodexDir $RestoreCodexDir | Out-Null
        } catch {
            $script:RestoreFailed = $true
        }
    }

    Assert-True -Condition $script:RestoreFailed -Message 'Restore-CodexBackup smoke test should hit the simulated failure path'
    Assert-Contains -Haystack (Get-Content -LiteralPath (Join-Path $RestoreCodexDir 'config.toml') -Raw) -Needle 'current-model' -Message 'Restore-CodexBackup should roll back config.toml on mid-restore failure'
    Assert-Contains -Haystack (Get-Content -LiteralPath (Join-Path $RestoreCodexDir 'auth.json') -Raw) -Needle '"apiKey":"current-key"' -Message 'Restore-CodexBackup should roll back auth.json on mid-restore failure'
} finally {
    Remove-Item -LiteralPath $RestoreWorkspace -Recurse -Force -ErrorAction SilentlyContinue
}

$MainSource = Get-Content -LiteralPath $MainScript -Raw
$InstallNodeSource = Get-Content -LiteralPath $InstallNodeScript -Raw
$InstallCodexSource = Get-Content -LiteralPath $InstallCodexScript -Raw
$RestoreSource = Get-Content -LiteralPath $RestoreScript -Raw

Assert-Contains -Haystack $RestoreSource -Needle 'Restore-TransactionalSnapshot' -Message 'Restore-CodexBackup should use transactional rollback helper'

$FirstConfirmationIndex = $MainSource.IndexOf('Restore will overwrite local config/auth files. Continue? [y/N]')
$SecondConfirmationIndex = $MainSource.IndexOf('Type RESTORE to confirm restore')
$RestoreHelperIndex = $MainSource.IndexOf('Restore-CodexBackup -BackupPath')
Assert-True -Condition ($FirstConfirmationIndex -ge 0) -Message 'Main.ps1 should include the first restore confirmation prompt'
Assert-True -Condition ($SecondConfirmationIndex -ge 0) -Message 'Main.ps1 should include the second restore confirmation prompt'
Assert-True -Condition ($RestoreHelperIndex -gt $SecondConfirmationIndex) -Message 'Main.ps1 should only call Restore-CodexBackup after the second confirmation'

Assert-Contains -Haystack $InstallNodeSource -Needle "GetEnvironmentVariable\('Path', 'Machine'\)" -Message 'InstallNode.ps1 should refresh PATH from the Machine scope'
Assert-Contains -Haystack $InstallNodeSource -Needle "GetEnvironmentVariable\('Path', 'User'\)" -Message 'InstallNode.ps1 should refresh PATH from the User scope'
Assert-Contains -Haystack $InstallNodeSource -Needle 'Update-ProcessPathFromWindowsEnvironment' -Message 'InstallNode.ps1 should define PATH refresh helper'
Assert-Contains -Haystack $InstallNodeSource -Needle 'Invoke-WithBackoffRetry' -Message 'InstallNode.ps1 should use the shared retry helper for package-manager installs'
Assert-Contains -Haystack $InstallCodexSource -Needle 'Update-ProcessPathFromWindowsEnvironment' -Message 'InstallCodex.ps1 should use PATH refresh after npm install'
Assert-Contains -Haystack $InstallCodexSource -Needle 'NPM_CONFIG_PREFIX' -Message 'InstallCodex.ps1 should manage an npm prefix root'
Assert-Contains -Haystack $InstallCodexSource -Needle '\"\$\(\$env:NPM_CONFIG_PREFIX\);\$\(\$env:Path\)\"' -Message 'InstallCodex.ps1 should add the npm prefix root to PATH'
Assert-Contains -Haystack $InstallCodexSource -Needle 'Get-CodexRegistryCandidates' -Message 'InstallCodex.ps1 should define a helper for ordered registry candidates'
Assert-Contains -Haystack $InstallCodexSource -Needle 'registry\.npmjs\.org' -Message 'InstallCodex.ps1 should keep the npmjs registry candidate'
Assert-Contains -Haystack $InstallCodexSource -Needle 'registry\.npmmirror\.com' -Message 'InstallCodex.ps1 should keep the npmmirror registry candidate'
Assert-Contains -Haystack $InstallCodexSource -Needle 'mirrors\.cloud\.tencent\.com/npm' -Message 'InstallCodex.ps1 should add a third China-friendly registry fallback candidate'
Assert-Contains -Haystack $InstallCodexSource -Needle 'Invoke-WithBackoffRetry' -Message 'InstallCodex.ps1 should retry npm installs through the shared backoff helper'
Assert-Contains -Haystack $InstallCodexSource -Needle 'Please check network access, npm proxy settings, or registry availability and retry\.' -Message 'InstallCodex.ps1 should surface a user-understandable registry failure message'
if ($InstallCodexSource -match "Join-Path \$env:NPM_CONFIG_PREFIX 'bin'") {
    throw 'InstallCodex.ps1 should not add prefix\\bin to PATH on Windows'
}

$CatalogPath = Get-EndpointCatalogPath
Assert-True -Condition (Test-Path -LiteralPath $CatalogPath -PathType Leaf) -Message 'Endpoint catalog path should resolve to an existing file'
Assert-Contains -Haystack $CatalogPath -Needle 'scripts[/\\]data[/\\]built_in_nodes\.json$' -Message 'Endpoint catalog path should point at scripts/data/built_in_nodes.json'

$Catalog = Get-EndpointCatalog
Assert-True -Condition ($Catalog.Count -ge 1) -Message 'Get-EndpointCatalog should load at least one built-in endpoint'

$DefaultEndpoint = Select-DefaultEndpointRecord -Catalog $Catalog
Assert-True -Condition ([bool]$DefaultEndpoint.isDefault) -Message 'Select-DefaultEndpointRecord should choose the default endpoint first'
Assert-True -Condition ([string]$DefaultEndpoint.id -eq 'primary') -Message 'The current built-in default endpoint should be the primary node'

$RegistryCandidates = Get-CodexRegistryCandidates
Assert-True -Condition ($RegistryCandidates.Count -eq 3) -Message 'Get-CodexRegistryCandidates should return three ordered registry fallbacks'
Assert-True -Condition ($RegistryCandidates[0] -eq 'https://registry.npmjs.org') -Message 'The primary Codex registry should be npmjs'
Assert-True -Condition ($RegistryCandidates[2] -eq 'https://mirrors.cloud.tencent.com/npm') -Message 'The third Codex registry fallback should be Tencent npm mirror'

$ProbeUrl = Get-EndpointProbeUri -EndpointRecord $DefaultEndpoint
Assert-True -Condition ($ProbeUrl -eq 'https://dev.leapmotor.work/ai_api/v1/models') -Message 'Get-EndpointProbeUri should combine baseURL and healthcheckPath correctly'

Assert-True -Condition (Test-EndpointStatusIsSuccess -StatusCode 200) -Message '2xx status codes should be classified as success'
Assert-True -Condition (Test-EndpointStatusIsSuccess -StatusCode 302) -Message '3xx status codes should be classified as success'
Assert-True -Condition (Test-EndpointStatusIsSuccess -StatusCode 401) -Message 'Auth-required endpoint responses should be classified as reachable'
Assert-True -Condition (-not (Test-EndpointStatusIsSuccess -StatusCode 199)) -Message 'Status codes below 200 should not be classified as success'
Assert-True -Condition (-not (Test-EndpointStatusIsSuccess -StatusCode 400)) -Message '4xx status codes should not be classified as success'

$SyntheticResults = @(
    [pscustomobject]@{
        id        = 'slow-ok'
        name      = 'Slow OK'
        baseUrl   = 'https://slow.example.invalid'
        ok        = $true
        status    = '200'
        latencyMs = 180
        priority  = 10
        isDefault = $false
    },
    [pscustomobject]@{
        id        = 'fast-ok'
        name      = 'Fast OK'
        baseUrl   = 'https://fast.example.invalid'
        ok        = $true
        status    = '200'
        latencyMs = 60
        priority  = 1
        isDefault = $false
    },
    [pscustomobject]@{
        id        = 'default-down'
        name      = 'Default Down'
        baseUrl   = 'https://default.example.invalid'
        ok        = $false
        status    = 'network-error'
        latencyMs = 0
        priority  = 999
        isDefault = $true
    }
)

$SortedResults = @(Sort-EndpointTestResults -Results $SyntheticResults)
Assert-True -Condition ($SortedResults[0].id -eq 'fast-ok') -Message 'Sort-EndpointTestResults should rank reachable low-latency endpoints first'
Assert-True -Condition ($SortedResults[2].id -eq 'default-down') -Message 'Sort-EndpointTestResults should place unreachable endpoints after reachable ones'

$RecommendedEndpoint = Get-RecommendedEndpointResult -Results $SyntheticResults
Assert-True -Condition ($RecommendedEndpoint.id -eq 'fast-ok') -Message 'Get-RecommendedEndpointResult should return the best ranked endpoint'

$FallbackBaseUrls = Get-OrderedEndpointFallbackBaseUrls -Results $SyntheticResults
Assert-True -Condition (($FallbackBaseUrls -join ',') -eq 'https://fast.example.invalid,https://slow.example.invalid,https://default.example.invalid') -Message 'Get-OrderedEndpointFallbackBaseUrls should preserve the sorted fallback order'

$SummaryLines = @(Format-EndpointTestSummary -Results $SyntheticResults)
Assert-Contains -Haystack ($SummaryLines -join "`n") -Needle 'Recommended endpoint: https://fast\.example\.invalid' -Message 'Format-EndpointTestSummary should print the recommended endpoint line'
Assert-Contains -Haystack ($SummaryLines -join "`n") -Needle '\[OK\] Fast OK' -Message 'Format-EndpointTestSummary should print sorted endpoint result lines'

$CodexImportUrl = Get-CcSwitchImportUrl -Model 'gpt-5.4' -Endpoint 'https://gateway.example.invalid' -ApiKey 'pwsh-key' -App 'codex'
Assert-Contains -Haystack $CodexImportUrl -Needle '^ccswitch://v1/import\?' -Message 'Get-CcSwitchImportUrl should use the official CCS deep-link entrypoint'
Assert-Contains -Haystack $CodexImportUrl -Needle 'app=codex' -Message 'Get-CcSwitchImportUrl should declare the codex app explicitly'
Assert-Contains -Haystack $CodexImportUrl -Needle 'endpoint=https%3A%2F%2Fgateway\.example\.invalid%2Fv1' -Message 'Get-CcSwitchImportUrl should append /v1 for Codex endpoints'
Assert-Contains -Haystack $CodexImportUrl -Needle 'apiKey=pwsh-key' -Message 'Get-CcSwitchImportUrl should pass the API key directly'
Assert-Contains -Haystack $CodexImportUrl -Needle 'name=Codex%20%E9%85%8D%E7%BD%AE%E5%8A%A9%E6%89%8B%20-%20gateway\.example\.invalid' -Message 'Get-CcSwitchImportUrl should use the localized Codex provider name'
if ($CodexImportUrl -match '(^|[?&])config=') {
    throw 'Get-CcSwitchImportUrl should no longer emit the legacy Base64 config payload'
}
if ($CodexImportUrl -match '(^|[?&])base_url=') {
    throw 'Get-CcSwitchImportUrl should no longer emit the legacy base_url field'
}
if ($CodexImportUrl -match '(^|[?&])api_key=') {
    throw 'Get-CcSwitchImportUrl should no longer emit the legacy api_key field'
}

$ClaudeImportUrl = Get-CcSwitchImportUrl -Model 'claude-3-7-sonnet' -Endpoint 'https://claude.example.invalid/base' -ApiKey 'claude-key' -App 'claude'
Assert-Contains -Haystack $ClaudeImportUrl -Needle 'app=claude' -Message 'Get-CcSwitchImportUrl should declare the claude app explicitly'
Assert-Contains -Haystack $ClaudeImportUrl -Needle 'endpoint=https%3A%2F%2Fclaude\.example\.invalid%2Fbase' -Message 'Get-CcSwitchImportUrl should keep Claude endpoints unchanged'
Assert-Contains -Haystack $ClaudeImportUrl -Needle 'name=Claude%20%E9%85%8D%E7%BD%AE%E5%8A%A9%E6%89%8B%20-%20claude\.example\.invalid' -Message 'Get-CcSwitchImportUrl should use the localized Claude provider name'
if ($ClaudeImportUrl -match '%2Fv1') {
    throw 'Get-CcSwitchImportUrl should not append /v1 for Claude imports'
}

$SiteSource = Get-Content -LiteralPath (Join-Path $Root 'deploy/site/index.html') -Raw
Assert-Contains -Haystack $SiteSource -Needle 'buildCcSwitchImportUrl' -Message 'The hosted help page should include a CCS deep-link builder'
Assert-Contains -Haystack $SiteSource -Needle 'value="codex"' -Message 'The hosted help page should offer Codex imports'
Assert-Contains -Haystack $SiteSource -Needle 'value="claude"' -Message 'The hosted help page should offer Claude imports'
Assert-Contains -Haystack $SiteSource -Needle '导入到 CCS' -Message 'The hosted help page should expose the CCS import CTA'

Assert-Contains -Haystack $MainSource -Needle 'Test-EndpointCatalog' -Message 'Main.ps1 should probe the full endpoint catalog instead of a single default node'
Assert-Contains -Haystack $MainSource -Needle 'Invoke-EndpointProbeWithBackoff' -Message 'Main.ps1 should retry endpoint probes with the 10/20/30 backoff sequence'
Assert-Contains -Haystack $MainSource -Needle 'Get-OrderedEndpointFallbackBaseUrls' -Message 'Main.ps1 should expose a helper for ordered endpoint fallback configuration'
Assert-Contains -Haystack $MainSource -Needle 'Format-EndpointTestSummary' -Message 'Main.ps1 should format sorted endpoint test output through a helper'
