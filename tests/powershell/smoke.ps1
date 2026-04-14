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
$ConfigScript = Join-Path $Root 'powershell/Config.ps1'
$RestoreScript = Join-Path $Root 'powershell/Restore.ps1'
$InstallNodeScript = Join-Path $Root 'powershell/InstallNode.ps1'
$InstallCodexScript = Join-Path $Root 'powershell/InstallCodex.ps1'

$Output = "8`n" | & $MainScript | Out-String
Assert-Contains -Haystack $Output -Needle 'Welcome|欢迎' -Message 'PowerShell main menu did not print a welcome banner'

. $MainScript
. $ConfigScript
. $RestoreScript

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

$RenderedAuth = Render-AuthJson -Existing '{"apiKey":"old","token":"old","extra":1}' -ApiKey 'new-key'
Assert-Contains -Haystack $RenderedAuth -Needle '"apiKey":"new-key"' -Message 'Render-AuthJson should update apiKey'
Assert-Contains -Haystack $RenderedAuth -Needle '"token":"new-key"' -Message 'Render-AuthJson should mirror token only when token already exists'
Assert-Contains -Haystack $RenderedAuth -Needle '"extra":1' -Message 'Render-AuthJson should preserve unrelated keys'

$RenderedAuthWithoutToken = Render-AuthJson -Existing '{"apiKey":"old","extra":1}' -ApiKey 'new-key'
if ($RenderedAuthWithoutToken -match '"token":') {
    throw 'Render-AuthJson should not add token when it was not already present'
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
Assert-Contains -Haystack $InstallCodexSource -Needle 'Update-ProcessPathFromWindowsEnvironment' -Message 'InstallCodex.ps1 should use PATH refresh after npm install'
Assert-Contains -Haystack $InstallCodexSource -Needle 'NPM_CONFIG_PREFIX' -Message 'InstallCodex.ps1 should manage an npm prefix root'
Assert-Contains -Haystack $InstallCodexSource -Needle '\"\$\(\$env:NPM_CONFIG_PREFIX\);\$\(\$env:Path\)\"' -Message 'InstallCodex.ps1 should add the npm prefix root to PATH'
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

$ProbeUrl = Get-EndpointProbeUri -EndpointRecord $DefaultEndpoint
Assert-True -Condition ($ProbeUrl -eq 'https://dev.leapmotor.work/ai_api/v1/health') -Message 'Get-EndpointProbeUri should combine baseURL and healthcheckPath correctly'

Assert-True -Condition (Test-EndpointStatusIsSuccess -StatusCode 200) -Message '2xx status codes should be classified as success'
Assert-True -Condition (Test-EndpointStatusIsSuccess -StatusCode 302) -Message '3xx status codes should be classified as success'
Assert-True -Condition (-not (Test-EndpointStatusIsSuccess -StatusCode 199)) -Message 'Status codes below 200 should not be classified as success'
Assert-True -Condition (-not (Test-EndpointStatusIsSuccess -StatusCode 400)) -Message '4xx status codes should not be classified as success'
