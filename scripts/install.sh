#!/usr/bin/env bash

# Backward-compatible local source installer. Balss is now distributed as a
# macOS app bundle; keep this filename as a signpost for older instructions.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
exec "$ROOT_DIR/scripts/install-app.sh" "$@"
