$ErrorActionPreference = 'Stop'

$BaseUrl = if ($env:CODEX_CONFIG_BASE_URL) { $env:CODEX_CONFIG_BASE_URL } else { 'https://dev.leapmotor.work/codex-configurator' }
$InstallRoot = if ($env:CODEX_CONFIG_INSTALL_ROOT) { $env:CODEX_CONFIG_INSTALL_ROOT } else { Join-Path $HOME '.codex-configurator-installer/Codex Configurator' }
$TempRoot = Join-Path ([IO.Path]::GetTempPath()) ("codex-configurator-bootstrap-{0}" -f [guid]::NewGuid().ToString('N'))
$ArchivePath = Join-Path $TempRoot 'codex-configurator.zip'
$ExtractRoot = Join-Path $TempRoot 'extracted'

try {
    New-Item -ItemType Directory -Path $ExtractRoot -Force | Out-Null
    New-Item -ItemType Directory -Path (Split-Path -Parent $InstallRoot) -Force | Out-Null

    Write-Output 'Bootstrap ready'
    Write-Output ("Package source: {0}/assets/codex-configurator.zip" -f $BaseUrl.TrimEnd('/'))

    Invoke-WebRequest -Uri ("{0}/assets/codex-configurator.zip" -f $BaseUrl.TrimEnd('/')) -OutFile $ArchivePath
    Expand-Archive -LiteralPath $ArchivePath -DestinationPath $ExtractRoot -Force

    if (Test-Path -LiteralPath $InstallRoot) {
        Remove-Item -LiteralPath $InstallRoot -Recurse -Force
    }

    Move-Item -LiteralPath (Join-Path $ExtractRoot 'Codex Configurator') -Destination $InstallRoot

    & (Join-Path $InstallRoot 'bootstrap/install.ps1') @args
} finally {
    Remove-Item -LiteralPath $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
}
