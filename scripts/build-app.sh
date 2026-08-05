#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONFIGURATION="${CONFIGURATION:-release}"
APP_DIR="$ROOT_DIR/dist/Balss.app"
CONTENTS_DIR="$APP_DIR/Contents"
VERSION="$(tr -d '[:space:]' < "$ROOT_DIR/VERSION")"
ENTITLEMENTS="$ROOT_DIR/packaging/Balss.entitlements"

# A full Xcode toolchain is required by WhisperKit. Prefer the stable app when
# available, then the beta, if xcode-select currently points at the standalone
# Command Line Tools.
if [ -z "${DEVELOPER_DIR:-}" ]; then
    if [ -d /Applications/Xcode.app/Contents/Developer ]; then
        export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
    elif [ -d /Applications/Xcode-beta.app/Contents/Developer ]; then
        export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
    fi
fi

cd "$ROOT_DIR"
mkdir -p "$ROOT_DIR/dist"
touch "$ROOT_DIR/dist/.metadata_never_index"
BUILD_ARGS=(-c "$CONFIGURATION" --product balss)
if [ -n "${BALSS_ARCH:-}" ]; then
    BUILD_ARGS+=(--arch "$BALSS_ARCH")
fi
swift build "${BUILD_ARGS[@]}"

BINARY="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)/balss"
if [ ! -x "$BINARY" ]; then
    printf 'Balss binary not found at %s\n' "$BINARY" >&2
    exit 1
fi

rm -rf "$APP_DIR"
mkdir -p "$CONTENTS_DIR/MacOS" "$CONTENTS_DIR/Resources"
cp "$BINARY" "$CONTENTS_DIR/MacOS/balss"
cp "$ROOT_DIR/packaging/Info.plist" "$CONTENTS_DIR/Info.plist"
cp "$ROOT_DIR/packaging/Balss.icns" "$CONTENTS_DIR/Resources/Balss.icns"
printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$CONTENTS_DIR/Info.plist"

SIGNING_IDENTITY="${BALSS_CODESIGN_IDENTITY:--}"
IDENTITY_FILE="$HOME/Library/Application Support/Balss/signing-identity"
if [ "$SIGNING_IDENTITY" = "-" ] && [ -f "$IDENTITY_FILE" ]; then
    SIGNING_IDENTITY="$(head -n 1 "$IDENTITY_FILE")"
fi
LOCAL_SIGNING_IDENTITY="Balss Local Development"
if [ "$SIGNING_IDENTITY" = "-" ] && \
    security find-identity -p codesigning -v | \
        /usr/bin/grep -Fq "\"$LOCAL_SIGNING_IDENTITY\""
then
    SIGNING_IDENTITY="$LOCAL_SIGNING_IDENTITY"
fi

codesign \
    --force \
    --deep \
    --options runtime \
    --entitlements "$ENTITLEMENTS" \
    --sign "$SIGNING_IDENTITY" \
    "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"

if [ "$SIGNING_IDENTITY" = "-" ]; then
    printf '%s\n' 'warning: Balss.app is ad-hoc signed; rebuilding can require granting macOS permissions again.' >&2
else
    printf 'Signed Balss.app with %s\n' "$SIGNING_IDENTITY"
fi
printf 'Built %s\n' "$APP_DIR"
