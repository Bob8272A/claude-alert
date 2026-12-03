#Requires -Version 5.1
<#
.SYNOPSIS
  Claude Alert: a small always-on-top bell in the top-left corner of the screen.
  It turns orange, chimes and expands when Claude Code is waiting on you
  (permission prompts, questions, plan approval).

.NOTES
  Claude Code sends its hook events to http://127.0.0.1:<Port>/hook
  (Install.ps1 adds those hooks to ~/.claude/settings.json).
  The widget only listens on this computer (127.0.0.1) and never answers a prompt for you.

  Click the bell to show/hide details, drag it to move it, right-click it for options.
  Settings: %LOCALAPPDATA%\ClaudeAlert\config.json     Log: %LOCALAPPDATA%\ClaudeAlert\widget.log
#>
param([int]$Port = 47823)

$ErrorActionPreference = 'Stop'

$AppDir     = Join-Path $env:LOCALAPPDATA 'ClaudeAlert'
$LogPath    = Join-Path $AppDir 'widget.log'
$ConfigPath = Join-Path $AppDir 'config.json'
if (-not (Test-Path -LiteralPath $AppDir)) { New-Item -ItemType Directory -Path $AppDir -Force | Out-Null }

function Write-Log([string]$Message) {
    try {
        if ((Test-Path -LiteralPath $LogPath) -and ((Get-Item -LiteralPath $LogPath).Length -gt 1MB)) {
            Move-Item -LiteralPath $LogPath -Destination ($LogPath + '.old') -Force
        }
        $line = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + '  ' + $Message
        Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8
    } catch { }
}

# WPF needs a single-threaded apartment. Windows PowerShell 5.1 uses STA by default,
# but relaunch just in case this was started some other way.
if ([System.Threading.Thread]::CurrentThread.GetApartmentState() -ne [System.Threading.ApartmentState]::STA) {
    $exe = (Get-Process -Id $PID).Path
    Start-Process -FilePath $exe -WindowStyle Hidden -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden',
        '-File', ('"' + $PSCommandPath + '"'), '-Port', [string]$Port)
    return
}

# ---------------------------------------------------------------- settings
$Config = [ordered]@{
    sound             = $true
    autoShrinkSeconds = 30
    idleOpacity       = 0.9
    left              = $null
    top               = $null
    debug             = $false
    shape             = 'circle'
    icon              = 'bell'
    bellSize          = 34
    alarmSize         = 88
    idleColor         = '#E6B422'
    idleIconColor     = '#3A2E00'
    alertColor        = '#FFD60A'
    flashColor        = '#FF2D1E'
    alertIconColor    = '#2B2100'
    flashStyle        = 'flash'
    flashSpeed        = 330
}
$Defaults = @{}
foreach ($k in @($Config.Keys)) { $Defaults[$k] = $Config[$k] }
if (Test-Path -LiteralPath $ConfigPath) {
    try {
        $saved = Get-Content -LiteralPath $ConfigPath -Raw | ConvertFrom-Json
        foreach ($p in $saved.PSObject.Properties) { $Config[$p.Name] = $p.Value }
    } catch { Write-Log ('Could not read config.json, using defaults: ' + $_.Exception.Message) }
}

function Save-Config {
    try {
        $json = ConvertTo-Json -InputObject $Config
        [System.IO.File]::WriteAllText($ConfigPath, $json, (New-Object System.Text.UTF8Encoding($false)))
    } catch { Write-Log ('Could not save config.json: ' + $_.Exception.Message) }
}
if (-not (Test-Path -LiteralPath $ConfigPath)) { Save-Config }

# ---------------------------------------------------------------- appearance options
$Shapes = [ordered]@{
    circle  = @('Circle',         'M0,50 A50,50 0 1 1 100,50 A50,50 0 1 1 0,50 Z')
    rounded = @('Rounded square', 'M25,0 L75,0 A25,25 0 0 1 100,25 L100,75 A25,25 0 0 1 75,100 L25,100 A25,25 0 0 1 0,75 L0,25 A25,25 0 0 1 25,0 Z')
    square  = @('Square',         'M0,0 L100,0 L100,100 L0,100 Z')
    diamond = @('Diamond',        'M50,0 L100,50 L50,100 L0,50 Z')
    hexagon = @('Hexagon',        'M25,0 L75,0 L100,50 L75,100 L25,100 L0,50 Z')
    none    = @('No background (icon only)', 'M0,0 L100,0 L100,100 L0,100 Z')
}
$Icons = [ordered]@{
    bell        = @('Bell',             'M12,2.5 C8.96,2.5 6.5,4.96 6.5,8 L6.5,12.6 L4.6,15.4 C4.3,15.85 4.62,16.5 5.17,16.5 L18.83,16.5 C19.38,16.5 19.7,15.85 19.4,15.4 L17.5,12.6 L17.5,8 C17.5,4.96 15.04,2.5 12,2.5 Z M9.6,18 C9.85,19.3 10.85,20.2 12,20.2 C13.15,20.2 14.15,19.3 14.4,18 Z')
    exclamation = @('Exclamation mark', 'M10,3 L14,3 L13.4,15 L10.6,15 Z M10,19 A2,2 0 1 1 14,19 A2,2 0 1 1 10,19 Z')
    star        = @('Star',             'M12,2 L15.09,8.26 L22,9.27 L17,14.14 L18.18,21.02 L12,17.77 L5.82,21.02 L7,14.14 L2,9.27 L8.91,8.26 Z')
    lightning   = @('Lightning bolt',   'M13,2 L4,14 L11,14 L10,22 L20,9 L13,9 Z')
    heart       = @('Heart',            'M12,21 L10.6,19.7 C5.4,15 2,12 2,8.2 C2,5.2 4.4,3 7.3,3 C9.1,3 10.9,3.9 12,5.3 C13.1,3.9 14.9,3 16.7,3 C19.6,3 22,5.2 22,8.2 C22,12 18.6,15 13.4,19.7 Z')
    chat        = @('Chat bubble',      'M4,3 L20,3 C21.1,3 22,3.9 22,5 L22,15 C22,16.1 21.1,17 20,17 L9,17 L4,22 L4,17 C2.9,17 2,16.1 2,15 L2,5 C2,3.9 2.9,3 4,3 Z')
}
$FlashStyles = [ordered]@{
    flash  = @('Color flash + ring')
    color  = @('Color flash only')
    ring   = @('Expanding ring')
    swing  = @('Swinging icon')
    bounce = @('Bounce')
    grow   = @('Grow and shrink')
    blink  = @('Blink (fade in and out)')
    steady = @('No animation')
}
# idle, idle icon, alert, flash, alert icon
$Themes = [ordered]@{
    'Classic yellow' = @('#E6B422', '#3A2E00', '#FFD60A', '#FF2D1E', '#2B2100')
    'Orange'         = @('#D97757', '#FFFFFF', '#FF8A3D', '#FFE066', '#2B1200')
    'Ocean'          = @('#2F6FA8', '#FFFFFF', '#38BDF8', '#7C3AED', '#06263A')
    'Forest'         = @('#3F7D4E', '#FFFFFF', '#4ADE80', '#FACC15', '#0B2A14')
    'Purple'         = @('#6D4BA3', '#FFFFFF', '#C084FC', '#F472B6', '#2A0F45')
    'Dark'           = @('#2B2B2B', '#D0D0D0', '#F5F5F5', '#FF3B30', '#1A1A1A')
}
$ThemeKeys = @('idleColor', 'idleIconColor', 'alertColor', 'flashColor', 'alertIconColor')
# Flash time stops at 200 ms per half cycle (2.5 flashes a second): faster flashing can trigger seizures.
$NumberRanges = [ordered]@{ bellSize = @(20, 96); alarmSize = @(24, 160); idleOpacity = @(0.2, 1.0); flashSpeed = @(200, 1500) }

