# macOS Discord Watchdog & Optional Vencord Auto-Patcher

Keeps Discord open 24/7 on macOS, prevents your MacBook from sleeping or marking you Idle/AFK during Discord voice calls, displays a crisp amber dot in the bottom-right corner of the menu bar icon after 90 seconds of inactivity, and optionally installs and auto-patches Vencord.

## Features
- **24/7 Auto-Relaunch:** Checks every 5 seconds and automatically reopens Discord if it closes or crashes.
- **Anti-Sleep & Anti-AFK in Voice Calls:** Keeps your MacBook awake during Discord voice channels (`caffeinate` + passive mouse heartbeat after 90 seconds of inactivity) without ever locking your keyboard.
- **90-Second Idle Amber Dot:** Displays a small amber dot in the bottom-right corner of the menu bar icon after 90 seconds of inactivity and clears it immediately when you move your mouse or type.
- **Optional Vencord Auto-Patcher:** Downloads the newest macOS Discord updates and automatically re-patches Vencord only when Discord is minimized or closed and your mic is inactive.

## Installation & Vencord Prompts
1. Download or clone this repository and double-click **`Install Discord Watchdog.command`** (it automatically opens **`SETUP_GUIDE.txt`** with full instructions).
2. If Vencord is **not** already installed on your Mac, the installer will ask:
   - `1) Do you know what Vencord is and how to use it? (Y/N)`
   - `2) Would you like to install Vencord on your computer now? (Y/N)`
   - `3) Do you want to use Vencord auto-patching with this Watchdog? (Y/N)`
3. **Auto-Skip:** If Vencord is already installed on your computer, the installer detects it automatically and skips those questions.

## Menu Bar Controls
- **Turn Watchdog OFF:** Click the menu bar icon and select **Turn Watchdog OFF** to stop all background activity, unregister the login item, and quit completely.
- **Turn Watchdog ON:** Press **Command + Space**, type **Discord Watchdog**, and press **Enter** (or open it from `/Applications`).
- **Reset Watchdog:** Automatically stops and relaunches a fresh instance into your menu bar with no manual steps.
- **Uninstall Watchdog:** Unregisters background permissions, removes the app from `/Applications` and Login Items, and quits cleanly.

## Required macOS Permissions
- **System Events popup:** Click **Allow** (checks if the Discord window is open).
- **App Management popup:** Click **Allow** (updates Discord and Vencord).
- **Accessibility popup:** Open **System Settings -> Privacy & Security -> Accessibility** and toggle ON **Terminal**, **zsh**, and **Discord Watchdog**.
