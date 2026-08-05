#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
MODE="${1:-run}"
APP_PATH="/Applications/Balss.app"

if [ ! -d "$APP_PATH" ]; then
    APP_PATH="$HOME/Applications/Balss.app"
fi

install_and_launch() {
    "$ROOT_DIR/scripts/install-app.sh"

    if ! pgrep -x balss >/dev/null 2>&1; then
        open "$APP_PATH"
    fi
}

case "$MODE" in
    run)
        install_and_launch
        ;;
    --verify)
        install_and_launch
        sleep 1
        pgrep -x balss >/dev/null
        codesign --verify --deep --strict "$APP_PATH"
        codesign -d --entitlements :- "$APP_PATH" 2>&1 | \
            /usr/bin/grep -q 'com.apple.security.device.audio-input'
        printf 'Verified running app at %s\n' "$APP_PATH"
        ;;
    --logs)
        install_and_launch
        mkdir -p "$HOME/Library/Logs/Balss"
        touch "$HOME/Library/Logs/Balss/balss.err.log"
        tail -f "$HOME/Library/Logs/Balss/balss.err.log"
        ;;
    --telemetry)
        install_and_launch
        /usr/bin/log stream --info --style compact --predicate 'process == "balss"'
        ;;
    --debug)
        "$ROOT_DIR/scripts/build-app.sh"
        lldb -- "$ROOT_DIR/dist/Balss.app/Contents/MacOS/balss" run --skip-doctor
        ;;
    *)
        printf 'usage: %s [run|--verify|--logs|--telemetry|--debug]\n' "$0" >&2
        exit 64
        ;;
esac
