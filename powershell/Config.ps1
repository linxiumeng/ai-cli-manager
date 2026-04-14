function Render-ConfigToml {
    param(
        [Parameter(Mandatory)]
        [string]$Model,
        [Parameter(Mandatory)]
        [string]$Endpoint
    )

    return "model = `"$Model`"`nendpoint = `"$Endpoint`""
}

function Render-AuthJson {
    param(
        [string]$Existing = '{}',
        [string]$ApiKey
    )

    $document = @{}
    if (-not [string]::IsNullOrWhiteSpace($Existing)) {
        try {
            $loaded = $Existing | ConvertFrom-Json
            if ($loaded) {
                foreach ($property in $loaded.PSObject.Properties) {
                    $document[$property.Name] = $property.Value
                }
            }
        } catch {
            $document = @{}
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($ApiKey)) {
        $document['apiKey'] = $ApiKey
        if ($document.ContainsKey('token')) {
            $document['token'] = $ApiKey
        }
    }

    return ($document | ConvertTo-Json -Compress)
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

    $configContents = Render-ConfigToml -Model $Model -Endpoint $Endpoint
    Set-Content -LiteralPath $configPath -Value $configContents -Encoding UTF8

    $existingAuth = '{}'
    if (Test-Path -LiteralPath $authPath -PathType Leaf) {
        $existingAuth = Get-Content -LiteralPath $authPath -Raw
    }

    $authContents = Render-AuthJson -Existing $existingAuth -ApiKey $ApiKey
    Set-Content -LiteralPath $authPath -Value $authContents -Encoding UTF8

    return [pscustomobject]@{
        configPath = $configPath
        authPath   = $authPath
    }
}
