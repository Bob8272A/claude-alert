#Requires -Version 5.1
# Claude Alert uninstaller: stops the widget, removes its hooks from Claude Code's
# user settings (after a backup), removes the shortcuts and the install folder.

$ErrorActionPreference = 'Stop'

$Port   = 47823
$AppDir = Join-Path $env:LOCALAPPDATA 'ClaudeAlert'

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
    Remove-TypeData -TypeName System.Array -ErrorAction SilentlyContinue
    [System.Net.ServicePointManager]::Expect100Continue = $false

    Say ''
    Say 'Claude Alert uninstaller' 'Cyan'
    Say '========================' 'Cyan'

    # ---- 1. Stop the widget
    if ((Send-Widget '/' 'GET') -eq 200) {
        [void](Send-Widget '/quit')
        Start-Sleep -Milliseconds 1200
        Say 'Stopped the widget.' 'Green'
    }

    # ---- 2. Remove the hooks
    $configDir = Join-Path $HOME '.claude'
    if ($env:CLAUDE_CONFIG_DIR) { $configDir = $env:CLAUDE_CONFIG_DIR }
    $settingsPath = Join-Path $configDir 'settings.json'
    if (Test-Path -LiteralPath $settingsPath) {
        $raw = [System.IO.File]::ReadAllText($settingsPath)
        $settings = $null
        if ($raw.Trim().Length -gt 0) {
            try { $settings = ConvertFrom-Json -InputObject $raw }
            catch { throw ('Could not read ' + $settingsPath + ' (is it valid JSON?). Remove the 127.0.0.1:' + $Port + ' hooks from it by hand. ' + $_.Exception.Message) }
        }
        $changed = $false
        if ($null -ne $settings -and $null -ne $settings.PSObject.Properties['hooks'] -and $null -ne $settings.hooks) {
            $hooks = $settings.hooks
            foreach ($prop in @($hooks.PSObject.Properties)) {
                $groups = @($prop.Value)
                $kept = @($groups | Where-Object { $null -ne $_ -and -not (Test-OurGroup $_) })
                if ($kept.Count -ne $groups.Count) {
                    $changed = $true
                    if ($kept.Count -eq 0) { $hooks.PSObject.Properties.Remove($prop.Name) }
                    else { $hooks.($prop.Name) = $kept }
                }
            }
        }
        if ($null -ne $settings -and $null -ne $settings.PSObject.Properties['allowedHttpHookUrls']) {
            $hookUrl = 'http://127.0.0.1:' + $Port + '/hook'
            $allowed = @($settings.allowedHttpHookUrls | Where-Object { $_ })
            if ($allowed -contains $hookUrl) {
                $settings.allowedHttpHookUrls = @($allowed | Where-Object { $_ -ne $hookUrl })
                $changed = $true
            }
        }
        if ($changed) {
            $backup = $settingsPath + '.backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
            Copy-Item -LiteralPath $settingsPath -Destination $backup
            $json = Format-Json (ConvertTo-Json -InputObject $settings -Depth 100 -Compress)
            [System.IO.File]::WriteAllText($settingsPath, $json + "`n", (New-Object System.Text.UTF8Encoding($false)))
            Say ('Removed the Claude Alert hooks from ' + $settingsPath + ' (backup: ' + $backup + ')') 'Green'
        } else {
            Say 'No Claude Alert hooks found in your Claude Code settings.'
        }
    }

    # ---- 3. Shortcuts and files
    foreach ($lnk in @((Join-Path ([Environment]::GetFolderPath('Startup')) 'Claude Alert.lnk'),
                       (Join-Path ([Environment]::GetFolderPath('Programs')) 'Claude Alert.lnk'))) {
        if (Test-Path -LiteralPath $lnk) { Remove-Item -LiteralPath $lnk -Force }
    }
    Say 'Removed the Startup and Start menu shortcuts.' 'Green'

    if (Test-Path -LiteralPath $AppDir) {
        # If this script is running from inside the install folder, Windows may keep that folder
        # until the window closes; everything else is still removed.
        Get-ChildItem -LiteralPath $AppDir -Force | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $AppDir -Recurse -Force -ErrorAction SilentlyContinue
        Say ('Removed ' + $AppDir) 'Green'
    }

    Say ''
    Say 'Claude Alert is uninstalled.' 'Cyan'
} catch {
    Say ''
    Say ('Uninstall failed: ' + $_.Exception.Message) 'Red'
} finally {
    Say ''
    [void](Read-Host 'Press Enter to close')
}