# Replace anything missing or mistyped in config.json with a usable value.
function Repair-Config {
    foreach ($k in $NumberRanges.Keys) {
        $v = 0.0
        try { $v = [double]$Config[$k] } catch { }
        if ($v -le 0 -or [double]::IsNaN($v)) { $v = [double]$Defaults[$k] }
        $Config[$k] = [Math]::Min([double]$NumberRanges[$k][1], [Math]::Max([double]$NumberRanges[$k][0], $v))
    }
    foreach ($k in $ThemeKeys) { if ([string]$Config[$k] -notmatch '^#[0-9A-Fa-f]{6}$') { $Config[$k] = $Defaults[$k] } }
    if (-not $Shapes.Contains([string]$Config.shape)) { $Config.shape = $Defaults.shape }
    if (-not $Icons.Contains([string]$Config.icon)) { $Config.icon = $Defaults.icon }
    if (-not $FlashStyles.Contains([string]$Config.flashStyle)) { $Config.flashStyle = $Defaults.flashStyle }
}
Repair-Config
$AutoShrink = 30
try { $AutoShrink = [Math]::Max(0, [int]$Config.autoShrinkSeconds) } catch { }

$GraceSeconds = 2      # a new tool call this long after a prompt means the prompt was answered
$StaleHours   = 12     # forget alerts from sessions that vanished without saying goodbye
$TestSession  = 'claude-alert-test'

# ---------------------------------------------------------------- small helpers
function Limit-Text([string]$Text, [int]$Max = 140) {
    if ($null -eq $Text) { return '' }
    $t = ($Text -replace '\s+', ' ').Trim()
    if ($t.Length -gt $Max) { $t = $t.Substring(0, $Max - 1) + [char]0x2026 }
    return $t
}

