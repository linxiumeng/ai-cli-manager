. "$PSScriptRoot/Backup.ps1"
. "$PSScriptRoot/Config.ps1"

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

    $configPath = Join-Path $CodexDir 'config.toml'
    $authPath = Join-Path $CodexDir 'auth.json'
    $sourceConfigPath = Join-Path $BackupPath 'config.toml'
    $sourceAuthPath = Join-Path $BackupPath 'auth.json'

    $filesToRestore = @()
    if (Test-Path -LiteralPath $sourceConfigPath -PathType Leaf) {
        $filesToRestore += [pscustomobject]@{ Source = $sourceConfigPath; Target = $configPath; Name = 'config.toml' }
    }
    if (Test-Path -LiteralPath $sourceAuthPath -PathType Leaf) {
        $filesToRestore += [pscustomobject]@{ Source = $sourceAuthPath; Target = $authPath; Name = 'auth.json' }
    }

    if ($filesToRestore.Count -eq 0) {
        throw 'Selected backup contains no restorable files.'
    }

    $tempRoot = New-Item -ItemType Directory -Path ([IO.Path]::Combine([IO.Path]::GetTempPath(), "codex-restore-$([Guid]::NewGuid().ToString('N'))")) -Force

    try {
        $snapshot = Get-TransactionalSnapshot -TempRoot $tempRoot.FullName -Paths @($configPath, $authPath)
        foreach ($targetPath in @($configPath, $authPath)) {
            if ($snapshot[$targetPath].isDirectory) {
                throw "Restore target is a directory: $targetPath"
            }
        }

        foreach ($file in $filesToRestore) {
            Copy-Item -LiteralPath $file.Source -Destination (Join-Path $tempRoot.FullName $file.Name) -Force
        }

        try {
            foreach ($file in $filesToRestore) {
                Copy-Item -LiteralPath (Join-Path $tempRoot.FullName $file.Name) -Destination $file.Target -Force
            }
        } catch {
            Restore-TransactionalSnapshot -Snapshot $snapshot
            throw
        }

        return [pscustomobject]@{
            backupPath = $BackupPath
            files      = ($filesToRestore | Select-Object -ExpandProperty Name)
        }
    } finally {
        Remove-Item -LiteralPath $tempRoot.FullName -Recurse -Force -ErrorAction SilentlyContinue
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
