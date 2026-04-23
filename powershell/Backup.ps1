function Get-UtcTimestamp {
    return (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
}

function New-CodexBackup {
    param(
        [string]$CodexDir = $(if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }),
        [string]$Reason = 'manual',
        [string]$BackupRoot = (Join-Path $HOME '.codex-configurator/backups')
    )

    New-Item -ItemType Directory -Force -Path $BackupRoot | Out-Null
    $suffix = [Guid]::NewGuid().ToString('N').Substring(0, 6).ToUpperInvariant()
    $backupDir = Join-Path $BackupRoot ("{0}-{1}" -f (Get-UtcTimestamp), $suffix)
    New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

    $configPath = Join-Path $CodexDir 'config.toml'
    $authPath = Join-Path $CodexDir 'auth.json'
    if (Test-Path -LiteralPath $configPath -PathType Leaf) {
        Copy-Item -LiteralPath $configPath -Destination (Join-Path $backupDir 'config.toml')
    }
    if (Test-Path -LiteralPath $authPath -PathType Leaf) {
        Copy-Item -LiteralPath $authPath -Destination (Join-Path $backupDir 'auth.json')
    }

    @{
        reason       = $Reason
        createdAtUtc = (Get-Date).ToUniversalTime().ToString('o')
    } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $backupDir 'backup.json') -Encoding UTF8

    return $backupDir
}

function Get-CodexBackups {
    param(
        [string]$BackupRoot = (Join-Path $HOME '.codex-configurator/backups')
    )

    if (-not (Test-Path -LiteralPath $BackupRoot -PathType Container)) {
        return @()
    }

    return (Get-ChildItem -LiteralPath $BackupRoot -Directory | Sort-Object Name -Descending | Select-Object -ExpandProperty FullName)
}

function Format-BackupTimestamp {
    param(
        [Parameter(Mandatory)]
        [string]$BackupPath
    )

    $name = Split-Path -Leaf $BackupPath
    $raw = ($name -split '-', 2)[0]
    if ($raw -match '^(?<year>\d{4})(?<month>\d{2})(?<day>\d{2})T(?<hour>\d{2})(?<minute>\d{2})(?<second>\d{2})Z$') {
        return "{0}-{1}-{2} {3}:{4}:{5} UTC" -f $Matches.year, $Matches.month, $Matches.day, $Matches.hour, $Matches.minute, $Matches.second
    }
    return 'unknown date'
}
