#Requires -Version 5.1
# Claude Alert installer
#  1. copies the widget to %LOCALAPPDATA%\ClaudeAlert
#  2. adds HTTP hooks to your Claude Code user settings (~/.claude/settings.json), after a backup
#  3. adds "Claude Alert" to Startup and the Start menu, starts it, and sends a test alert

$ErrorActionPreference = 'Stop'

$Port       = 47823
$HookUrl    = 'http://127.0.0.1:' + $Port + '/hook'
$AppDir     = Join-Path $env:LOCALAPPDATA 'ClaudeAlert'
$Here       = Split-Path -Parent $MyInvocation.MyCommand.Path
$MinVersion = [version]'2.1.63'   # first Claude Code version with HTTP hooks
$Events     = @('PermissionRequest', 'PreToolUse', 'PostToolUse', 'Notification',
                'UserPromptSubmit', 'Stop', 'SubagentStop', 'SessionEnd')

function Say([string]$Text, [string]$Color = 'Gray') { Write-Host $Text -ForegroundColor $Color }

function Send-Widget([string]$Path, [string]$Method = 'POST') {
    try {
        $req = [System.Net.HttpWebRequest]::Create('http://127.0.0.1:' + $Port + $Path)
        $req.Method = $Method
        $req.Proxy = $null
        $req.Timeout = 1500
        $req.Headers.Add('X-Claude-Alert', '1')
        if ($Method -eq 'POST') { $req.ContentLength = 0 }
        $resp = $req.GetResponse()
        $code = [int]$resp.StatusCode
        $resp.Close()
        return $code
    } catch { return 0 }
}

function Wait-Widget([int]$Seconds) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        if ((Send-Widget '/' 'GET') -eq 200) { return $true }
        Start-Sleep -Milliseconds 400
    }
    return $false
}