function Get-Leaf([string]$PathText) {
    if ([string]::IsNullOrWhiteSpace($PathText)) { return '' }
    $p = $PathText.TrimEnd([char[]]@('\', '/'))
    $i = [Math]::Max($p.LastIndexOf('\'), $p.LastIndexOf('/'))
    if ($i -ge 0) { return $p.Substring($i + 1) }
    return $p
}

function Get-Kind([string]$Tool) {
    if ($Tool -eq 'AskUserQuestion') { return 'question' }
    if ($Tool -eq 'ExitPlanMode') { return 'plan' }
    return 'permission'
}

function Get-Sig($ToolInput) {
    if ($null -eq $ToolInput) { return '' }
    try { return [string](ConvertTo-Json -InputObject $ToolInput -Compress -Depth 10) } catch { return '' }
}

function Get-ToolSummary([string]$Tool, $ToolInput) {
    if ($Tool -eq 'ExitPlanMode') { return 'Plan is ready for your review' }
    if ($Tool -eq 'AskUserQuestion') {
        $q = ''
        try { $q = [string](@($ToolInput.questions)[0].question) } catch { }
        if ($q) { return 'Question: ' + (Limit-Text $q) }
        return 'Claude has a question for you'
    }
    if ($Tool -like 'mcp__*') {
        $parts = $Tool -split '__'
        if ($parts.Count -ge 3) { return 'MCP ' + $parts[1] + ': ' + (($parts[2..($parts.Count - 1)]) -join '__') }
        return $Tool
    }
    if ($null -ne $ToolInput) {
        try {
            $cmd = [string]$ToolInput.command
            if ($cmd) { return $Tool + ': ' + (Limit-Text $cmd) }
            $file = [string]$ToolInput.file_path
            if (-not $file) { $file = [string]$ToolInput.notebook_path }
            if ($file) { return $Tool + ': ' + (Get-Leaf $file) }
            $url = [string]$ToolInput.url
            if ($url) { return $Tool + ': ' + (Limit-Text $url) }
            $query = [string]$ToolInput.query
            if ($query) { return $Tool + ': ' + (Limit-Text $query) }
        } catch { }
    }
    if ($Tool) { return $Tool }
    return 'Claude Code is waiting for you'
}

function Format-Ago([TimeSpan]$Span) {
    $s = [int][Math]::Floor($Span.TotalSeconds)
    if ($s -lt 5) { return 'just now' }
    if ($s -lt 60) { return ([string]$s + 's ago') }
    if ($s -lt 3600) { return ([string][int][Math]::Floor($s / 60) + 'm ago') }
    return ([string][int][Math]::Floor($s / 3600) + 'h ago')
}

# ---------------------------------------------------------------- local listener (Claude Code -> widget)
# Runs on its own thread so Claude Code always gets an instant "200 OK", then hands the
# event body to the UI thread through a queue.
$ServerLoop = {
    param($Listener, $Queue)
    $latin1 = [System.Text.Encoding]::GetEncoding(28591)
    $utf8   = New-Object System.Text.UTF8Encoding($false)
    $okResponse = $latin1.GetBytes("HTTP/1.1 200 OK`r`nContent-Length: 0`r`nConnection: close`r`n`r`n")

    function ConvertFrom-Chunked([string]$Text) {
        $out = New-Object System.Text.StringBuilder
        $pos = 0
        while ($true) {
            $eol = $Text.IndexOf("`r`n", $pos)
            if ($eol -lt 0) { return $null }
            $sizeText = $Text.Substring($pos, $eol - $pos).Split(';')[0].Trim()
            if ($sizeText.Length -eq 0) { return $null }
            $size = [Convert]::ToInt32($sizeText, 16)
            $pos = $eol + 2
            if ($size -eq 0) { return $out.ToString() }
            if ($pos + $size + 2 -gt $Text.Length) { return $null }
            [void]$out.Append($Text, $pos, $size)
            $pos = $pos + $size + 2
        }
    }

    while ($true) {
        $client = $null
        try { $client = $Listener.AcceptTcpClient() } catch { break }
        try {
            $client.ReceiveTimeout = 3000
            $client.SendTimeout = 3000
            $stream = $client.GetStream()
            $buffer = New-Object byte[] 65536
            $data = New-Object System.IO.MemoryStream
            $headerEnd = -1
            while ($headerEnd -lt 0 -and $data.Length -lt 65536) {
                $read = $stream.Read($buffer, 0, $buffer.Length)
                if ($read -le 0) { break }
                $data.Write($buffer, 0, $read)
                $headerEnd = $latin1.GetString($data.ToArray()).IndexOf("`r`n`r`n")
            }
            if ($headerEnd -lt 0) { continue }

            $all = $data.ToArray()
            $lines = $latin1.GetString($all, 0, $headerEnd) -split "`r`n"
            $requestLine = $lines[0] -split ' '
            $method = $requestLine[0]
            $path = '/'
            if ($requestLine.Length -gt 1) { $path = $requestLine[1] }
            $headers = @{}
            for ($i = 1; $i -lt $lines.Length; $i++) {
                $colon = $lines[$i].IndexOf(':')
                if ($colon -gt 0) {
                    $headers[$lines[$i].Substring(0, $colon).Trim().ToLowerInvariant()] = $lines[$i].Substring($colon + 1).Trim()
                }
            }

            $bodyStart = $headerEnd + 4
            $body = ''
            if ($headers.ContainsKey('content-length')) {
                $length = [int]$headers['content-length']
                while (($data.Length - $bodyStart) -lt $length -and $data.Length -lt 67108864) {
                    $read = $stream.Read($buffer, 0, $buffer.Length)
                    if ($read -le 0) { break }
                    $data.Write($buffer, 0, $read)
                }
                $all = $data.ToArray()
                $take = [Math]::Min($length, $all.Length - $bodyStart)
                if ($take -gt 0) { $body = $utf8.GetString($all, $bodyStart, $take) }
            } elseif ($headers['transfer-encoding'] -match 'chunked') {
                $decoded = $null
                while ($true) {
                    $all = $data.ToArray()
                    $decoded = ConvertFrom-Chunked ($latin1.GetString($all, $bodyStart, $all.Length - $bodyStart))
                    if ($null -ne $decoded -or $data.Length -ge 67108864) { break }
                    $read = $stream.Read($buffer, 0, $buffer.Length)
                    if ($read -le 0) { break }
                    $data.Write($buffer, 0, $read)
                }
                if ($null -ne $decoded) { $body = $utf8.GetString($latin1.GetBytes($decoded)) }
            }

            # Web pages always send an Origin header; Claude Code does not. Ignore anything from a browser.
            if ($headers.ContainsKey('origin')) { continue }

            if ($method -eq 'POST' -and $path -like '/hook*') {
                if ($body.Length -gt 0) { $Queue.Enqueue($body) }
            } elseif ($method -eq 'POST' -and $headers.ContainsKey('x-claude-alert')) {
                if ($path -eq '/quit') { $Queue.Enqueue('{"__cmd":"quit"}') }
                elseif ($path -eq '/test') { $Queue.Enqueue('{"__cmd":"test"}') }
            }
        } catch {
        } finally {
            if ($null -ne $client) {
                try { $s = $client.GetStream(); $s.Write($okResponse, 0, $okResponse.Length); $s.Flush() } catch { }
                try { $client.Close() } catch { }
            }
        }
    }
}

# ---------------------------------------------------------------- alert state
$Pending       = New-Object System.Collections.ArrayList
$CardDismissed = $false   # you clicked the x or the bell to hide the card
$CardShrunk    = $false   # card shrank back to the bell after you'd been active for a while
$ManualOpen    = $false   # you opened the card yourself, so don't auto-shrink it
$AlertShownAt  = Get-Date
$FirstActiveAt = $null
$InfoUntil     = [datetime]::MinValue
$NewAlert      = $false
$Dirty         = $false
$QuitRequested = $false
$Pulsing       = $false
$Acked         = $false   # you clicked the bell, so the alarm stops (the alert stays until answered)
$LastChime     = Get-Date
$AlarmBrush    = $null
$Hwnd          = [IntPtr]::Zero
$ConfigDirty   = $false   # appearance changed, saved by the one-second timer
$SettingsWin   = $null
$SettingsUi    = @{}
$Syncing       = $false   # the Customize window is being filled in, ignore its change events
$HomeLeft      = 0.0      # where you put the bell; it only moves from here to stay on screen
$HomeTop       = 0.0

function Add-Pending([hashtable]$Fields) {
    $item = [pscustomobject]@{
        Session   = [string]$Fields.Session
        Agent     = [string]$Fields.Agent
        Key       = ([string]$Fields.Session + '|' + [string]$Fields.Agent)
        Kind      = [string]$Fields.Kind
        Tool      = [string]$Fields.Tool
        Sig       = [string]$Fields.Sig
        Detail    = [string]$Fields.Detail
        Project   = [string]$Fields.Project
        Source    = [string]$Fields.Source
        Time      = Get-Date
        ExpiresAt = $Fields.ExpiresAt
    }
    [void]$script:Pending.Add($item)
    $script:NewAlert = $true
    $script:Dirty = $true
}

# Removes every pending item for which the predicate is true. The predicate sees the item as $_
# and can read the caller's variables.
function Remove-Pending([scriptblock]$Predicate) {
    $hits = @($script:Pending | Where-Object $Predicate)
    foreach ($hit in $hits) { $script:Pending.Remove($hit) }
    if ($hits.Count -gt 0) { $script:Dirty = $true }
}

function Add-TestAlert {
    Remove-Pending { $_.Session -eq $TestSession }
    Add-Pending @{
        Session = $TestSession; Agent = ''; Kind = 'permission'; Tool = 'Bash'; Sig = ''
        Detail = 'Bash: echo "this is a test alert"'; Project = 'claude-alert'; Source = 'Test'
        ExpiresAt = (Get-Date).AddSeconds(12)
    }
}

function Handle-Event([string]$Raw) {
    $evt = $null
    try { $evt = ConvertFrom-Json -InputObject $Raw } catch { Write-Log ('Ignored a message that was not JSON: ' + $_.Exception.Message); return }
    if ($null -eq $evt) { return }

    $cmd = [string]$evt.__cmd
    if ($cmd -eq 'quit') { $script:QuitRequested = $true; return }
    if ($cmd -eq 'test') { Add-TestAlert; return }

    $name    = [string]$evt.hook_event_name
    $session = [string]$evt.session_id
    $agent   = [string]$evt.agent_id
    $key     = $session + '|' + $agent
    $tool    = [string]$evt.tool_name
    $project = Get-Leaf ([string]$evt.cwd)
    $now     = Get-Date
    if ($Config.debug) { Write-Log ('event ' + $name + ' tool=' + $tool + ' key=' + $key) }

    switch ($name) {
        'PermissionRequest' {
            $sig = Get-Sig $evt.tool_input
            $dupes = @($script:Pending | Where-Object { $_.Key -eq $key -and $_.Tool -eq $tool -and $_.Sig -eq $sig })
            if ($dupes.Count -eq 0) {
                Remove-Pending { $_.Session -eq $session -and $_.Source -eq 'Notification' }
                Add-Pending @{
                    Session = $session; Agent = $agent; Kind = (Get-Kind $tool); Tool = $tool; Sig = $sig
                    Detail = (Get-ToolSummary $tool $evt.tool_input); Project = $project; Source = 'PermissionRequest'
                }
            }
        }
        'PreToolUse' {
            # Claude started another tool call well after the prompt appeared, so the prompt was answered.
            Remove-Pending { $_.Key -eq $key -and ($now - $_.Time).TotalSeconds -ge $GraceSeconds }
            if ($tool -eq 'AskUserQuestion') {
                $sig = Get-Sig $evt.tool_input
                $dupes = @($script:Pending | Where-Object { $_.Key -eq $key -and $_.Tool -eq $tool -and $_.Sig -eq $sig })
                if ($dupes.Count -eq 0) {
                    Add-Pending @{
                        Session = $session; Agent = $agent; Kind = 'question'; Tool = $tool; Sig = $sig
                        Detail = (Get-ToolSummary $tool $evt.tool_input); Project = $project; Source = 'PreToolUse'
                    }
                }
            }
        }
        { $_ -eq 'PostToolUse' -or $_ -eq 'PostToolUseFailure' } {
            $sameTool = @($script:Pending | Where-Object { $_.Key -eq $key -and $_.Tool -eq $tool })
            if ($sameTool.Count -gt 0) {
                $sig = Get-Sig $evt.tool_input
                $match = @($sameTool | Where-Object { $_.Sig -eq $sig }) | Select-Object -First 1
                if ($null -eq $match) { $match = $sameTool[0] }
                $script:Pending.Remove($match)
                $script:Dirty = $true
            }
        }
        'Notification' {
            $type = [string]$evt.notification_type
            $message = [string]$evt.message
            if (-not $type -and $message -match 'permission') { $type = 'permission_prompt' }
            if ($type -eq 'permission_prompt' -or $type -eq 'elicitation_dialog' -or $type -eq 'elicitation_url_dialog' -or $type -eq 'agent_needs_input') {
                # Only a fallback: PermissionRequest normally got here first with better details.
                $mine = @($script:Pending | Where-Object { $_.Session -eq $session })
                if ($mine.Count -eq 0) {
                    $kind = 'input'
                    if ($type -eq 'permission_prompt') { $kind = 'permission' }
                    if (-not $message) { $message = 'Claude Code is waiting for you' }
                    Add-Pending @{
                        Session = $session; Agent = $agent; Kind = $kind; Tool = ''; Sig = ''
                        Detail = (Limit-Text $message); Project = $project; Source = 'Notification'
                    }
                }
            } elseif ($type -like 'elicitation_*') {
                Remove-Pending { $_.Session -eq $session -and $_.Source -eq 'Notification' }
            }
        }
        { $_ -eq 'UserPromptSubmit' -or $_ -eq 'Stop' -or $_ -eq 'StopFailure' -or $_ -eq 'SessionEnd' } {
            Remove-Pending { $_.Session -eq $session }
        }
        'SubagentStop' {
            if ($agent) { Remove-Pending { $_.Key -eq $key } }
        }
    }
}

# ---------------------------------------------------------------- UI updates
function New-Brush([string]$Hex) { return (New-Object System.Windows.Media.BrushConverter).ConvertFromString($Hex) }

function Get-Color([string]$Hex) { return [System.Windows.Media.ColorConverter]::ConvertFromString($Hex) }

# Blend a color toward black (0) or white (255), for the outline.
function Get-Blend([string]$Hex, [double]$Target, [double]$Amount) {
    $c = Get-Color $Hex
    $mix = { param($x) [byte][Math]::Round($x + ($Target - $x) * $Amount) }
    return [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]::FromRgb((& $mix $c.R), (& $mix $c.G), (& $mix $c.B)))
}

function Set-DotSize([double]$Size) {
    $ratio = 0.57
    if ($Config.shape -eq 'diamond') { $ratio = 0.44 }
    if ($Config.shape -eq 'none') { $ratio = 0.95 }
    $dot.Width = $Size
    $dot.Height = $Size
    $bell.Width = [Math]::Round($Size * $ratio)
    $bell.Height = $bell.Width
}

# With no background shape, the icon itself takes the background's color.
function Set-DotPaint($Background, $IconBrush) {
    $dotBg.Fill = $Background
    if ($Config.shape -eq 'none') { $bell.Fill = $Background } else { $bell.Fill = $IconBrush }
}

function Start-Loop($Target, $Property, [double]$From, [double]$To, [double]$Ms, [bool]$Reverse) {
    $a = [System.Windows.Media.Animation.DoubleAnimation]::new($From, $To, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds($Ms)))
    $a.AutoReverse = $Reverse
    $a.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
    $Target.BeginAnimation($Property, $a)
}

function Start-Pulse {
    if ($script:Pulsing) { return }
    $script:Pulsing = $true
    $style = [string]$Config.flashStyle
    $ms    = [double]$Config.flashSpeed
    $size  = [double]$Config.alarmSize
    $scaleX = [System.Windows.Media.ScaleTransform]::ScaleXProperty
    $scaleY = [System.Windows.Media.ScaleTransform]::ScaleYProperty
    Set-DotSize $size
    $script:AlarmBrush = [System.Windows.Media.SolidColorBrush]::new((Get-Color $Config.alertColor))
    Set-DotPaint $script:AlarmBrush $Colors.AlertBell

    if ($style -eq 'flash' -or $style -eq 'color') {
        $flash = [System.Windows.Media.Animation.ColorAnimation]::new(
            (Get-Color $Config.alertColor), (Get-Color $Config.flashColor),
            [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds($ms)))
        $flash.AutoReverse = $true
        $flash.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $script:AlarmBrush.BeginAnimation([System.Windows.Media.SolidColorBrush]::ColorProperty, $flash)
    }
    if ($style -eq 'flash' -or $style -eq 'ring') {
        # The window has an 18 px margin, so keep the ring inside it.
        $max = [Math]::Min(1.3, 1 + 34 / $size)
        Start-Loop $pulse ([System.Windows.UIElement]::OpacityProperty) 0.7 0.0 ($ms * 2.12) $false
        Start-Loop $pulseScale $scaleX 1.0 $max ($ms * 2.12) $false
        Start-Loop $pulseScale $scaleY 1.0 $max ($ms * 2.12) $false
    }
    switch ($style) {
        'swing'  { Start-Loop $bellRotate ([System.Windows.Media.RotateTransform]::AngleProperty) -22 22 $ms $true }
        'bounce' { Start-Loop $dotMove ([System.Windows.Media.TranslateTransform]::YProperty) 0 -16 $ms $true }
        'grow'   { Start-Loop $dotScale $scaleX 0.7 1.0 $ms $true; Start-Loop $dotScale $scaleY 0.7 1.0 $ms $true }
        'blink'  { Start-Loop $dot ([System.Windows.UIElement]::OpacityProperty) 1.0 0.15 $ms $true }
    }
}

function Stop-Pulse {
    if (-not $script:Pulsing) { return }
    $script:Pulsing = $false
    if ($null -ne $script:AlarmBrush) { $script:AlarmBrush.BeginAnimation([System.Windows.Media.SolidColorBrush]::ColorProperty, $null) }
    $pulse.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
    $dot.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
    foreach ($st in @($pulseScale, $dotScale)) {
        $st.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleXProperty, $null)
        $st.BeginAnimation([System.Windows.Media.ScaleTransform]::ScaleYProperty, $null)
    }
    $bellRotate.BeginAnimation([System.Windows.Media.RotateTransform]::AngleProperty, $null)
    $dotMove.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, $null)
    $pulse.Opacity = 0
    Set-DotSize $Config.bellSize
}

