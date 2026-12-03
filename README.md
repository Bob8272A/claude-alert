# Claude Alert

**A tiny always-on-top bell for Windows that turns into a flashing alarm when Claude Code needs your permission.**

Claude Code often stops in the middle of a task to ask *"Can I run this command?"*. If you've switched to another window, you might not notice for a while. Claude Alert keeps a small bell in the corner of your screen. When Claude Code is waiting on you, the bell grows, flashes and chimes, and a card shows exactly what it wants to do. Click the bell to silence it, then answer in Claude Code as usual.

<p align="center">
  <img src="docs/preview.svg" alt="Illustration: the small idle bell, and the enlarged flashing bell next to a card reading 'Claude Code needs permission, Bash: npm install express, my-project, 4s ago'" width="720">
</p>

<sub>Illustration of the widget (idle on the left, alarm on the right), using the default colors.</sub>

---

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Install](#install)
- [Using it](#using-it)
- [Customizing](#customizing)
- [How it works](#how-it-works)
- [What the installer changes](#what-the-installer-changes)
- [Privacy and safety](#privacy-and-safety)
- [Limitations](#limitations)
- [Troubleshooting](#troubleshooting)
- [Uninstall](#uninstall)
- [Project layout](#project-layout)
- [License](#license)

## Features

- **Always visible, never in the way.** A small bell (34 px by default) sits in the top-left corner above every other window. It stays out of the taskbar and Alt+Tab, and it doesn't pull focus away from what you're typing when an alert appears.
- **Alarm mode when Claude Code needs you.** The bell grows (to 88 px by default) and flashes between two colors with a pulsing ring. It chimes as soon as a request arrives, then again every 6 seconds until you click it.
- **Click to silence.** One click stops the flashing and the chime, and the bell shrinks back to its normal size. It keeps its alert color until you answer in Claude Code, so you can still see that something's waiting.
- **Shows what's being asked.** A card next to the bell shows each request: the tool and its command or file (for example `Bash: npm install express` or `Edit: App.tsx`), the project folder, and how long it's been waiting.
- **Understands different kinds of request:**
  - permission prompts → "Claude Code needs permission"
  - questions from Claude (`AskUserQuestion`) → "Claude Code has a question"
  - plans waiting for approval (`ExitPlanMode`) → "Claude Code wants plan approval"
  - MCP servers asking for input → "Claude Code needs your input"
- **Several sessions at once.** With more than one request waiting, across any number of Claude Code sessions, the bell shows a count and the card lists up to three of them.
- **Clears itself.** Once you answer, the alert goes away without you doing anything else (see [How it works](#how-it-works)).
- **Fully customizable.** The Customize window has 6 icons, 6 background shapes, 6 color themes plus your own colors, 8 flash styles, and settings for sizes, flash speed and idle opacity. Changes show up straight away.
- **Polite when you're busy.** If you've been using the computer for 30 seconds with the card open, the card shrinks back so it isn't covering anything.
- **Movable.** Drag the bell anywhere, on any monitor. If it would grow past a screen edge during an alarm, it moves back onto the screen.
- **Starts with Windows**, and nothing extra needs installing: it's plain PowerShell and WPF, both built into Windows.

## Requirements

| What | Version |
| --- | --- |
| Windows | 10 (version 1809 or later) or 11 |
| Windows PowerShell | 5.1. Every supported Windows already has it. |
| [Claude Code](https://docs.claude.com/en/docs/claude-code/overview) | **2.1.63 or newer**, the first version with HTTP hooks. Run `claude update` if yours is older. |

It works with Claude Code wherever it runs on that PC: in a terminal, in the VS Code extension, or in the **Code** tab of the Claude desktop app.

## Install

1. Open the [latest release](../../releases/latest) and download **Source code (zip)**. You can also use the green **Code → Download ZIP** button on this page, or clone the repo.
2. Extract the whole folder. Windows needs to be able to see `ClaudeAlert.ps1` next to `Install.cmd`, so don't run the installer from inside the zip.
3. Double-click **`Install.cmd`**. If Windows SmartScreen asks, choose **More info → Run anyway**.
4. Watch the top-left corner of your screen: a test alert should appear within a few seconds.

You only need to install it once. After that it starts when you sign in, and you can also start it from the Start menu (**Claude Alert**). Running `Install.cmd` again updates it: it closes the running copy first.

> `Install.cmd` only runs `Install.ps1` with `-ExecutionPolicy Bypass` for that one run. It doesn't change your PowerShell execution policy.

## Using it

| Action | What happens |
| --- | --- |
| A request arrives | Bell grows, flashes and chimes. The details card opens. |
| **Click** the bell during an alarm | Silences it. The flashing and chime stop and the bell shrinks, but it keeps its alert color until you answer. |
| **Click** the bell otherwise | Shows or hides the details card ("All clear" if nothing is waiting). |
| Click **×** on the card | Hides the card. |
| **Drag** the bell | Moves it. The new position is remembered. |
| **Right-click** the bell | Opens the menu (see below). |
| Answer in Claude Code | The alert clears automatically. |

**Right-click menu**

- **Customize...** opens the appearance settings
- **Send a test alert** shows a fake permission request for 12 seconds
- **Play a sound** turns the chime on or off
- **Clear alerts** dismisses everything that's currently waiting
- **Move back to the top-left corner**
- **Open settings folder**
- **Quit Claude Alert**

## Customizing

Right-click the bell and choose **Customize...**. Every change applies immediately and is saved. The window also has **Preview alert** (to try the current look) and **Reset to defaults** buttons.

| Setting | Options |
| --- | --- |
| Icon | Bell, exclamation mark, star, lightning bolt, heart, chat bubble |
| Background shape | Circle, rounded square, square, diamond, hexagon, none (icon only) |
| Normal size | 20 – 96 px |
| Size during an alert | 24 – 160 px |
| Opacity when idle | 20 – 100 % |
| Color themes | Classic yellow, Orange, Ocean, Forest, Purple, Dark |
| Custom colors | Idle color, idle icon, alert color, the color the alert flashes to, alert icon |
| Flash style | Color flash + ring, color flash only, expanding ring, swinging icon, bounce, grow and shrink, blink, no animation |
| Flash time | 200 – 1500 ms per half-flash. Lower is faster. |

The fastest flash allowed is 200 ms per half-flash (2.5 flashes a second). That limit keeps it below the 3-flashes-a-second threshold that can trigger photosensitive seizures.

### `config.json`

Everything is also stored in `%LOCALAPPDATA%\ClaudeAlert\config.json`. If you edit the file by hand, restart the widget afterwards (right-click → Quit, then Start menu → Claude Alert). Values that are missing or invalid are replaced with the defaults.

| Key | Default | Meaning |
| --- | --- | --- |
| `sound` | `true` | Chime when a request arrives, and every 6 s until you click |
| `autoShrinkSeconds` | `30` | How long you need to have been active before the card shrinks back (`0` = never) |
| `idleOpacity` | `0.9` | How opaque the bell is when nothing is waiting (0.2 – 1.0) |
| `shape` | `circle` | `circle`, `rounded`, `square`, `diamond`, `hexagon`, `none` |
| `icon` | `bell` | `bell`, `exclamation`, `star`, `lightning`, `heart`, `chat` |
| `bellSize` | `34` | Normal size in pixels |
| `alarmSize` | `88` | Size during an alarm, in pixels |
| `idleColor` / `idleIconColor` | `#E6B422` / `#3A2E00` | Colors when nothing is waiting |
| `alertColor` / `flashColor` / `alertIconColor` | `#FFD60A` / `#FF2D1E` / `#2B2100` | Alarm colors (it flashes between the first two) |
| `flashStyle` | `flash` | `flash`, `color`, `ring`, `swing`, `bounce`, `grow`, `blink`, `steady` |
| `flashSpeed` | `330` | Milliseconds per half-flash (200 – 1500) |
| `left` / `top` | `null` | Saved position (`null` = top-left corner of the main screen) |
| `debug` | `false` | Write every hook event to `widget.log` |

## How it works

Claude Code has [hooks](https://code.claude.com/docs/en/hooks). These are settings that make it call out to something when certain events happen. The installer adds **HTTP hooks** to your Claude Code user settings. They send each event, as a small JSON message, to a listener that the widget runs on your own computer, at `http://127.0.0.1:47823/hook`.

```mermaid
flowchart LR
    CC["Claude Code<br/>(terminal, VS Code, desktop app)"] -- "hook event (JSON)<br/>POST 127.0.0.1:47823/hook" --> L["Listener thread<br/>replies 200 OK immediately"]
    L -- queue --> UI["Widget (WPF window)<br/>tracks what's waiting"]
    UI --> B(("Bell / alarm<br/>+ details card"))
```

The listener runs on its own thread and answers every request straight away with an empty `200 OK`, so it never slows Claude Code down. Each event then goes onto a queue, and the window processes the queue a few times a second.

| Hook event | What the widget does with it |
| --- | --- |
| `PermissionRequest` | Adds an alert with the tool name and its command or file. This is the main trigger and it fires right away. |
| `PreToolUse` | If Claude starts a new tool call 2 s or more after a prompt appeared, that prompt must have been answered, so the alert clears. Also catches `AskUserQuestion` (questions from Claude). |
| `PostToolUse` | Clears the alert for the tool that just finished. |
| `Notification` | Backup trigger for permission prompts, and for MCP servers asking you for input, in case nothing else has already raised an alert. |
| `UserPromptSubmit`, `Stop`, `SessionEnd` | Clear every alert for that session: you typed something, Claude finished, or the session ended. |
| `SubagentStop` | Clears alerts that came from that subagent. |

Each alert belongs to a Claude Code session (and a subagent, where there is one), so several sessions can each have their own alert at the same time. An alert that is somehow never cleared is dropped after 12 hours.

Claude Alert **only watches**. Its listener always replies with an empty response, which tells Claude Code to carry on normally. It never approves or denies anything for you.

## What the installer changes

`Install.cmd` (which runs `Install.ps1`) does the following:

1. Checks your Claude Code version, if `claude` is on your PATH.
2. Closes any copy of Claude Alert that is already running.
3. Copies `ClaudeAlert.ps1`, the uninstaller and the readme to **`%LOCALAPPDATA%\ClaudeAlert\`**.
4. **Backs up** your Claude Code user settings to `%USERPROFILE%\.claude\settings.json.backup-<date>`. It then adds one HTTP hook (`http://127.0.0.1:47823/hook`, 5 s timeout) for each event in the table above. Your existing settings and hooks are kept, and running the installer again replaces its own hooks rather than adding duplicates. It respects `CLAUDE_CONFIG_DIR`, and if you use `allowedHttpHookUrls` it adds the hook URL to that list.
5. Adds a **Claude Alert** shortcut to your Startup folder and the Start menu. The shortcut starts the widget through `conhost.exe --headless`, so no console window ever appears.
6. Starts the widget and sends a test alert.

It doesn't need administrator rights and doesn't touch anything outside your own user profile.

## Privacy and safety

- **Nothing leaves your computer.** The listener only accepts connections from `127.0.0.1`, and the widget makes no network requests of its own.
- **Web pages can't use it.** Requests that carry a browser `Origin` header are ignored, and the quit and test commands also need a custom header that browsers can't send without permission.
- **It never answers for you.** It only watches events; see [How it works](#how-it-works).
- **Logs are local.** `%LOCALAPPDATA%\ClaudeAlert\widget.log` records startup and errors. It only records hook events if you turn on `debug`.

## Limitations

- **Windows only.** It's built on WPF and Windows PowerShell.
- **Claude Code only.** Ordinary chats on claude.ai or in the Claude app can't send hook events, so they won't trigger it.
- **Long-running commands.** If you approve a command that takes a while, such as a big install, the bell can stay in its alert color until the command finishes, because Claude Code doesn't send an event at the moment you click "Yes". The alarm itself still stops when you click the bell.
- **If you quit the widget but keep the hooks**, Claude Code may show a small "hook error" note now and then, since nothing is listening. Start Claude Alert again, or uninstall it.

## Troubleshooting

| Problem | What to try |
| --- | --- |
| No bell after installing | Look in `%LOCALAPPDATA%\ClaudeAlert\widget.log`, then start it from Start menu → Claude Alert. |
| "Claude Alert is already running" | It's already running: look in the top-left corner, or on the monitor where you last left it. |
| Test alert works but Claude Code doesn't trigger it | Restart your Claude Code session so it reloads its settings, and check you're on 2.1.63 or newer (`claude --version`). |
| Bell went off screen | Right-click → Move back to the top-left corner. If you can't find it, delete `left` and `top` from `config.json` and restart it. |
| Chime is annoying | Right-click → uncheck **Play a sound**. |
| Something else | Set `"debug": true` in `config.json`, restart, try again, and look at `widget.log`. |

## Uninstall

Double-click **`Uninstall.cmd`**. There's also a copy in `%LOCALAPPDATA%\ClaudeAlert`. It:

- closes the widget
- removes only Claude Alert's hooks from your Claude Code settings, after making another backup
- deletes the Startup and Start menu shortcuts and the `%LOCALAPPDATA%\ClaudeAlert` folder

## Project layout

| File | What it is |
| --- | --- |
| `ClaudeAlert.ps1` | The widget: local listener, alert tracking, the bell and alarm, the details card, the Customize window |
| `Install.ps1` / `Install.cmd` | Installer and its double-click launcher |
| `Uninstall.ps1` / `Uninstall.cmd` | Uninstaller and its double-click launcher |
| `README.txt` | Short plain-text guide that ships inside the zip |
| `docs/preview.svg` | The illustration at the top of this page |

All `.ps1` and `.cmd` files are plain ASCII with Windows (CRLF) line endings, which keeps Windows PowerShell 5.1 and `cmd.exe` happy. `.gitattributes` makes sure they stay that way.

## License

[MIT](LICENSE)

*Claude Alert is an independent project. It isn't made or endorsed by Anthropic.*