# Re-indent compact JSON with 2 spaces (Windows PowerShell's own JSON formatting is messy).
function Format-Json([string]$Json) {
    $sb = New-Object System.Text.StringBuilder
    $level = 0
    $inString = $false
    $escaped = $false
    $len = $Json.Length
    for ($i = 0; $i -lt $len; $i++) {
        $ch = $Json[$i]
        if ($inString) {
            [void]$sb.Append($ch)
            if ($escaped) { $escaped = $false }
            elseif ($ch -eq [char]'\') { $escaped = $true }
            elseif ($ch -eq [char]'"') { $inString = $false }
            continue
        }
        if ($ch -eq [char]'"') {
            $inString = $true
            [void]$sb.Append($ch)
        } elseif ($ch -eq [char]'{' -or $ch -eq [char]'[') {
            $close = [char]']'
            if ($ch -eq [char]'{') { $close = [char]'}' }
            if ($i + 1 -lt $len -and $Json[$i + 1] -eq $close) {
                [void]$sb.Append($ch).Append($close)
                $i++
            } else {
                $level++
                [void]$sb.Append($ch).Append("`n").Append('  ' * $level)
            }
        } elseif ($ch -eq [char]'}' -or $ch -eq [char]']') {
            $level = [Math]::Max(0, $level - 1)
            [void]$sb.Append("`n").Append('  ' * $level).Append($ch)
        } elseif ($ch -eq [char]',') {
            [void]$sb.Append($ch).Append("`n").Append('  ' * $level)
        } elseif ($ch -eq [char]':') {
            [void]$sb.Append(': ')
        } elseif (-not [char]::IsWhiteSpace($ch)) {
            [void]$sb.Append($ch)
        }
    }
    return $sb.ToString()
}

function Test-OurGroup($Group) {
    foreach ($h in @($Group.hooks)) {
        if ($null -ne $h -and ([string]$h.url) -like ('*127.0.0.1:' + $Port + '/hook*')) { return $true }
    }
    return $false
}

try {
    # Windows PowerShell 5.1 can write arrays as {"value":[...],"Count":n} unless this is removed.
    Remove-TypeData -TypeName System.Array -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::Expect100Continue = $false

    try { Start-Transcript -LiteralPath (Join-Path $Here 'install-log.txt') -Force | Out-Null } catch { }
    Say ''
    Say 'Claude Alert installer' 'Cyan'
    Say '======================' 'Cyan'

    $widgetSrc = Join-Path $Here 'ClaudeAlert.ps1'
    if (-not (Test-Path -LiteralPath $widgetSrc)) {
        throw 'ClaudeAlert.ps1 is not next to Install.ps1. Extract the whole zip to a folder first, then run Install.cmd from there.'
    }

    # ---- 1. Claude Code version check (only if the CLI is on PATH)
    $claudeCmd = Get-Command claude -ErrorAction SilentlyContinue
    if ($null -ne $claudeCmd) {
        $verText = ''
        $oldPref = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try { $verText = (& $claudeCmd.Source --version 2>$null | Out-String) } catch { } finally { $ErrorActionPreference = $oldPref }
        if ($verText -match '(\d+\.\d+\.\d+)') {
            $ver = [version]$Matches[1]
            Say ('Found Claude Code ' + $ver)
            if ($ver -lt $MinVersion) {
                Say ('Claude Alert needs Claude Code ' + $MinVersion + ' or newer. Update it first with:  claude update') 'Yellow'
                $answer = Read-Host 'Continue anyway? (y/N)'
                if ($answer -notmatch '^[yY]') { Say 'Nothing was changed.'; return }
            }
        }
    } else {
        Say 'The "claude" command is not on PATH. That is fine if you use Claude Code in the desktop app or VS Code.' 'DarkGray'
    }

    # ---- 2. Stop an older copy that may be running
    if ((Send-Widget '/' 'GET') -eq 200) {
        Say 'Stopping the copy of Claude Alert that is already running...'
        [void](Send-Widget '/quit')
        Start-Sleep -Milliseconds 1500
    }
    # If an old copy ignored the request (or is an older version), close it by force.
    $old = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
        $_.ProcessId -ne $PID -and $_.CommandLine -like '*ClaudeAlert.ps1*' -and $_.CommandLine -notlike '*Install.ps1*' })
    foreach ($proc in $old) {
        try { Stop-Process -Id $proc.ProcessId -Force -ErrorAction Stop; Say ('Closed old widget process ' + $proc.ProcessId) } catch { }
    }
    if ($old.Count -gt 0) { Start-Sleep -Milliseconds 800 }

    # ---- 3. Copy files
    New-Item -ItemType Directory -Force -Path $AppDir | Out-Null
    Copy-Item -LiteralPath $widgetSrc -Destination (Join-Path $AppDir 'ClaudeAlert.ps1') -Force
    foreach ($extra in @('README.txt', 'Uninstall.ps1', 'Uninstall.cmd')) {
        $p = Join-Path $Here $extra
        if (Test-Path -LiteralPath $p) { Copy-Item -LiteralPath $p -Destination (Join-Path $AppDir $extra) -Force }
    }
    Get-ChildItem -LiteralPath $AppDir -File | Unblock-File
    Say ('Installed the widget to ' + $AppDir) 'Green'

    # ---- 4. Add the hooks to Claude Code's user settings
    $configDir = Join-Path $HOME '.claude'
    if ($env:CLAUDE_CONFIG_DIR) { $configDir = $env:CLAUDE_CONFIG_DIR }
    $settingsPath = Join-Path $configDir 'settings.json'
    $settings = $null
    if (Test-Path -LiteralPath $settingsPath) {
        $raw = [System.IO.File]::ReadAllText($settingsPath)
        if ($raw.Trim().Length -gt 0) {
            try { $settings = ConvertFrom-Json -InputObject $raw }
            catch { throw ('Could not read ' + $settingsPath + ' (is it valid JSON?). Nothing in it was changed. ' + $_.Exception.Message) }
        }
        $backup = $settingsPath + '.backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
        Copy-Item -LiteralPath $settingsPath -Destination $backup
        Say ('Backed up your Claude Code settings to ' + $backup)
    } else {
        New-Item -ItemType Directory -Force -Path $configDir | Out-Null
    }
    if ($null -eq $settings) { $settings = [pscustomobject]@{} }
    if (-not ($settings -is [System.Management.Automation.PSCustomObject])) {
        throw ($settingsPath + ' does not contain a JSON object. Nothing in it was changed.')
    }

    if ($null -eq $settings.PSObject.Properties['hooks'] -or $null -eq $settings.hooks) {
        $settings | Add-Member -NotePropertyName 'hooks' -NotePropertyValue ([pscustomobject]@{}) -Force
    }
    $hooks = $settings.hooks

    foreach ($ev in $Events) {
        $kept = @()
        if ($null -ne $hooks.PSObject.Properties[$ev]) {
            foreach ($group in @($hooks.$ev)) {
                if ($null -ne $group -and -not (Test-OurGroup $group)) { $kept += $group }
            }
        }
        $ourHook  = [pscustomobject]@{ type = 'http'; url = $HookUrl; timeout = 5 }
        $ourGroup = [pscustomobject]@{ hooks = @($ourHook) }
        $kept += $ourGroup
        if ($null -ne $hooks.PSObject.Properties[$ev]) { $hooks.$ev = $kept }
        else { $hooks | Add-Member -NotePropertyName $ev -NotePropertyValue $kept }
    }

    # If an HTTP hook allowlist is already in use, the hook URL has to be on it.
    if ($null -ne $settings.PSObject.Properties['allowedHttpHookUrls']) {
        $allowed = @($settings.allowedHttpHookUrls | Where-Object { $_ })
        if ($allowed -notcontains $HookUrl) { $settings.allowedHttpHookUrls = @($allowed + $HookUrl) }
    }

    $json = Format-Json (ConvertTo-Json -InputObject $settings -Depth 100 -Compress)
    [System.IO.File]::WriteAllText($settingsPath, $json + "`n", (New-Object System.Text.UTF8Encoding($false)))
    Say ('Added Claude Alert hooks to ' + $settingsPath) 'Green'

    # ---- 5. Shortcuts (Startup + Start menu) and launch
    $widget   = Join-Path $AppDir 'ClaudeAlert.ps1'
    $psExe    = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $conhost  = Join-Path $env:WINDIR 'System32\conhost.exe'
    $psArgs   = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + $widget + '"'

    # conhost --headless starts PowerShell with no console window at all.
    $target = $conhost
    $arguments = '--headless "' + $psExe + '" ' + $psArgs
    if (-not (Test-Path -LiteralPath $conhost)) { $target = $psExe; $arguments = $psArgs }

    Start-Process -FilePath $target -ArgumentList $arguments -WorkingDirectory $AppDir
    $running = Wait-Widget 15
    if (-not $running -and $target -eq $conhost) {
        # Fallback: plain hidden PowerShell (may flash a console window briefly at sign-in).
        $target = $psExe
        $arguments = $psArgs
        Start-Process -FilePath $target -ArgumentList $arguments -WorkingDirectory $AppDir -WindowStyle Hidden
        $running = Wait-Widget 15
    }

    $startupLnk  = Join-Path ([Environment]::GetFolderPath('Startup')) 'Claude Alert.lnk'
    $startMenuLnk = Join-Path ([Environment]::GetFolderPath('Programs')) 'Claude Alert.lnk'
    try {
        $shell = New-Object -ComObject WScript.Shell
        foreach ($lnkPath in @($startupLnk, $startMenuLnk)) {
            $lnk = $shell.CreateShortcut($lnkPath)
            $lnk.TargetPath = $target
            $lnk.Arguments = $arguments
            $lnk.WorkingDirectory = $AppDir
            $lnk.WindowStyle = 7
            $lnk.Description = 'Claude Alert: shows when Claude Code needs you'
            $lnk.Save()
        }
        Say 'Added Claude Alert to Startup and the Start menu.' 'Green'
    } catch {
        Say ('Could not create the shortcuts (' + $_.Exception.Message + '). You can start it by hand with:') 'Yellow'
        Say ('  ' + $target + ' ' + $arguments)
    }

    Say ''
    if ($running) {
        [void](Send-Widget '/test')
        Say 'Done! Look at the top-left corner of your screen: you should see a test alert.' 'Cyan'
        Say 'Claude Code sessions pick up the new hooks on their own. If one does not light up, restart it.'
        Say 'Click the bell to show/hide details, drag it to move it, right-click it for options.'
    } else {
        Say 'Everything is installed, but the widget did not answer. Check this log for the reason:' 'Yellow'
        Say ('  ' + (Join-Path $AppDir 'widget.log'))
    }
} catch {
    Say ''
    Say ('Install failed: ' + $_.Exception.Message) 'Red'
} finally {
    try { Stop-Transcript | Out-Null } catch { }
    Say ''
    [void](Read-Host 'Press Enter to close')
}