# Re-read every appearance setting and redraw, restarting the alarm animation if it is running.
function Apply-Look {
    Stop-Pulse
    $script:Colors = @{
        IdleBg      = New-Brush $Config.idleColor
        IdleStroke  = Get-Blend $Config.idleColor 0 0.4
        IdleBell    = New-Brush $Config.idleIconColor
        AlertBg     = New-Brush $Config.alertColor
        AlertStroke = Get-Blend $Config.alertColor 255 0.6
        AlertBell   = New-Brush $Config.alertIconColor
        CardAlert   = New-Brush $Config.alertColor
        CardInfo    = New-Brush '#4A4743'
        Detail      = New-Brush '#ECE7DF'
        Meta        = New-Brush '#9E988F'
    }
    $shapeData = [System.Windows.Media.Geometry]::Parse($Shapes[[string]$Config.shape][1])
    $dotBg.Data = $shapeData
    $pulse.Data = $shapeData
    $pulse.Fill = $script:Colors.AlertBg
    # Nearly invisible rather than 0, so the whole icon area can still be clicked and dragged.
    if ($Config.shape -eq 'none') { $dotBg.Opacity = 0.01 } else { $dotBg.Opacity = 1.0 }
    $bell.Data = [System.Windows.Media.Geometry]::Parse($Icons[[string]$Config.icon][1])
    $badgeText.Foreground = $script:Colors.AlertBg
    Set-DotSize $Config.bellSize
    Update-UI
}

# Growing for an alarm near a screen edge would push the bell off screen, so nudge it back in.
function Set-OnScreen {
    $vl = [System.Windows.SystemParameters]::VirtualScreenLeft
    $vt = [System.Windows.SystemParameters]::VirtualScreenTop
    $maxLeft = $vl + [System.Windows.SystemParameters]::VirtualScreenWidth - $window.ActualWidth + 18
    $maxTop  = $vt + [System.Windows.SystemParameters]::VirtualScreenHeight - $window.ActualHeight + 18
    $window.Left = [Math]::Max($vl - 18, [Math]::Min($script:HomeLeft, $maxLeft))
    $window.Top  = [Math]::Max($vt - 18, [Math]::Min($script:HomeTop, $maxTop))
}

# ---------------------------------------------------------------- Customize window
function Set-Look([string]$Key, $Value) {
    if ($script:Syncing) { return }
    $Config[$Key] = $Value
    $script:ConfigDirty = $true
    Apply-Look
    Sync-Settings
}

