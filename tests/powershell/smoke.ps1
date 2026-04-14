$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Output = "8`n" | & (Join-Path $Root 'powershell/Main.ps1') | Out-String

if ($Output -notmatch 'Welcome|欢迎') {
    throw 'PowerShell main menu did not print a welcome banner'
}

. (Join-Path $Root 'powershell/Config.ps1')

$ExistingConfig = @"
model = "old-model"
endpoint = "https://old.example.invalid"
other = "keep-me"

[profiles.dev]
model = "nested-model"
"@
$RenderedConfig = Render-ConfigToml -Existing $ExistingConfig -Model 'gpt-5.4' -Endpoint 'https://api.openai.com/v1'
if ($RenderedConfig -notmatch 'model = "gpt-5.4"') {
    throw 'Render-ConfigToml should upsert the top-level model'
}
if ($RenderedConfig -notmatch 'endpoint = "https://api\.openai\.com/v1"') {
    throw 'Render-ConfigToml should upsert the top-level endpoint'
}
if ($RenderedConfig -notmatch 'other = "keep-me"') {
    throw 'Render-ConfigToml should preserve unrelated top-level keys'
}
if ($RenderedConfig -notmatch '\[profiles\.dev\]') {
    throw 'Render-ConfigToml should preserve nested sections'
}
if ($RenderedConfig -notmatch 'nested-model') {
    throw 'Render-ConfigToml should preserve nested values'
}

$RenderedAuth = Render-AuthJson -Existing '{"apiKey":"old","token":"old","extra":1}' -ApiKey 'new-key'
if ($RenderedAuth -notmatch '"apiKey":"new-key"') {
    throw 'Render-AuthJson should update apiKey'
}
if ($RenderedAuth -notmatch '"token":"new-key"') {
    throw 'Render-AuthJson should mirror token only when token already exists'
}
if ($RenderedAuth -notmatch '"extra":1') {
    throw 'Render-AuthJson should preserve unrelated keys'
}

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

if (-not $MalformedRejected) {
    throw 'Render-AuthJson should reject malformed JSON input'
}
