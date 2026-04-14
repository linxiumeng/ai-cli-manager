. "$PSScriptRoot/Backup.ps1"

function Restore-CodexBackup {
    param(
        [Parameter(Mandatory)]
        [string]$BackupPath,
        [string]$CodexDir = $(if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' })
    )

    if (-not (Test-Path -LiteralPath $BackupPath -PathType Container)) {
        throw "Backup path does not exist: $BackupPath"
    }

    New-Item -ItemType Directory -Force -Path $CodexDir | Out-Null

    $restored = @()
    foreach ($file in @('config.toml', 'auth.json')) {
        $source = Join-Path $BackupPath $file
        if (Test-Path -LiteralPath $source -PathType Leaf) {
            Copy-Item -LiteralPath $source -Destination (Join-Path $CodexDir $file) -Force
            $restored += $file
        }
    }

    if ($restored.Count -eq 0) {
        throw 'Selected backup contains no restorable files.'
    }

    return [pscustomobject]@{
        backupPath = $BackupPath
        files      = $restored
    }
}

function Restore-LatestCodexBackup {
    param(
        [string]$CodexDir = $(if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }),
        [string]$BackupRoot = (Join-Path $HOME '.codex-configurator/backups')
    )

    $backups = Get-CodexBackups -BackupRoot $BackupRoot
    if ($backups.Count -eq 0) {
        throw 'No backups found.'
    }

    return (Restore-CodexBackup -BackupPath $backups[0] -CodexDir $CodexDir)
}
