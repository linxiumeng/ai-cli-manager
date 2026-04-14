$Script:StateRoot = Join-Path $HOME '.codex-configurator'
$Script:StateFile = Join-Path $Script:StateRoot 'state.json'
$Script:CurrentLanguage = 'en_US'
$Script:Messages = @{}

function Get-DefaultLanguage {
    $locale = $env:LC_ALL
    if ([string]::IsNullOrWhiteSpace($locale)) {
        $locale = $env:LANG
    }
    if ([string]::IsNullOrWhiteSpace($locale)) {
        $locale = 'en_US'
    }

    if ($locale -like 'zh*' -or $locale -match 'CN') {
        return 'zh_CN'
    }
    return 'en_US'
}

function Set-Language {
    param(
        [string]$Language
    )

    $resolved = if ($Language -eq 'zh_CN') { 'zh_CN' } else { 'en_US' }
    $Script:CurrentLanguage = $resolved

    if ($resolved -eq 'zh_CN') {
        $Script:Messages = @{
            WELCOME       = '欢迎使用 Codex Configurator'
            MENU_INSTALL  = '安装 Codex'
            MENU_CONFIG   = '配置模型与节点'
            MENU_TEST     = '测试节点连接'
            MENU_BACKUP   = '备份当前配置'
            MENU_RESTORE  = '恢复历史备份'
            MENU_LANGUAGE = '切换语言'
            MENU_ENV      = '检测当前环境'
            MENU_EXIT     = '退出'
            PROMPT_SELECT = '请选择一个选项'
        }
    } else {
        $Script:Messages = @{
            WELCOME       = 'Welcome to Codex Configurator'
            MENU_INSTALL  = 'Install Codex'
            MENU_CONFIG   = 'Configure model and endpoint'
            MENU_TEST     = 'Test endpoint connectivity'
            MENU_BACKUP   = 'Backup current config'
            MENU_RESTORE  = 'Restore backup'
            MENU_LANGUAGE = 'Switch language'
            MENU_ENV      = 'Check environment'
            MENU_EXIT     = 'Exit'
            PROMPT_SELECT = 'Select an option'
        }
    }
}

function Get-Message {
    param(
        [Parameter(Mandatory)]
        [string]$Key
    )

    if ($Script:Messages.ContainsKey($Key)) {
        return [string]$Script:Messages[$Key]
    }
    return $Key
}

function Ensure-StateRoot {
    if (-not (Test-Path -LiteralPath $Script:StateRoot -PathType Container)) {
        New-Item -ItemType Directory -Path $Script:StateRoot -Force | Out-Null
    }
}

function Get-SavedLanguage {
    if (-not (Test-Path -LiteralPath $Script:StateFile -PathType Leaf)) {
        return $null
    }

    try {
        $state = Get-Content -LiteralPath $Script:StateFile -Raw | ConvertFrom-Json
        if ($state -and $state.PSObject.Properties.Name -contains 'language') {
            $saved = [string]$state.language
            if ($saved -in @('en_US', 'zh_CN')) {
                return $saved
            }
        }
    } catch {
        return $null
    }

    return $null
}

function Save-LanguagePreference {
    param(
        [string]$Language = $Script:CurrentLanguage
    )

    if ($Language -notin @('en_US', 'zh_CN')) {
        $Language = Get-DefaultLanguage
    }

    Ensure-StateRoot

    $state = @{}
    if (Test-Path -LiteralPath $Script:StateFile -PathType Leaf) {
        try {
            $loaded = Get-Content -LiteralPath $Script:StateFile -Raw | ConvertFrom-Json
            if ($loaded) {
                foreach ($property in $loaded.PSObject.Properties) {
                    $state[$property.Name] = $property.Value
                }
            }
        } catch {
            $state = @{}
        }
    }

    $state['language'] = $Language
    $state | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $Script:StateFile -Encoding UTF8
}

function Initialize-Language {
    $saved = Get-SavedLanguage
    if ($saved) {
        Set-Language -Language $saved
        return
    }

    Set-Language -Language (Get-DefaultLanguage)
}