# Show the current settings in the Customize window.
function Sync-Settings {
    $script:Syncing = $true
    try {
        foreach ($key in @($script:SettingsUi.Keys)) {
            $ctl = $script:SettingsUi[$key]
            $val = $Config[$key]
            if ($ctl -is [System.Windows.Controls.ComboBox]) {
                foreach ($item in $ctl.Items) { if ($item.Tag -eq $val) { $ctl.SelectedItem = $item } }
            } elseif ($ctl -is [System.Windows.Controls.Slider]) {
                $ctl.Value = [double]$val
                $text = [string][Math]::Round([double]$val) + ' px'
                if ($key -eq 'idleOpacity') { $text = [string][Math]::Round([double]$val * 100) + '%' }
                if ($key -eq 'flashSpeed') { $text = [string][Math]::Round([double]$val) + ' ms' }
                $ctl.Tag.Text = $text
            } else {
                $ctl.Background = New-Brush $val
                $c = Get-Color $val
                $textColor = '#FFFFFF'
                if ((0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B) -gt 140) { $textColor = '#000000' }
                $ctl.Foreground = New-Brush $textColor
                $ctl.Content = [string]$val
            }
        }
    } finally { $script:Syncing = $false }
}

function Select-Color([string]$Key) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $dialog = New-Object System.Windows.Forms.ColorDialog
    $owner = New-Object System.Windows.Forms.NativeWindow
    try {
        $owner.AssignHandle((New-Object System.Windows.Interop.WindowInteropHelper($script:SettingsWin)).Handle)
        $dialog.FullOpen = $true
        $dialog.Color = [System.Drawing.ColorTranslator]::FromHtml([string]$Config[$Key])
        if ($dialog.ShowDialog($owner) -eq [System.Windows.Forms.DialogResult]::OK) {
            Set-Look $Key ('#{0:X2}{1:X2}{2:X2}' -f $dialog.Color.R, $dialog.Color.G, $dialog.Color.B)
        }
    } finally { $owner.ReleaseHandle(); $dialog.Dispose() }
}

function Add-SettingRow($Parent, [string]$Label, $Control, $Extra) {
    $line = New-Object System.Windows.Controls.DockPanel
    $line.Margin = [System.Windows.Thickness]::new(0, 4, 0, 4)
    $tb = New-Object System.Windows.Controls.TextBlock
    $tb.Text = $Label
    $tb.Width = 150
    $tb.VerticalAlignment = 'Center'
    [void]$line.Children.Add($tb)
    if ($null -ne $Extra) {
        [System.Windows.Controls.DockPanel]::SetDock($Extra, 'Right')
        [void]$line.Children.Add($Extra)
    }
    [System.Windows.Automation.AutomationProperties]::SetName($Control, $Label)
    [void]$line.Children.Add($Control)
    [void]$Parent.Children.Add($line)
}

function Add-ChoiceRow($Parent, [string]$Label, [string]$Key, $Choices) {
    $combo = New-Object System.Windows.Controls.ComboBox
    $combo.Tag = $Key
    foreach ($id in $Choices.Keys) {
        $item = New-Object System.Windows.Controls.ComboBoxItem
        $item.Content = $Choices[$id][0]
        $item.Tag = $id
        [void]$combo.Items.Add($item)
    }
    $combo.Add_SelectionChanged({
        param($s, $e)
        try { if ($null -ne $s.SelectedItem) { Set-Look $s.Tag ([string]$s.SelectedItem.Tag) } } catch { Write-Log ('choice: ' + $_.Exception.Message) }
    })
    $script:SettingsUi[$Key] = $combo
    Add-SettingRow $Parent $Label $combo $null
}

function Add-SliderRow($Parent, [string]$Label, [string]$Key) {
    $valueText = New-Object System.Windows.Controls.TextBlock
    $valueText.Width = 56
    $valueText.TextAlignment = 'Right'
    $valueText.VerticalAlignment = 'Center'
    $slider = New-Object System.Windows.Controls.Slider
    $slider.Maximum = $NumberRanges[$Key][1]
    $slider.Minimum = $NumberRanges[$Key][0]
    $slider.IsSnapToTickEnabled = $true
    $slider.TickFrequency = 2
    if ($Key -eq 'flashSpeed') { $slider.TickFrequency = 10 }
    if ($Key -eq 'idleOpacity') { $slider.TickFrequency = 0.05 }
    $slider.SmallChange = $slider.TickFrequency
    $slider.LargeChange = $slider.TickFrequency * 5
    $slider.VerticalAlignment = 'Center'
    $slider.Name = $Key
    $slider.Tag = $valueText
    $slider.Value = [double]$Config[$Key]
    $slider.Add_ValueChanged({
        param($s, $e)
        try { Set-Look $s.Name ([Math]::Round($s.Value, 2)) } catch { Write-Log ('slider: ' + $_.Exception.Message) }
    })
    $script:SettingsUi[$Key] = $slider
    Add-SettingRow $Parent $Label $slider $valueText
}

function Add-ColorRow($Parent, [string]$Label, [string]$Key) {
    $btn = New-Object System.Windows.Controls.Button
    $btn.Tag = $Key
    $btn.Height = 24
    $btn.Add_Click({
        param($s, $e)
        try { Select-Color $s.Tag } catch { Write-Log ('color: ' + $_.Exception.Message) }
    })
    $script:SettingsUi[$Key] = $btn
    Add-SettingRow $Parent $Label $btn $null
}

function Add-Heading($Parent, [string]$Text) {
    $tb = New-Object System.Windows.Controls.TextBlock
    $tb.Text = $Text
    $tb.FontSize = 14
    $tb.FontWeight = 'SemiBold'
    $tb.Margin = [System.Windows.Thickness]::new(0, 10, 0, 2)
    [void]$Parent.Children.Add($tb)
}

function Open-Settings {
    if ($null -ne $script:SettingsWin) { [void]$script:SettingsWin.Activate(); return }
    $script:SettingsUi = @{}
    $win = New-Object System.Windows.Window
    $win.Title = 'Customize Claude Alert'
    $win.Width = 440
    $win.SizeToContent = 'Height'
    $win.MaxHeight = [System.Windows.SystemParameters]::WorkArea.Height
    $win.ResizeMode = 'CanMinimize'
    $win.WindowStartupLocation = 'CenterScreen'
    $win.FontFamily = $UiFont
    $win.FontSize = 12
    $scroll = New-Object System.Windows.Controls.ScrollViewer
    $scroll.VerticalScrollBarVisibility = 'Auto'
    $body = New-Object System.Windows.Controls.StackPanel
    $body.Margin = [System.Windows.Thickness]::new(18, 6, 18, 16)
    $scroll.Content = $body
    $win.Content = $scroll

    Add-Heading $body 'Style and size'
    Add-ChoiceRow $body 'Icon' 'icon' $Icons
    Add-ChoiceRow $body 'Background shape' 'shape' $Shapes
    Add-SliderRow $body 'Normal size' 'bellSize'
    Add-SliderRow $body 'Size during an alert' 'alarmSize'
    Add-SliderRow $body 'Opacity when idle' 'idleOpacity'

    Add-Heading $body 'Colors'
    $wrap = New-Object System.Windows.Controls.WrapPanel
    $wrap.Margin = [System.Windows.Thickness]::new(0, 4, 0, 4)
    foreach ($name in $Themes.Keys) {
        $btn = New-Object System.Windows.Controls.Button
        $btn.Content = $name
        $btn.Tag = $name
        $btn.Padding = [System.Windows.Thickness]::new(9, 3, 9, 3)
        $btn.Margin = [System.Windows.Thickness]::new(0, 0, 6, 6)
        $btn.Background = New-Brush $Themes[$name][0]
        $btn.Foreground = New-Brush $Themes[$name][1]
        $btn.Add_Click({
            param($s, $e)
            try {
                for ($i = 0; $i -lt $ThemeKeys.Count; $i++) { $Config[$ThemeKeys[$i]] = $Themes[[string]$s.Tag][$i] }
                $script:ConfigDirty = $true
                Apply-Look
                Sync-Settings
            } catch { Write-Log ('theme: ' + $_.Exception.Message) }
        })
        [void]$wrap.Children.Add($btn)
    }
    [void]$body.Children.Add($wrap)
    Add-ColorRow $body 'Idle color' 'idleColor'
    Add-ColorRow $body 'Idle icon' 'idleIconColor'
    Add-ColorRow $body 'Alert color' 'alertColor'
    Add-ColorRow $body 'Alert flashes to' 'flashColor'
    Add-ColorRow $body 'Alert icon' 'alertIconColor'

    Add-Heading $body 'Flash'
    Add-ChoiceRow $body 'Flash style' 'flashStyle' $FlashStyles
    Add-SliderRow $body 'Flash time (low = fast)' 'flashSpeed'

    $buttons = New-Object System.Windows.Controls.StackPanel
    $buttons.Orientation = 'Horizontal'
    $buttons.HorizontalAlignment = 'Right'
    $buttons.Margin = [System.Windows.Thickness]::new(0, 14, 0, 0)
    foreach ($name in @('Reset to defaults', 'Preview alert', 'Close')) {
        $btn = New-Object System.Windows.Controls.Button
        $btn.Content = $name
        $btn.Tag = $name
        $btn.Padding = [System.Windows.Thickness]::new(12, 4, 12, 4)
        $btn.Margin = [System.Windows.Thickness]::new(8, 0, 0, 0)
        $btn.Add_Click({
            param($s, $e)
            try {
                switch ([string]$s.Tag) {
                    'Preview alert' { Add-TestAlert; Commit-Changes }
                    'Close'         { $script:SettingsWin.Close() }
                    'Reset to defaults' {
                        foreach ($k in @($script:SettingsUi.Keys)) { $Config[$k] = $Defaults[$k] }
                        $script:ConfigDirty = $true
                        Apply-Look
                        Sync-Settings
                    }
                }
            } catch { Write-Log ('settings button: ' + $_.Exception.Message) }
        })
        [void]$buttons.Children.Add($btn)
    }
    [void]$body.Children.Add($buttons)

    $win.Add_Closed({ $script:SettingsWin = $null; $script:SettingsUi = @{} })
    $script:SettingsWin = $win
    Sync-Settings
    $win.Show()
    [void]$win.Activate()
}

