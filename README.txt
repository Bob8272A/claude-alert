Claude Alert
============

A small bell that sits in the top-left corner of your screen. When Claude Code stops
to ask for permission (or asks you a question, or wants you to approve a plan), the
bell grows, flashes like an alarm, chimes, and shows what it is asking for, e.g.

    Claude Code needs permission
    Bash: npm install express
    my-project  -  4s ago

Click the bell to silence the alarm, then answer in Claude Code as usual. The alert
clears itself once you have answered. It never answers prompts for you.

Works with Claude Code in the terminal, in VS Code, and in the Code tab of the Claude
desktop app. Regular Claude chats can't send these events, so they won't trigger it.
Needs Windows 10/11 and Claude Code 2.1.63 or newer (run "claude update" if older).


INSTALL
  1. Extract the whole zip to a folder.
  2. Double-click Install.cmd. (If Windows asks whether to run it, choose Run.)
  3. A test alert appears in the top-left corner.
  It starts automatically when you sign in. Start menu > "Claude Alert" starts it by hand.
  Running Install.cmd again updates it.

UNINSTALL
  Double-click Uninstall.cmd (a copy is also kept in %LOCALAPPDATA%\ClaudeAlert).


USING IT
  - During an alarm, click the bell to silence it. It shrinks back but keeps its alert
    color until you answer in Claude Code.
  - Otherwise, click the bell to show or hide the details card.
  - Drag the bell to move it. Right-click > "Move back to the top-left corner" to reset.
  - Right-click > Customize... to change the icon, shape, sizes, colors, flash style
    and flash speed. Changes apply right away and are saved for next time.
  - Right-click also has: test alert, sound on/off, clear alerts, settings folder, quit.
  - With 2+ things waiting, the bell shows a count and the card lists up to 3.
  - Once you've been active for 30 seconds with the card open, the card hides itself
    so it isn't in your way.


SETTINGS  (%LOCALAPPDATA%\ClaudeAlert\config.json, then right-click > Quit and restart)
  sound               true or false (chimes on arrival and every 6 s until you click)
  autoShrinkSeconds   seconds of you being active before the card hides (0 = never)
  idleOpacity         how solid the bell is when nothing is waiting (0.2 to 1.0)
  shape               circle, rounded, square, diamond, hexagon, none
  icon                bell, exclamation, star, lightning, heart, chat
  bellSize            normal size in pixels (20 to 96)
  alarmSize           size during an alert (24 to 160)
  idleColor, idleIconColor, alertColor, flashColor, alertIconColor    like "#FFD60A"
  flashStyle          flash, color, ring, swing, bounce, grow, blink, steady
  flashSpeed          milliseconds per half flash, lower is faster (200 to 1500)
  debug               true writes every event to widget.log


HOW IT WORKS
  Install.cmd adds "http" hooks to your Claude Code user settings
  (%USERPROFILE%\.claude\settings.json, backed up first) for these events:
  PermissionRequest, PreToolUse, PostToolUse, Notification, UserPromptSubmit, Stop,
  SubagentStop, SessionEnd. Each one sends a small JSON message to
  http://127.0.0.1:47823/hook. The widget listens only on your own computer.

  If you quit the widget but keep the hooks, Claude Code may show a small
  "hook error" note now and then. Start the widget again, or run Uninstall.cmd.

TROUBLESHOOTING
  - Nothing happens: right-click the bell > "Send a test alert". If that works, restart
    your Claude Code session so it reloads the hooks.
  - Errors are written to %LOCALAPPDATA%\ClaudeAlert\widget.log

More details: https://github.com/Bob8272A/claude-alert
