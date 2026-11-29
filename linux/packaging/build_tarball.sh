#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUNDLE_DIR="${1:-$ROOT_DIR/build/linux/x64/release/bundle}"
OUT="${2:-$ROOT_DIR/Termphin-linux-x86_64.tar.gz}"

if [ ! -x "$BUNDLE_DIR/termphin" ]; then
  echo "Linux release bundle not found at $BUNDLE_DIR" >&2
  exit 1
fi

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$WORK_DIR/termphin/share"
cp -a "$BUNDLE_DIR"/. "$WORK_DIR/termphin/"
cp "$ROOT_DIR/assets/icons/termphin_icon.png" "$WORK_DIR/termphin/share/termphin.png"

tar --owner=0 --group=0 --numeric-owner -czf "$OUT" -C "$WORK_DIR" termphin
(cd "$(dirname "$OUT")" && sha256sum "$(basename "$OUT")" > "$(basename "$OUT").sha256")
ls -lh "$OUT" "$OUT.sha256"
