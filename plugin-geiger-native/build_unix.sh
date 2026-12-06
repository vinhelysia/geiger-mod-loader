#!/usr/bin/env bash
# Build native plugin_geiger_native for macOS (Universal arm64 + x86_64) or Linux (x86_64 / aarch64)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKSPACE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OS_NAME="$(uname -s)"

mkdir -p "$WORKSPACE_ROOT/geiger-launcher/assets"

if [[ "$OS_NAME" == "Darwin" ]]; then
    echo "[macOS] Installing Apple Silicon & Intel targets if needed..."
    rustup target add aarch64-apple-darwin x86_64-apple-darwin

    echo "[macOS 1/2] Building aarch64-apple-darwin..."
    cargo build --release --manifest-path "$SCRIPT_DIR/Cargo.toml" --target aarch64-apple-darwin

    echo "[macOS 2/2] Building x86_64-apple-darwin..."
    cargo build --release --manifest-path "$SCRIPT_DIR/Cargo.toml" --target x86_64-apple-darwin

    OUT_DYLIB="$WORKSPACE_ROOT/geiger-launcher/assets/plugin_geiger_native.dylib"
    lipo -create \
        "$SCRIPT_DIR/target/aarch64-apple-darwin/release/libplugin_geiger_native.dylib" \
        "$SCRIPT_DIR/target/x86_64-apple-darwin/release/libplugin_geiger_native.dylib" \
        -output "$OUT_DYLIB"
    codesign --force --sign - "$OUT_DYLIB" || true
    echo "  -> Universal macOS plugin written to $OUT_DYLIB"
else
    echo "[Linux] Building native plugin_geiger_native.so..."
    cargo build --release --manifest-path "$SCRIPT_DIR/Cargo.toml"
    SO_SRC="$SCRIPT_DIR/target/release/libplugin_geiger_native.so"
    cp -f "$SO_SRC" "$WORKSPACE_ROOT/geiger-launcher/assets/plugin_geiger_native.so"
    cp -f "$SO_SRC" "$WORKSPACE_ROOT/geiger-launcher/assets/plugin.geiger_native.so"
    echo "  -> Linux plugin written to $WORKSPACE_ROOT/geiger-launcher/assets/plugin.geiger_native.so"
fi