function Set-CardVisible([bool]$Show) {
    if ($Show -and $card.Visibility -ne 'Visible') {
        $card.Visibility = 'Visible'
        $fadeIn = [System.Windows.Media.Animation.DoubleAnimation]::new(0.0, 1.0, [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(160)))
        $card.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fadeIn)
    } elseif (-not $Show -and $card.Visibility -ne 'Collapsed') {
        $card.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $null)
        $card.Visibility = 'Collapsed'
    }
}

function New-TextLine([string]$Text, [bool]$Mono) {
    $tb = New-Object System.Windows.Controls.TextBlock
    $tb.Text = $Text
    $tb.TextTrimming = 'CharacterEllipsis'
    if ($Mono) {
        $tb.FontFamily = $MonoFont
        $tb.FontSize = 12
        $tb.Foreground = $Colors.Detail
    } else {
        $tb.FontFamily = $UiFont
        $tb.FontSize = 11
        $tb.Foreground = $Colors.Meta
        $tb.Margin = [System.Windows.Thickness]::new(0, 1, 0, 0)
    }
    return $tb
}

function Get-TitleText {
    $kinds = @($script:Pending | ForEach-Object { $_.Kind } | Select-Object -Unique)
    if ($kinds.Count -ne 1) { return 'Claude Code needs you' }
    switch ($kinds[0]) {
        'permission' { return 'Claude Code needs permission' }
        'question'   { return 'Claude Code has a question' }
        'plan'       { return 'Claude Code wants plan approval' }
    }
    return 'Claude Code needs your input'
}

function Update-Rows {
    $rows.Children.Clear()
    $items = @($script:Pending | Sort-Object -Property Time)
    $now = Get-Date
    $maxRows = 3
    $shown = [Math]::Min($items.Count, $maxRows)
    for ($i = 0; $i -lt $shown; $i++) {
        $it = $items[$i]
        $panel = New-Object System.Windows.Controls.StackPanel
        $panel.Margin = [System.Windows.Thickness]::new(0, 7, 0, 0)
        [void]$panel.Children.Add((New-TextLine $it.Detail $true))
        $meta = @()
        if ($it.Project) { $meta += $it.Project }
        $meta += (Format-Ago ($now - $it.Time))
        [void]$panel.Children.Add((New-TextLine ($meta -join ('  ' + [char]0x00B7 + '  ')) $false))
        [void]$rows.Children.Add($panel)
    }
    if ($items.Count -gt $maxRows) {
        $more = New-TextLine ('+' + ($items.Count - $maxRows) + ' more waiting') $false
        $more.Margin = [System.Windows.Thickness]::new(0, 7, 0, 0)
        [void]$rows.Children.Add($more)
    }
}

function Update-UI {
    $count = $script:Pending.Count
    $now = Get-Date
    $showCard = $false
    if ($count -gt 0) {
        $dotBg.Stroke = $Colors.AlertStroke
        $window.Opacity = 1.0
        if ($count -ge 2) { $badgeText.Text = [string]$count; $badge.Visibility = 'Visible' } else { $badge.Visibility = 'Collapsed' }
        if ($script:Acked) { Stop-Pulse; Set-DotPaint $Colors.AlertBg $Colors.AlertBell } else { Start-Pulse }
        $dot.ToolTip = 'Claude Code is waiting on you. Click to silence the alarm.'
        $card.BorderBrush = $Colors.CardAlert
        $titleText.Text = Get-TitleText
        Update-Rows
        $showCard = -not ($script:CardDismissed -or $script:CardShrunk)
    } else {
        Set-DotPaint $Colors.IdleBg $Colors.IdleBell
        $dotBg.Stroke = $Colors.IdleStroke
        $badge.Visibility = 'Collapsed'
        Stop-Pulse
        $dot.ToolTip = 'Claude Alert: nothing waiting. Right-click for options.'
        $script:CardDismissed = $false
        $script:CardShrunk = $false
        $script:ManualOpen = $false
        $script:Acked = $false
        if ($script:InfoUntil -gt $now) {
            $window.Opacity = 1.0
            $card.BorderBrush = $Colors.CardInfo
            $titleText.Text = 'All clear'
            $rows.Children.Clear()
            $line = New-TextLine 'Nothing from Claude Code is waiting on you.' $false
            $line.Margin = [System.Windows.Thickness]::new(0, 5, 0, 0)
            [void]$rows.Children.Add($line)
            $showCard = $true
        } else {
            $window.Opacity = [double]$Config.idleOpacity
        }
    }
    Set-CardVisible $showCard
}

function Play-Chime {
    if (-not $Config.sound) { return }
    try {
        if ($null -ne $script:Player) { $script:Player.Play() } else { [System.Media.SystemSounds]::Asterisk.Play() }
    } catch { }
}

# Apply queued changes: a brand-new alert re-opens the card and chimes.
function Commit-Changes {
    if ($script:NewAlert) {
        $script:NewAlert = $false
        $script:CardDismissed = $false
        $script:CardShrunk = $false
        $script:ManualOpen = $false
        $script:Acked = $false
        $script:LastChime = Get-Date
        $script:AlertShownAt = Get-Date
        $script:FirstActiveAt = $null
        $script:InfoUntil = [datetime]::MinValue
        $script:Dirty = $true
        Play-Chime
    }
    if ($script:Dirty) {
        $script:Dirty = $false
        Update-UI
    }
}

