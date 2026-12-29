#!/bin/zsh
set -e
cd "$(dirname "$0")"
open -a TextEdit ./SETUP_GUIDE.txt 2>/dev/null || true

echo "=== PART 1: DISCORD & VENCORD SETUP ==="
if pgrep -x "Discord" >/dev/null 2>&1; then
    osascript -e 'tell application "Discord" to quit' >/dev/null 2>&1 || true
    sleep 3
    killall -9 Discord >/dev/null 2>&1 || true
fi

V_PRE="false"
if [ "$V_PRE" = "true" ] || [ -e "/Applications/Discord.app/Contents/Resources/_app.asar" ] || ls "$HOME/Library/Application Support/discord/"app-*/Discord.app/Contents/Resources/_app.asar >/dev/null 2>&1; then
    V_PRE="true"
fi
if [ -d "/Applications/Discord.app" ]; then
    rm -rf "/Applications/Discord.app"
fi

echo "Downloading and installing the latest Discord..."
TMP_DMG=$(mktemp -d)
curl -fSL "https://discord.com/api/download?platform=osx" -o "$TMP_DMG/Discord.dmg"
hdiutil attach "$TMP_DMG/Discord.dmg" -nobrowse -quiet
cp -R "/Volumes/Discord/Discord.app" "/Applications/Discord.app"
hdiutil detach "/Volumes/Discord" -quiet
rm -rf "$TMP_DMG"
xattr -dr com.apple.quarantine "/Applications/Discord.app" 2>/dev/null || true

if [ "$V_PRE" = "true" ] || [ -e "/Applications/Discord.app/Contents/Resources/_app.asar" ] || ls "$HOME/Library/Application Support/discord/"app-*/Discord.app/Contents/Resources/_app.asar >/dev/null 2>&1; then
    echo "Vencord is already installed on this Mac. Proceeding automatically..."
    USE_VW="Y"
else
    echo -n "1) Do you know what Vencord is and how to use it? (Y/N): "
    read -r KNOWS_V
    echo -n "2) Would you like to install Vencord on your computer now? (Y/N): "
    read -r INST_V
    if [[ "$INST_V" =~ ^[yY] ]]; then
        echo -n "3) Do you want to use Vencord auto-patching with this Watchdog? (Y/N): "
        read -r USE_VW
    else
        USE_VW="N"
    fi
fi

echo "=== PART 2: BUILDING DISCORD WATCHDOG APP ==="
APP_DIR="/Applications/Discord Watchdog.app"
killall -9 DiscordWatchdog 2>/dev/null || true
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

[ -f "./.AppIcon.icns" ] && cp "./.AppIcon.icns" "$APP_DIR/Contents/Resources/.AppIcon.icns" && rm -rf /tmp/WD_ex.iconset && chflags hidden "$APP_DIR/Contents/Resources/.AppIcon.icns" "$APP_DIR/Contents/Resources/.MenuBarIcon.png" 2>/dev/null || true && iconutil -c iconset "$APP_DIR/Contents/Resources/.AppIcon.icns" -o /tmp/WD_ex.iconset && sips -s format png -z 36 36 "$(ls -S /tmp/WD_ex.iconset/*.png | head -n 1)" --out "$APP_DIR/Contents/Resources/.MenuBarIcon.png" >/dev/null && rm -rf /tmp/WD_ex.iconset && chflags hidden "$APP_DIR/Contents/Resources/.AppIcon.icns" "$APP_DIR/Contents/Resources/.MenuBarIcon.png" 2>/dev/null || true

case "$USE_VW" in
    [yY]*)
        cp ./patch-vencord.sh "$APP_DIR/Contents/Resources/patch-vencord.sh"
        chmod +x "$APP_DIR/Contents/Resources/patch-vencord.sh"
        "$APP_DIR/Contents/Resources/patch-vencord.sh" || true
        ;;
    *)
        printf '#!/bin/zsh\nexit 0\n' > "$APP_DIR/Contents/Resources/patch-vencord.sh"
        chmod +x "$APP_DIR/Contents/Resources/patch-vencord.sh"
        ;;
esac

swiftc -parse-as-library ./menubar_toggle.swift -o "$APP_DIR/Contents/MacOS/DiscordWatchdog"
chmod +x "$APP_DIR/Contents/MacOS/DiscordWatchdog"

cat << 'PLIST' > "$APP_DIR/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://apple.com">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>DiscordWatchdog</string>
    <key>CFBundleIconFile</key><string>.AppIcon</string>
    <key>CFBundleIdentifier</key><string>com.user.discordwatchdog</string>
    <key>CFBundleName</key><string>Discord Watchdog</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

xattr -cr "$APP_DIR"
codesign --force --deep --sign - "$APP_DIR"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_DIR"
osascript -e 'tell application "System Events" to delete (every login item whose name is "Discord Watchdog")' 2>/dev/null || true
osascript -e 'tell application "System Events" to make login item at end with properties {path:"/Applications/Discord Watchdog.app", hidden:false}'

open -a "/Applications/Discord Watchdog.app"
open -a "/Applications/Discord.app"
echo "Setup Complete."
