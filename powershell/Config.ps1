function ConvertTo-OrderedHashtable {
    param(
        [Parameter(Mandatory)]
        $Value
    )

    if ($Value -is [System.Collections.IDictionary]) {
        $result = [ordered]@{}
        foreach ($key in $Value.Keys) {
            $result[$key] = ConvertTo-OrderedHashtable -Value $Value[$key]
        }
        return $result
    }

    if ($Value -is [System.Management.Automation.PSCustomObject]) {
        $result = [ordered]@{}
        foreach ($property in $Value.PSObject.Properties) {
            $result[$property.Name] = ConvertTo-OrderedHashtable -Value $property.Value
        }
        return $result
    }

    if ($Value -is [System.Collections.IEnumerable] -and -not ($Value -is [string])) {
        $items = @()
        foreach ($item in $Value) {
            $items += ,(ConvertTo-OrderedHashtable -Value $item)
        }
        return $items
    }

    return $Value
}

function ConvertFrom-JsonObjectStrict {
    param(
        [string]$RawJson = '{}',
        [string]$Context = 'auth.json'
    )

    $normalized = if ([string]::IsNullOrWhiteSpace($RawJson)) { '{}' } else { $RawJson }

    try {
        $parsed = $normalized | ConvertFrom-Json -ErrorAction Stop
    } catch {
        throw "Invalid $Context input"
    }

    if (-not ($parsed -is [System.Collections.IDictionary]) -and -not ($parsed -is [System.Management.Automation.PSCustomObject])) {
        throw "$Context must be a JSON object"
    }

    return (ConvertTo-OrderedHashtable -Value $parsed)
}

function Get-TransactionalSnapshot {
    param(
        [Parameter(Mandatory)]
        [string]$TempRoot,
        [Parameter(Mandatory)]
        [string[]]$Paths
    )

    $snapshot = @{}
    foreach ($path in $Paths) {
        $entry = [ordered]@{
            exists       = $false
            isDirectory  = $false
            backupPath   = $null
        }

        if (Test-Path -LiteralPath $path) {
            if (Test-Path -LiteralPath $path -PathType Container) {
                $entry.isDirectory = $true
            } else {
                $entry.exists = $true
                $backupFile = Join-Path $TempRoot ([IO.Path]::GetFileName($path) + '.bak')
                Copy-Item -LiteralPath $path -Destination $backupFile -Force
                $entry.backupPath = $backupFile
            }
        }

        $snapshot[$path] = [pscustomobject]$entry
    }

    return $snapshot
}

function Restore-TransactionalSnapshot {
    param(
        [Parameter(Mandatory)]
        $Snapshot
    )

    foreach ($path in $Snapshot.Keys) {
        $entry = $Snapshot[$path]

        if ($entry.isDirectory) {
            continue
        }

        if ($entry.exists) {
            Copy-Item -LiteralPath $entry.backupPath -Destination $path -Force
        } else {
            Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
        }
    }
}

function Render-ConfigToml {
    param(
        [string]$Existing = '',
        [Parameter(Mandatory)]
        [string]$Model,
        [Parameter(Mandatory)]
        [string]$Endpoint
    )

    $normalized = if ([string]::IsNullOrEmpty($Existing)) { '' } else { $Existing -replace "`r`n", "`n" }
    $filteredLines = New-Object System.Collections.Generic.List[string]
    $inTable = $false

    foreach ($line in $normalized.Split("`n")) {
        if ($line -match '^[\s]*\[') {
            $inTable = $true
            [void]$filteredLines.Add($line)
            continue
        }

        if (-not $inTable -and $line -match '^[\s]*(model|endpoint)[\s]*=') {
            continue
        }

        [void]$filteredLines.Add($line)
    }

    $renderedLines = New-Object System.Collections.Generic.List[string]
    [void]$renderedLines.Add("model = `"$Model`"")
    [void]$renderedLines.Add("endpoint = `"$Endpoint`"")
    foreach ($line in $filteredLines) {
        if ($renderedLines.Count -eq 2 -and $line -eq '' -and $filteredLines.Count -eq 1) {
            continue
        }
        [void]$renderedLines.Add($line)
    }

    while ($renderedLines.Count -gt 0 -and $renderedLines[$renderedLines.Count - 1] -eq '') {
        $renderedLines.RemoveAt($renderedLines.Count - 1)
    }

    return (($renderedLines -join "`n") + "`n")
}

function Render-AuthJson {
    param(
        [string]$Existing = '{}',
        [string]$ApiKey
    )

    $document = ConvertFrom-JsonObjectStrict -RawJson $Existing -Context 'auth.json'
    $document['apiKey'] = $ApiKey
    if ($document.Contains('token')) {
        $document['token'] = $ApiKey
    }

    return ($document | ConvertTo-Json -Compress -Depth 16)
}

function Write-CodexConfig {
    param(
        [string]$CodexDir = $(if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }),
        [string]$Model = 'gpt-5.4',
        [string]$Endpoint = 'https://api.openai.com/v1',
        [string]$ApiKey
    )

    New-Item -ItemType Directory -Force -Path $CodexDir | Out-Null

    $configPath = Join-Path $CodexDir 'config.toml'
    $authPath = Join-Path $CodexDir 'auth.json'
    $tempRoot = New-Item -ItemType Directory -Path ([IO.Path]::Combine([IO.Path]::GetTempPath(), "codex-config-write-$([Guid]::NewGuid().ToString('N'))")) -Force

    try {
        $snapshot = Get-TransactionalSnapshot -TempRoot $tempRoot.FullName -Paths @($configPath, $authPath)
        foreach ($targetPath in @($configPath, $authPath)) {
            if ($snapshot[$targetPath].isDirectory) {
                throw "Config target is a directory: $targetPath"
            }
        }

        $existingConfig = ''
        if ($snapshot[$configPath].exists) {
            $existingConfig = Get-Content -LiteralPath $configPath -Raw
        }

        $existingAuth = '{}'
        if ($snapshot[$authPath].exists) {
            $existingAuth = Get-Content -LiteralPath $authPath -Raw
        }

        $configContents = Render-ConfigToml -Existing $existingConfig -Model $Model -Endpoint $Endpoint
        $authContents = if ([string]::IsNullOrWhiteSpace($ApiKey)) {
            $existingAuth
        } else {
            Render-AuthJson -Existing $existingAuth -ApiKey $ApiKey
        }

        $stagedConfigPath = Join-Path $tempRoot.FullName 'config.toml.new'
        $stagedAuthPath = Join-Path $tempRoot.FullName 'auth.json.new'
        Set-Content -LiteralPath $stagedConfigPath -Value $configContents -Encoding UTF8
        Set-Content -LiteralPath $stagedAuthPath -Value $authContents -Encoding UTF8

        try {
            Copy-Item -LiteralPath $stagedConfigPath -Destination $configPath -Force
            Copy-Item -LiteralPath $stagedAuthPath -Destination $authPath -Force
        } catch {
            Restore-TransactionalSnapshot -Snapshot $snapshot
            throw
        }

        return [pscustomobject]@{
            configPath = $configPath
            authPath   = $authPath
        }
    } finally {
        Remove-Item -LiteralPath $tempRoot.FullName -Recurse -Force -ErrorAction SilentlyContinue
    }
}
