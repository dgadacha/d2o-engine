#!/bin/bash
# Builds D2O Studio: the Rust engine as a static library, then the Swift app,
# then the .app bundle in dist/.
#
#   scripts/build-studio.sh            debug build
#   scripts/build-studio.sh release    optimized build
#   scripts/build-studio.sh test       Swift tests against the debug engine
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MODE="${1:-debug}"

case "$MODE" in
  debug | test) CONFIG=debug; CARGO_FLAGS=() ;;
  release)      CONFIG=release; CARGO_FLAGS=(--release) ;;
  *) echo "usage: $0 [debug|release|test]" >&2; exit 2 ;;
esac

# Same deployment target as the Swift package, so that the C code built by
# cargo (QuickJS, blake3) matches the app.
export MACOSX_DEPLOYMENT_TARGET=14.0

cd "$ROOT"
cargo build --locked -p engine-ffi ${CARGO_FLAGS[@]+"${CARGO_FLAGS[@]}"}
LIB_DIR="$ROOT/target/$CONFIG"
test -f "$LIB_DIR/libengine_ffi.a"

cd "$ROOT/studio/macos"
if [ "$MODE" = test ]; then
  D2O_REPO_ROOT="$ROOT" swift test -Xlinker "-L$LIB_DIR"
  exit 0
fi

# SwiftPM does not track the static library: force a relink when it changed.
BINARY=".build/$CONFIG/D2OStudio"
if [ -f "$BINARY" ] && [ "$LIB_DIR/libengine_ffi.a" -nt "$BINARY" ]; then
  rm -f "$BINARY"
fi
swift build -c "$CONFIG" -Xlinker "-L$LIB_DIR"

APP="$ROOT/dist/D2O Studio.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BINARY" "$APP/Contents/MacOS/D2OStudio"
cp Resources/Info.plist "$APP/Contents/Info.plist"
# Ad-hoc signature so that macOS runs the bundle locally. Not a Developer ID.
codesign --force --sign - "$APP" >/dev/null 2>&1
echo "built $APP ($CONFIG)"
