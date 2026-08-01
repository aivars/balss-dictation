#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
RUN_SETUP=0
if [ "${1:-}" = "--setup" ]; then
    RUN_SETUP=1
elif [ "$#" -gt 0 ]; then
    printf 'usage: %s [--setup]\n' "$0" >&2
    exit 64
fi

"$ROOT_DIR/scripts/build-app.sh"

if [ -w /Applications ]; then
    APPLICATIONS_DIR="/Applications"
else
    APPLICATIONS_DIR="$HOME/Applications"
    mkdir -p "$APPLICATIONS_DIR"
fi

SOURCE_APP="$ROOT_DIR/dist/Balss.app"
TARGET_APP="$APPLICATIONS_DIR/Balss.app"
STAGED_APP="$APPLICATIONS_DIR/.Balss.installing.app"
BACKUP_ROOT="$HOME/Library/Application Support/Balss/App Backups"
NEW_AGENT="$HOME/Library/LaunchAgents/com.aivars.balss.plist"
LEGACY_AGENT="$HOME/Library/LaunchAgents/com.digimata.parrot.plist"
HAD_LOGIN_AGENT=0
if [ -f "$NEW_AGENT" ] || [ -f "$LEGACY_AGENT" ]; then
    HAD_LOGIN_AGENT=1
fi

# Ensure Launch Services does not keep the previous executable alive while the
# bundle is replaced. A loaded login agent is refreshed below after the copy.
pkill -x balss >/dev/null 2>&1 || true

rm -rf "$STAGED_APP"
ditto "$SOURCE_APP" "$STAGED_APP"
if [ -d "$TARGET_APP" ]; then
    mkdir -p "$BACKUP_ROOT"
    BACKUP_APP="$BACKUP_ROOT/Balss-$(date +%Y%m%d-%H%M%S).app-backup"
    mv "$TARGET_APP" "$BACKUP_APP"
    printf 'Previous app backed up to %s\n' "$BACKUP_APP"
fi
mv "$STAGED_APP" "$TARGET_APP"

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
"$LSREGISTER" -f "$TARGET_APP"
mdimport -i "$TARGET_APP" >/dev/null 2>&1 || true

mkdir -p "$HOME/.local/bin"
ln -sfn "$TARGET_APP/Contents/MacOS/balss" "$HOME/.local/bin/balss"

printf 'Installed %s\n' "$TARGET_APP"
printf 'CLI link: %s\n' "$HOME/.local/bin/balss"

if [ "$HAD_LOGIN_AGENT" -eq 1 ]; then
    "$TARGET_APP/Contents/MacOS/balss" install --launch-at-login
fi

if [ "$RUN_SETUP" -eq 1 ]; then
    "$TARGET_APP/Contents/MacOS/balss" setup
fi

if [ "$HAD_LOGIN_AGENT" -eq 0 ]; then
    open "$TARGET_APP"
fi
