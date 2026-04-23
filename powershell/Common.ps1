$Script:StateRoot = Join-Path $HOME '.codex-configurator'
$Script:StateFile = Join-Path $Script:StateRoot 'state.json'
$Script:CurrentLanguage = 'en_US'
$Script:Messages = @{}

function Get-RetryTimeouts {
    if ($env:RETRY_TIMEOUTS) {
        $values = @(
            $env:RETRY_TIMEOUTS -split '[,\s;]+' |
                Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
                ForEach-Object { [int]$_ }
        )
        if ($values.Count -gt 0) {
            return $values
        }
    }

    return @(10, 20, 30)
}

function Format-RetryTimeoutSequence {
    param(
        [string]$Separator = '/'
    )

    return ((Get-RetryTimeouts | ForEach-Object { '{0}s' -f $_ }) -join $Separator)
}

function Invoke-WithBackoff {
    param(
        [Parameter(Mandatory)]
        [string]$StageLabel,
        [Parameter(Mandatory)]
        [scriptblock]$Operation,
        [string]$FailureSummary = ''
    )

    $timeouts = @(Get-RetryTimeouts)
    $lastError = $null

    for ($index = 0; $index -lt $timeouts.Count; $index += 1) {
        $timeout = [int]$timeouts[$index]
        $env:RETRY_TIMEOUT_SECONDS = [string]$timeout

        try {
            $result = & $Operation
            Remove-Item Env:\RETRY_TIMEOUT_SECONDS -ErrorAction SilentlyContinue
            return $result
        } catch {
            $lastError = $_
            if ($index -lt ($timeouts.Count - 1)) {
                Write-Warning ('Stage "{0}" did not complete in {1}s. Retrying ({2}/{3})...' -f $StageLabel, $timeout, ($index + 2), $timeouts.Count)
            }
        }
    }

    Remove-Item Env:\RETRY_TIMEOUT_SECONDS -ErrorAction SilentlyContinue

    if ([string]::IsNullOrWhiteSpace($FailureSummary)) {
        $FailureSummary = 'Stage "{0}" failed after {1}.' -f $StageLabel, (Format-RetryTimeoutSequence)
    }
    if ($lastError) {
        throw '{0} {1}' -f $FailureSummary, $lastError.Exception.Message
    }
    throw $FailureSummary
}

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
            WELCOME        = '欢迎使用 Codex Configurator'
            BANNER_TITLE   = 'Codex Configurator Setup Wizard'
            BANNER_SUB     = '脚本优先 | 全平台 | 一键配置'
            BANNER_HINT    = '环境检测、安装、测速、备份、配置一条龙'
            BANNER_FOOTER  = '请选择一个操作，开始配置你的 Codex'
            MENU_QUICK     = '一键速通（新手直接选这个）'
            MENU_ENV       = '检测当前环境'
            MENU_INSTALL   = '安装 Codex（若未安装）'
            MENU_CONFIG    = '配置节点与测速'
            MENU_MANUAL    = '手动添加配置（高级 / cc-switch）'
            MENU_BACKUP    = '备份当前配置'
            MENU_RESTORE   = '恢复历史备份'
            MENU_LANGUAGE  = '切换语言'
            MENU_EXIT      = '退出'
            PROMPT_SELECT  = '请选择一个选项'
            API_KEY_PROMPT = '请填入购买的卡券（API key）：'
            RESTART_NOTICE = '配置已更新，请重启 Codex 以应用新设置。'
            MANUAL_TARGET_PROMPT = '请输入目标配置目录（例如 ~/.codex 或 ~/.cc-switch/你的自定义目录）：'
            MANUAL_TARGET_EMPTY = '未填写目标配置目录，已取消手动添加配置。'
            CCSWITCH_DETECTED = '检测到你已安装 cc-switch。'
            CCSWITCH_QUICK_SCOPE = '一键速通只会修改本地 Codex 配置，不会干涉 cc-switch 的配置。'
            CCSWITCH_QUICK_HINT = '如果你想把配置添加进 cc-switch，请退出一键速通并使用“手动添加配置”。'
            CCSWITCH_QUICK_CONFIRM = '仍然继续一键速通并修改本地 Codex 配置？ [y/N]'
            CCSWITCH_IMPORT_PROMPT = '检测到 cc-switch，可一并唤起并导入当前配置（含 API key）。是否现在导入？ [y/N]'
            CCSWITCH_IMPORT_STARTED = '已唤起 cc-switch，并开始导入当前配置。'
            CCSWITCH_IMPORT_SKIPPED = '已跳过导入 cc-switch。'
            CCSWITCH_IMPORT_FAILED = '唤起 cc-switch 失败，请确认 cc-switch 已安装且已注册协议。'
            CCSWITCH_IMPORT_APIKEY_MISSING = '未填写 API key，暂时无法导入到 cc-switch。'
        }
    } else {
        $Script:Messages = @{
            WELCOME        = 'Welcome to Codex Configurator'
            BANNER_TITLE   = 'Codex Configurator Setup Wizard'
            BANNER_SUB     = 'Script-first | Cross-platform | Fast setup'
            BANNER_HINT    = 'Environment check, install, speed test, backup, and config'
            BANNER_FOOTER  = 'Choose an action to start configuring Codex'
            MENU_QUICK     = 'Quick start (recommended for beginners)'
            MENU_ENV       = 'Check environment'
            MENU_INSTALL   = 'Install Codex (if missing)'
            MENU_CONFIG    = 'Configure endpoint and speed test'
            MENU_MANUAL    = 'Manual config target (advanced / cc-switch)'
            MENU_BACKUP    = 'Backup current config'
            MENU_RESTORE   = 'Restore backup'
            MENU_LANGUAGE  = 'Switch language'
            MENU_EXIT      = 'Exit'
            PROMPT_SELECT  = 'Select an option'
            API_KEY_PROMPT = 'Please paste your purchased API key:'
            RESTART_NOTICE = 'Configuration updated. Please restart Codex to apply the new settings.'
            MANUAL_TARGET_PROMPT = 'Enter the target config directory (for example ~/.codex or ~/.cc-switch/your-custom-dir):'
            MANUAL_TARGET_EMPTY = 'No target config directory was provided. Manual config was cancelled.'
            CCSWITCH_DETECTED = 'cc-switch detected.'
            CCSWITCH_QUICK_SCOPE = 'Quick start will only modify your local Codex config and will not touch your cc-switch config.'
            CCSWITCH_QUICK_HINT = 'If you want to add this config into cc-switch, exit quick start and use Manual config target.'
            CCSWITCH_QUICK_CONFIRM = 'Continue quick start and modify the local Codex config anyway? [y/N]'
            CCSWITCH_IMPORT_PROMPT = 'cc-switch is available. Import the current configuration there too, including the API key? [y/N]'
            CCSWITCH_IMPORT_STARTED = 'cc-switch has been launched and the current configuration is being imported.'
            CCSWITCH_IMPORT_SKIPPED = 'Skipped importing into cc-switch.'
            CCSWITCH_IMPORT_FAILED = 'Failed to launch cc-switch. Make sure it is installed and the protocol is registered.'
            CCSWITCH_IMPORT_APIKEY_MISSING = 'No API key was provided, so cc-switch import was skipped.'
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

function Invoke-WithBackoffRetry {
    param(
        [Parameter(Mandatory)]
        [string]$Action,
        [Parameter(Mandatory)]
        [scriptblock]$Operation,
        [int[]]$RetryDelaysSeconds = @(Get-RetryTimeouts),
        [scriptblock]$SleepAction = {
            param([int]$Seconds)
            Start-Sleep -Seconds $Seconds
        }
    )

    $attempt = 0

    while ($true) {
        $attempt += 1

        try {
            return (& $Operation)
        } catch {
            $lastError = $_.Exception.Message

            if ($attempt -gt $RetryDelaysSeconds.Count) {
                throw "$Action failed after $attempt attempts. Last error: $lastError"
            }

            & $SleepAction $RetryDelaysSeconds[$attempt - 1]
        }
    }
}
