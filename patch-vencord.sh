#!/bin/zsh
if pgrep -x "Discord" > /dev/null; then
    IS_ACTIVE=$(osascript -e 'tell application "System Events" to tell process "Discord" to get (frontmost or (count of (windows whose value of attribute "AXMinimized" is false)) > 0)' 2>/dev/null)
    if [ "$IS_ACTIVE" = "true" ] || ioreg -r -c IOAudioEngine -d 1 2>/dev/null | grep -q "\"IOAudioEngineState\" = 1"; then
        exit 0
    fi
fi

APP_PATH="/Applications/Discord.app"
PLIST="$APP_PATH/Contents/Info.plist"
API_BASE="https://discord.com/api/updates/stable"
VC_BASE="https://github.com/Vendicated/Vencord/releases/latest/download"

if [ -f "$PLIST" ]; then
    LOCAL_VER=$(defaults read "$PLIST" CFBundleShortVersionString 2>/dev/null)
    API_JSON=$(curl -sL "${API_BASE}?platform=osx&version=${LOCAL_VER}")
    REMOTE_VER=$(echo "$API_JSON" | grep -o '"name":"[^"]*"' | head -n 1 | cut -d'"' -f4)
    UPDATE_URL=$(echo "$API_JSON" | grep -o '"url":"[^"]*"' | head -n 1 | cut -d'"' -f4)
    if [ -n "$REMOTE_VER" ] && [ "$REMOTE_VER" != "$LOCAL_VER" ] && [ -n "$UPDATE_URL" ]; then
        TMP_UPD=$(mktemp -d)
        curl -sL "$UPDATE_URL" -o "$TMP_UPD/discord_update.zip"
        if unzip -tq "$TMP_UPD/discord_update.zip" >/dev/null 2>&1; then
            if pgrep -x "Discord" > /dev/null; then
                osascript -e 'quit app "Discord"'
                sleep 4
                killall -9 Discord 2>/dev/null
            fi
            unzip -qo "$TMP_UPD/discord_update.zip" -d "$TMP_UPD"
            if [ -d "$TMP_UPD/Discord.app" ]; then
                rm -rf "$APP_PATH"
                mv "$TMP_UPD/Discord.app" "$APP_PATH"
            fi
        fi
        rm -rf "$TMP_UPD"
    fi
fi

RES_DIR=""
LATEST_HOST=$(ls -d "$HOME/Library/Application Support/discord/"app-*/Discord.app/Contents/Resources 2>/dev/null | sort -V | tail -n 1)
if [ -n "$LATEST_HOST" ] && [ -e "$LATEST_HOST/app.asar" ]; then
    RES_DIR="$LATEST_HOST"
elif [ -e "$APP_PATH/Contents/Resources/app.asar" ]; then
    RES_DIR="$APP_PATH/Contents/Resources"
fi

[ -z "$RES_DIR" ] && exit 0
[ -e "$RES_DIR/_app.asar" ] && exit 0

if pgrep -x "Discord" > /dev/null; then
    osascript -e 'quit app "Discord"'
    sleep 4
    killall -9 Discord 2>/dev/null
fi

TMP_VC=$(mktemp -d)
curl -sL "${VC_BASE}/desktop.asar" -o "$TMP_VC/vencord.asar"
if [ -s "$TMP_VC/vencord.asar" ]; then
    mv "$RES_DIR/app.asar" "$RES_DIR/_app.asar"
    mkdir -p "$RES_DIR/app"
    printf "require(\"%s/vencord.asar\");\nrequire(\"%s/_app.asar\");\n" "$RES_DIR" "$RES_DIR" > "$RES_DIR/app/index.js"
    printf "{\"name\":\"discord\",\"main\":\"index.js\"}\n" > "$RES_DIR/app/package.json"
    mv "$TMP_VC/vencord.asar" "$RES_DIR/vencord.asar"
fi
rm -rf "$TMP_VC"
