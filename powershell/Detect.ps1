function Test-CommandPresent {
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Get-CodexDirState {
    param(
        [string]$CodexDir = $(if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' })
    )

    if (Test-Path -LiteralPath $CodexDir -PathType Container) {
        return 'present'
    }
    return 'missing'
}

function Get-EnvironmentSummary {
    $os = if ($PSVersionTable.OS) {
        $PSVersionTable.OS
    } elseif ($env:OS) {
        $env:OS
    } else {
        'unknown'
    }

    $arch = if ($env:PROCESSOR_ARCHITECTURE) { $env:PROCESSOR_ARCHITECTURE } else { 'unknown' }
    $shellName = if ($PSVersionTable.PSEdition -eq 'Core') { 'pwsh' } else { 'powershell' }

    [pscustomobject]@{
        os        = $os
        arch      = $arch
        shell     = $shellName
        codex     = if (Test-CommandPresent -Name 'codex') { 'present' } else { 'missing' }
        node      = if (Test-CommandPresent -Name 'node') { 'present' } else { 'missing' }
        npm       = if (Test-CommandPresent -Name 'npm') { 'present' } else { 'missing' }
        codex_dir = Get-CodexDirState
        ccswitch  = if (Test-Path -LiteralPath (Join-Path $HOME '.cc-switch') -PathType Container) { 'present' } else { 'missing' }
    }
}
