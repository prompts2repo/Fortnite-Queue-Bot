# Fortnite Queue Bot 🎮

[![Version](https://img.shields.io/badge/version-7.1-purple.svg)](https://github.com/prompts2repo/Fortnite-Queue-Bot)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-blue.svg)](https://www.microsoft.com/windows)
[![Language](https://img.shields.io/badge/language-AutoHotkey%20v2-334455.svg)](https://www.autohotkey.com/)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

An automated matchmaking and queue cycle manager for **Fortnite**, built with **AutoHotkey v2**. Designed for **AFK event & pirate token farming** and early-game chest looting loops, featuring a native **Windows 11 Fluent UI**, **Human-like Anti-AFK Simulation**, **Real-Time Dashboard Engine Telemetry**, **DBNO Knock & Revive Detection**, **Dual-Banner Spectator Protection**, **Squad Auto-Leave** abandon detection, **Smart Multitasking** background support, **Resolution Presets**, and **Full Multi-Monitor Auto-Detection**.

---

## 🎯 Use Cases

- **AFK Pirate & Event Token Farming**: Automatically loops into matches to farm early-game chest openings and event tokens on repeat.
- **Hands-Free Matchmaking Loop**: Configurable in-game stay time (e.g., 3–8 minutes) and automatic return-to-lobby cooldown.
- **Uninterrupted Multitasking**: Work, browse, or watch streams on your computer—the bot interacts in the background and restores your active window and mouse cursor in milliseconds.

---

## 🌟 Key Features

- **Automated Post-Match Reward Claim & Screenshot Archiving**: Intelligently inspects the screen upon returning from a match (and before queuing up for a new match) to detect full-screen reward modals (such as `"TREASURE FOUND!"`, Battle Pass unlocks, or event rewards). Visually verifies the prominent pill-shaped `"CLAIM"` / `"CLAIM ALL"` button (`X: 0.50*fw`, `Y: 0.91*fh`) using dense cluster sampling and dark lettering contrast. Before dismissing the screen, captures a pristine, lossless screenshot of the rewarded items using native Windows GDI+ and archives it into `Rewards\Reward_YYYY-MM-DD_HH-mm-ss.png`. Clicks the claim button, waits for the reward animation to complete, and supports consecutive reward sequences (up to 5 popups) to guarantee that the lobby is completely unobstructed for seamless matchmaking loops. A convenient **VIEW REWARDS** button on the **LOGS** page provides immediate one-click access to your saved loot folder.
- **Dedicated Match Activity Log Tab**: A full-featured **LOGS** page displaying a live, chronological 2-column event table (`TIME` and `MATCH ACTIVITY / EVENT`). Includes a synchronized top-bar **Cycle Countdown** for instant correlation, one-click **Copy Logs** to clipboard, manual **Clear**, and automatic clearing when starting a new match queue to keep records clean and focused strictly on the current round.
- **Real-Time Dashboard Engine Telemetry**: Displays live Anti-AFK engine status under the **SYSTEM STATUS** card every 250ms (`Ground patrol active`, `Paused (Manual control - Press F10 to resume)`, `Paused (Fortnite window not focused)`, `Paused (Knocked down / DBNO detected)`, `Paused (Spectator mode detected)`, `Bus doors open: jumping in Xs`, `Diving: landing in Xs`, `Revived! Resuming patrol`), giving total visibility into bot operations.
- **Manual Control & In-Match Patrol Pause (<kbd>F10</kbd>)**: Pressing <kbd>F10</kbd> during an active match instantly releases all held movement keys and pauses automated mouse sweeps, giving you immediate manual control over your character without stopping the background match countdown timer. While manual control is active, teammate spectator emergency exits are safely suspended to avoid disrupting active gameplay, and ground patrol automatically resets for subsequent rounds upon returning to the lobby.
- **Local Knocked Down (DBNO) & Revive Detection**: Visually monitors the local player's bleed-out bar (`#BA2660`) using tightly calibrated HUD inner boundaries and dense 25-point cluster sampling with alive status verification (`DetectLocalPlayerAlive`). Completely eliminates false-positive DBNO pauses from ground textures, blood, or surrounding environment while the player has health or shields, automatically releases held WASD keys when legitimately downed, and tracks genuine teammate revives (health restored to green for >3.5s) with synchronized global timer tracking to seamlessly resume ground patrol.
- **Dual-Banner Spectator Recognition & Stutter-Free Motion**: High-performance dual-region grid sampler verifying both the white `"SPECTATING"` banner (`X: 0.40..0.54`, `Y: 0.017..0.057`) and lime-yellow teammate name (`#DFE02B`). Completely immune to compass degree markings, floor tiles, player skin boots, and quickbar keys. Mouse panning uses pure minimum-jerk mathematics with 1ms multimedia timers for silky smooth, stutter-free 60 FPS motion.
- **Lobby Return Verification & Retry Engine**: Guarantees that the bot has legitimately arrived in the Fortnite lobby before initiating the next match cycle. Visually detects the prominent neon-yellow PLAY button (`#F8FE2C`) across a 49-point sample grid centered on your calibrated `PlayBtn` coordinates. Includes an active in-match safety guard (verifying absence of in-game health/shield, knocked DBNO bar, and spectator HUD) and enhanced cluster density verification to completely eliminate false positives while still in match. If the exit action was dropped, blocked by UI lag, or failed to register, the bot automatically retries the exit sequence up to 3 times with a 20-second recovery delay between attempts. If the lobby is still unreachable after all 3 retries, an emergency recovery ESC sequence dismisses any stuck modals or confirmation dialogs before continuing safely.
- **Automated Battle Bus Driver Appreciation**: Automatically presses the configured emote/thank key (default: <kbd>B</kbd>) as soon as the Battle Bus green doors icon is visually detected upon departure, earning bonus XP every match before beginning the 13-second jump countdown.
- **Human-like Anti-AFK Simulation & Dynamic Match Timer**: Emulates authentic player behavior during active matches to prevent looking idle on team minimaps. The active in-match countdown triggers precisely when the Battle Bus green doors icon is visually detected (or safely falls back to start after a generous 2.5-minute loading buffer instead of 1 minute, preventing premature match countdowns during slow matchmaking). Features automated Battle Bus departure via 9x9 cluster skydiver detection, a 22-second steep dive descent toward the terrain with automatic horizon re-leveling, and localized high-activity ground patrols (continuous active WASD movement, smooth 360° sinusoidal camera sweeps with 1ms timer precision, curving directional strafes, evasive momentum hops, and continuous dual-phase camera steering throughout strides, impactful minimap arrow turns, and snappy 60-140ms natural cadence).
- **Rigorous Spectator Escape & Dead Protection Engine**: When a teammate begins actively spectating you while you are alive, the bot instantly detects the spectator eye HUD icon, triggers an emergency match bypass, leaves the match, and automatically re-queues. If YOU are eliminated and enter spectator mode watching a teammate, the bot intelligently detects the top-center spectator HUD, prevents false escapes, pauses simulated Anti-AFK inputs to avoid unintended camera spins or teammate cycling, automatically clamps the match countdown to 2 minutes, and seamlessly resumes Anti-AFK motion if rebooted.
- **Lifetime & Session Statistics**: Displays live session metrics (match duration, lobby delay, session rounds, current session uptime) as well as persistent lifetime statistics (total completed rounds across all sessions, cumulative program execution time) directly on the dashboard.
- **Squad Auto-Leave (Team Abandon Detection)**: Uses intelligent screen pixel detection to monitor the squad list. If all teammates abandon the match (or if you are left alone in the squad), the bot automatically aborts the match after the first 30 seconds and re-queues immediately without wasting time.
- **Smart Multitasking Mode**: Brings Fortnite to the foreground only for 2–3 seconds to click, then instantly restores your previous active window and mouse position. Includes an optional 3-second audio pre-alert.
- **Full Multi-Monitor Support**: Automatically detects which monitor runs Fortnite (left, right, top, or secondary) and normalizes coordinate offsets seamlessly.
- **1-Click Resolution Presets**: Instant coordinate setup for `1080p` (FHD), `1440p` (2K/QHD), `4K` (UHD), and an `Auto-Detect` button for dynamic scaling.
- **Fluent Gaming UI**: Smooth dark-mode interface (`#0B0E14`) with live round counters, match timers, lifetime metrics, and cycle status.
- **Smart Coordinate Helper (<kbd>F9</kbd>)**: Press <kbd>F9</kbd> in-game to copy exact button coordinates, and paste them directly into Settings (<kbd>Ctrl</kbd> + <kbd>V</kbd>).
- **Portable & Lightweight**: Zero disk files; all preferences and lifetime statistics persist directly in the Windows Registry (`HKCU\Software\FortniteQueueBot`).

---

## 🚀 Quick Start

### Option 1: Standalone Executable (Recommended)

1. Download **`FortniteQueueBot.exe`** from the [Releases](https://github.com/prompts2repo/Fortnite-Queue-Bot/releases) section.
2. Launch Fortnite, then run `FortniteQueueBot.exe`.

### Option 2: From Source

1. Install [AutoHotkey v2](https://www.autohotkey.com/v2/).
2. Run `FortniteQueueBot.ahk`.

---

## ⚙️ Configuration

In the **SETTINGS** tab:

- **Timings**: Set match duration (minutes to stay in game) and lobby delay (seconds before readying up).
- **Audio Alerts & In-Game Actions**: Enable or mute audible cues and sound alerts for matchmaking events, countdowns, and phase changes, and customize the in-game keybind used to automatically thank the Battle Bus driver upon departure (default: <kbd>B</kbd>) to earn bonus match XP.
- **Resolution**: Click your monitor preset (`1080p`, `1440p`, `4K`, or `Auto-Detect`), or customize button coordinates manually.
- Click **Save Settings** to persist your preferences.

---

## ⌨️ Hotkeys

|         Shortcut          | Action                         | Description                                                                                             |
| :-----------------------: | :----------------------------- | :------------------------------------------------------------------------------------------------------ |
| <kbd>F8</kbd> _(default)_ | **Start / Stop**               | Toggles the automated matchmaking cycle (can be changed to `L` or `9`).                                 |
|       <kbd>F7</kbd>       | **Bypass Match**               | Skips the remaining in-match countdown, immediately exits to lobby and queues up for a new match.       |
|      <kbd>F10</kbd>       | **Pause Patrol / Manual Play** | Toggles manual control during an active match, pausing automated movement while keeping match timer running. |
|       <kbd>F9</kbd>       | **Copy Coordinates**           | Copies in-game cursor coordinates to clipboard for easy pasting into Settings.                          |
|      <kbd>F12</kbd>       | **Exit**                       | Immediately closes the bot.                                                                             |
|      <kbd>Esc</kbd>       | **Emergency Stop**             | Halts the active queue cycle when the bot window is focused.                                            |

---

## 🔨 Building from Source

To compile the script into a standalone `.exe`:

1. Ensure [AutoHotkey v2](https://www.autohotkey.com/v2/) and `Ahk2Exe` are installed.
2. Run **`Compiler_EXE.bat`** to build `FortniteQueueBot.exe` with the bundled icon.

---

## ⚠️ Disclaimer

This tool is intended for personal automation and testing purposes. Please adhere to the terms of service of the games you play. Use responsibly.

---

## 📄 License

This project is licensed under the [MIT License](LICENSE).