function Toggle-Card {
    if ($script:Pending.Count -gt 0) {
        if ($card.Visibility -eq 'Visible') {
            $script:CardDismissed = $true
        } else {
            $script:CardDismissed = $false
            $script:CardShrunk = $false
            $script:ManualOpen = $true
        }
    } else {
        if ($card.Visibility -eq 'Visible') { $script:InfoUntil = [datetime]::MinValue }
        else { $script:InfoUntil = (Get-Date).AddSeconds(3) }
    }
    Update-UI
}

function Set-DefaultPosition {
    $wa = [System.Windows.SystemParameters]::WorkArea
    $script:HomeLeft = $wa.Left
    $script:HomeTop = $wa.Top
    $window.Left = $wa.Left
    $window.Top = $wa.Top
}

function New-MenuItem([string]$Header) {
    $mi = New-Object System.Windows.Controls.MenuItem
    $mi.Header = $Header
    return ,$mi
}

# ================================================================ main
try {
    Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml

    $Listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $Port)
    try {
        $Listener.Start()
    } catch {
        Write-Log ('Port ' + $Port + ' is busy, so Claude Alert is probably already running.')
        [void][System.Windows.MessageBox]::Show(('Claude Alert is already running (port ' + $Port + ' is in use).'), 'Claude Alert')
        return
    }

    if (-not ('ClaudeAlertNative' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class ClaudeAlertNative {
    [StructLayout(LayoutKind.Sequential)]
    private struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }
    [DllImport("user32.dll")] private static extern bool GetLastInputInfo(ref LASTINPUTINFO plii);
    [DllImport("user32.dll")] private static extern int GetWindowLong(IntPtr hWnd, int nIndex);
    [DllImport("user32.dll")] private static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);
    [DllImport("user32.dll")] private static extern bool SetWindowPos(IntPtr hWnd, IntPtr after, int x, int y, int cx, int cy, uint flags);
    public static uint IdleMilliseconds() {
        LASTINPUTINFO info = new LASTINPUTINFO();
        info.cbSize = (uint)Marshal.SizeOf(typeof(LASTINPUTINFO));
        if (!GetLastInputInfo(ref info)) { return 0; }
        return unchecked((uint)Environment.TickCount - info.dwTime);
    }
    public static void MakeToolWindow(IntPtr hWnd) {
        int ex = GetWindowLong(hWnd, -20);
        SetWindowLong(hWnd, -20, ex | 0x00000080);
    }
    public static void KeepOnTop(IntPtr hWnd) {
        SetWindowPos(hWnd, new IntPtr(-1), 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010);
    }
}
'@
    }

    [xml]$Xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Claude Alert" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Topmost="True" ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize"
        SizeToContent="WidthAndHeight" UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Grid Margin="18">
    <StackPanel Orientation="Horizontal" VerticalAlignment="Top" HorizontalAlignment="Left">
      <Grid x:Name="Dot" Width="34" Height="34" VerticalAlignment="Top" Cursor="Hand" Background="Transparent">
        <Path x:Name="Pulse" Stretch="Fill" Opacity="0" IsHitTestVisible="False"/>
        <Path x:Name="DotBg" Stretch="Fill" StrokeThickness="1"/>
        <Path x:Name="Bell" Width="19" Height="19" Stretch="Uniform" HorizontalAlignment="Center" VerticalAlignment="Center" IsHitTestVisible="False"/>
        <Border x:Name="Badge" Visibility="Collapsed" Background="#1F1F1F" CornerRadius="7" MinWidth="14" Height="14"
                HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,-5,-5,0" Padding="3,0" IsHitTestVisible="False">
          <TextBlock x:Name="BadgeText" Text="2" FontFamily="Segoe UI" FontSize="9" FontWeight="Bold" Foreground="#FFD60A"
                     HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
      </Grid>
      <Border x:Name="Card" Visibility="Collapsed" Margin="8,0,0,0" Width="330" CornerRadius="10"
              Background="#F2201F1D" BorderBrush="#FFD60A" BorderThickness="1" Padding="12,9,8,11">
        <Border.Effect>
          <DropShadowEffect BlurRadius="12" ShadowDepth="2" Opacity="0.4"/>
        </Border.Effect>
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="*"/>
            <ColumnDefinition Width="Auto"/>
          </Grid.ColumnDefinitions>
          <StackPanel Grid.Column="0">
            <TextBlock x:Name="TitleText" Text="Claude Code needs permission" FontFamily="Segoe UI" FontSize="13"
                       FontWeight="SemiBold" Foreground="#F7F3EC"/>
            <StackPanel x:Name="Rows"/>
          </StackPanel>
          <TextBlock x:Name="DismissBtn" Grid.Column="1" Text="&#xD7;" FontFamily="Segoe UI" FontSize="16"
                     Foreground="#9E988F" Margin="8,-4,2,0" Cursor="Hand" VerticalAlignment="Top" ToolTip="Hide"/>
        </Grid>
      </Border>
    </StackPanel>
  </Grid>
