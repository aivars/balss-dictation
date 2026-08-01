#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SOURCE="$ROOT_DIR/docs/assets/balss-icon.png"
OUTPUT="$ROOT_DIR/packaging/Balss.icns"
WORK_DIR="$(mktemp -d)"
ICONSET="$WORK_DIR/Balss.iconset"
trap 'rm -rf "$WORK_DIR"' EXIT

mkdir -p "$ICONSET"
sips -z 16 16 "$SOURCE" --out "$ICONSET/icon_16x16.png" >/dev/null
sips -z 32 32 "$SOURCE" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
sips -z 32 32 "$SOURCE" --out "$ICONSET/icon_32x32.png" >/dev/null
sips -z 64 64 "$SOURCE" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
sips -z 128 128 "$SOURCE" --out "$ICONSET/icon_128x128.png" >/dev/null
sips -z 256 256 "$SOURCE" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
sips -z 256 256 "$SOURCE" --out "$ICONSET/icon_256x256.png" >/dev/null
sips -z 512 512 "$SOURCE" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
sips -z 512 512 "$SOURCE" --out "$ICONSET/icon_512x512.png" >/dev/null
sips -z 1024 1024 "$SOURCE" --out "$ICONSET/icon_512x512@2x.png" >/dev/null

if [ -z "${DEVELOPER_DIR:-}" ]; then
    if [ -d /Applications/Xcode.app/Contents/Developer ]; then
        export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
    elif [ -d /Applications/Xcode-beta.app/Contents/Developer ]; then
        export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
    fi
fi

swift "$ROOT_DIR/scripts/create-icns.swift" "$ICONSET" "$OUTPUT"
printf 'Generated %s\n' "$OUTPUT"