</Window>
'@

    $window     = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $Xaml))
    $dot        = $window.FindName('Dot')
    $pulse      = $window.FindName('Pulse')
    $dotBg      = $window.FindName('DotBg')
    $bell       = $window.FindName('Bell')
    $badge      = $window.FindName('Badge')
    $badgeText  = $window.FindName('BadgeText')
    $card       = $window.FindName('Card')
    $titleText  = $window.FindName('TitleText')
    $rows       = $window.FindName('Rows')
    $dismissBtn = $window.FindName('DismissBtn')

    $pulseScale = [System.Windows.Media.ScaleTransform]::new(1.0, 1.0)
    $pulse.RenderTransform = $pulseScale
    $pulse.RenderTransformOrigin = [System.Windows.Point]::new(0.5, 0.5)
    $dotScale = [System.Windows.Media.ScaleTransform]::new(1.0, 1.0)
    $dotMove = [System.Windows.Media.TranslateTransform]::new(0, 0)
    $dotGroup = [System.Windows.Media.TransformGroup]::new()
    $dotGroup.Children.Add($dotScale)
    $dotGroup.Children.Add($dotMove)
    $dot.RenderTransform = $dotGroup
    $dot.RenderTransformOrigin = [System.Windows.Point]::new(0.5, 0.5)
    $bellRotate = [System.Windows.Media.RotateTransform]::new(0)
    $bell.RenderTransform = $bellRotate
    $bell.RenderTransformOrigin = [System.Windows.Point]::new(0.5, 0.1)

    $MonoFont = [System.Windows.Media.FontFamily]::new('Consolas')
    $UiFont   = [System.Windows.Media.FontFamily]::new('Segoe UI')

    $Player = $null
    try {
        $wav = Join-Path $env:WINDIR 'Media\Windows Notify System Generic.wav'
        if (Test-Path -LiteralPath $wav) { $Player = New-Object System.Media.SoundPlayer($wav); $Player.Load() }
    } catch { $Player = $null }

    # Position: saved spot if it is still on a screen, otherwise the top-left corner.
    $placed = $false
    if ($null -ne $Config.left -and $null -ne $Config.top) {
        try {
            $l = [double]$Config.left
            $t = [double]$Config.top
            $vl = [System.Windows.SystemParameters]::VirtualScreenLeft
            $vt = [System.Windows.SystemParameters]::VirtualScreenTop
            $vw = [System.Windows.SystemParameters]::VirtualScreenWidth
            $vh = [System.Windows.SystemParameters]::VirtualScreenHeight
            if ($l -ge $vl -and $l -le ($vl + $vw - 40) -and $t -ge $vt -and $t -le ($vt + $vh - 40)) {
                $window.Left = $l
                $window.Top = $t
                $placed = $true
            }
        } catch { }
    }
    if (-not $placed) { Set-DefaultPosition }
    $HomeLeft = $window.Left
    $HomeTop = $window.Top
    $window.Add_SizeChanged({ try { Set-OnScreen } catch { Write-Log ('size: ' + $_.Exception.Message) } })

    # Keep it out of Alt+Tab, and remember the window handle for staying on top.
    $window.Add_SourceInitialized({
        try {
            $script:Hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($window)).Handle
            [ClaudeAlertNative]::MakeToolWindow($script:Hwnd)
        } catch { Write-Log ('SourceInitialized: ' + $_.Exception.Message) }
    })

    # Click the bell = show/hide the card. Drag the bell = move the widget.
    $dot.Add_MouseLeftButtonDown({
        param($s, $e)
        try {
            $l0 = $window.Left
            $t0 = $window.Top
            try { $window.DragMove() } catch { }
            if ([Math]::Abs($window.Left - $l0) -gt 3 -or [Math]::Abs($window.Top - $t0) -gt 3) {
                $Config.left = $window.Left
                $Config.top = $window.Top
                $script:HomeLeft = $window.Left
                $script:HomeTop = $window.Top
                Save-Config
            } elseif ($script:Pending.Count -gt 0 -and -not $script:Acked) {
                $script:Acked = $true
                $script:CardDismissed = $false
                $script:CardShrunk = $false
                Update-UI
            } else {
                Toggle-Card
            }
            $e.Handled = $true
        } catch { Write-Log ('click: ' + $_.Exception.Message) }
    })

    $dismissBtn.Add_MouseLeftButtonUp({
        param($s, $e)
        try {
            if ($script:Pending.Count -gt 0) { $script:CardDismissed = $true } else { $script:InfoUntil = [datetime]::MinValue }
            Update-UI
            $e.Handled = $true
        } catch { Write-Log ('dismiss: ' + $_.Exception.Message) }
    })

    # Right-click menu
    $menu     = New-Object System.Windows.Controls.ContextMenu
    $miTest   = New-MenuItem 'Send a test alert'
    $miCustom = New-MenuItem 'Customize...'
    $miSound  = New-MenuItem 'Play a sound'
    $miSound.IsCheckable = $true
    $miSound.IsChecked = [bool]$Config.sound
    $miClear  = New-MenuItem 'Clear alerts'
    $miReset  = New-MenuItem 'Move back to the top-left corner'
    $miFolder = New-MenuItem 'Open settings folder'
    $miQuit   = New-MenuItem 'Quit Claude Alert'
    [void]$menu.Items.Add($miCustom)
    [void]$menu.Items.Add($miTest)
    [void]$menu.Items.Add($miSound)
    [void]$menu.Items.Add($miClear)
    [void]$menu.Items.Add($miReset)
    [void]$menu.Items.Add((New-Object System.Windows.Controls.Separator))
    [void]$menu.Items.Add($miFolder)
    [void]$menu.Items.Add($miQuit)
    $dot.ContextMenu = $menu

    $miTest.Add_Click({ try { Add-TestAlert; Commit-Changes } catch { Write-Log ('test: ' + $_.Exception.Message) } })
    $miCustom.Add_Click({ try { Open-Settings } catch { Write-Log ('customize: ' + $_.Exception.ToString()) } })
    $miSound.Add_Click({ try { $Config.sound = [bool]$miSound.IsChecked; Save-Config } catch { } })
    $miClear.Add_Click({ try { $script:Pending.Clear(); $script:Dirty = $true; Commit-Changes } catch { } })
    $miReset.Add_Click({ try { Set-DefaultPosition; $Config.left = $null; $Config.top = $null; Save-Config } catch { } })
    $miFolder.Add_Click({ try { Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $AppDir + '"') } catch { } })
    $miQuit.Add_Click({ try { $window.Close() } catch { } })

    # Pull events off the listener queue a few times a second.
    $Queue = New-Object 'System.Collections.Concurrent.ConcurrentQueue[string]'
    $drain = New-Object System.Windows.Threading.DispatcherTimer
    $drain.Interval = [TimeSpan]::FromMilliseconds(120)
    $drain.Add_Tick({
        try {
            $msg = $null
            $n = 0
            while ($n -lt 200 -and $Queue.TryDequeue([ref]$msg)) {
                $n++
                try { Handle-Event $msg } catch { Write-Log ('event error: ' + $_.Exception.Message) }
                if ($script:QuitRequested) { break }
            }
            if ($script:QuitRequested) { $window.Close(); return }
            Commit-Changes
        } catch { Write-Log ('drain: ' + $_.Exception.Message) }
    })

    # Once a second: refresh "12s ago", expire test/stale alerts, auto-shrink, stay on top.
    $tick = New-Object System.Windows.Threading.DispatcherTimer
    $tick.Interval = [TimeSpan]::FromSeconds(1)
    $tick.Add_Tick({
        try {
            $now = Get-Date
            if ($script:ConfigDirty) { $script:ConfigDirty = $false; Save-Config }
            Remove-Pending { ($null -ne $_.ExpiresAt -and $_.ExpiresAt -lt $now) -or (($now - $_.Time).TotalHours -ge $StaleHours) }

            if ($script:Pending.Count -gt 0 -and $AutoShrink -gt 0 -and -not $script:CardDismissed -and -not $script:CardShrunk -and -not $script:ManualOpen) {
                $idleMs = [double][ClaudeAlertNative]::IdleMilliseconds()
                $sinceMs = ($now - $script:AlertShownAt).TotalMilliseconds
                if ($null -eq $script:FirstActiveAt -and $idleMs -lt ($sinceMs - 300)) { $script:FirstActiveAt = $now }
                if ($null -ne $script:FirstActiveAt -and ($now - $script:FirstActiveAt).TotalSeconds -ge $AutoShrink) {
                    $script:CardShrunk = $true
                    $script:Dirty = $true
                }
            }

            if ($script:InfoUntil -ne [datetime]::MinValue -and $script:InfoUntil -le $now) {
                $script:InfoUntil = [datetime]::MinValue
                $script:Dirty = $true
            }

            if ($script:Pending.Count -gt 0 -and -not $script:Acked -and ($now - $script:LastChime).TotalSeconds -ge 6) {
                $script:LastChime = $now
                Play-Chime
            }

            if ($script:Dirty) { $script:Dirty = $false; Update-UI }
            elseif ($script:Pending.Count -gt 0 -and $card.Visibility -eq 'Visible') { Update-Rows }

            if ($script:Hwnd -ne [IntPtr]::Zero -and -not $menu.IsOpen) { [ClaudeAlertNative]::KeepOnTop($script:Hwnd) }
        } catch { Write-Log ('tick: ' + $_.Exception.Message) }
    })

    # Start listening for Claude Code on a background thread.
    $Runspace = [runspacefactory]::CreateRunspace()
    $Runspace.Open()
    $Server = [powershell]::Create()
    $Server.Runspace = $Runspace
    [void]$Server.AddScript($ServerLoop.ToString()).AddArgument($Listener).AddArgument($Queue)
    [void]$Server.BeginInvoke()

    $app = New-Object System.Windows.Application
    $app.ShutdownMode = 'OnMainWindowClose'
    $app.Add_DispatcherUnhandledException({
        param($s, $e)
        Write-Log ('Unhandled: ' + $e.Exception.ToString())
        $e.Handled = $true
    })

    Apply-Look
    $drain.Start()
    $tick.Start()
    Write-Log ('Claude Alert started, listening on 127.0.0.1:' + $Port)
    [void]$app.Run($window)

    $drain.Stop()
    $tick.Stop()
    if ($ConfigDirty) { Save-Config }
    try { $Listener.Stop() } catch { }
    Write-Log 'Claude Alert stopped'
} catch {
    Write-Log ('Fatal: ' + $_.Exception.ToString())
    try {
        [void][System.Windows.MessageBox]::Show(('Claude Alert hit an error and closed:' + [Environment]::NewLine + $_.Exception.Message + [Environment]::NewLine + [Environment]::NewLine + 'Details: ' + $LogPath), 'Claude Alert')
    } catch { }
}
[Environment]::Exit(0)
