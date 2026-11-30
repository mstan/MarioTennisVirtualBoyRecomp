#!/usr/bin/env bash
# build-macos.sh — DEFINITIVE macOS build/package script for a recomp game.
#
# macOS counterpart to tools/build-linux.sh and tools/make_release.ps1, with the
# same prod-vs-debug discipline (prod strips the TCP debug server + rings).
#
# Run this ON a Mac (it cannot be built on Linux/Windows). See F:/Recomp/Mac/
# BUILD-ON-MAC.md for prerequisites. It configures + builds with clang, then
# bundles a relocatable <APP_NAME>.app (dylibbundler copies SDL2 in and rewrites
# the install names) and a <APP_NAME>.dmg for distribution.
#
# Usage:
#   bash tools/build-macos.sh                  # prod .app + .dmg (default)
#   bash tools/build-macos.sh --config debug   # debug build (TCP server + rings)
#   bash tools/build-macos.sh --rom PATH       # cartridge image to generate from (default roms/marios_tennis.vb)
#   bash tools/build-macos.sh --skip-regen     # reuse the existing generated/ (development only)
#   bash tools/build-macos.sh --no-dmg         # .app only
#   bash tools/build-macos.sh --arch arm64|x86_64|universal   # default: host arch
#
# Prereqs (Homebrew): cmake, sdl2, dylibbundler, create-dmg (optional), python3 (3.11+).
#   brew install cmake sdl2 dylibbundler create-dmg
# Generated C is never committed: every build regenerates the ignored
# generated/ from your own verified cartridge image.
set -euo pipefail

# ============================ PER-GAME CONFIG ===============================
APP_NAME="MariosTennis"
CMAKE_TARGET="vb-runtime"
BINARY_NAME="MarioTennisVirtualBoyRecomp"
ROM_EXTS="vb"
EXTRA_ARGS=""
GAME_MODULE="marios_tennis"   # generated C is never committed; regenerated every build
REGEN_CMD='(cd "$REPO/vbrecomp" && python3 -u -m recompiler.cli.vbrecomp_codegen --rom "$ROM_PATH" --module "$GAME_MODULE" --out "$REPO/generated" --seeds-toml "$REPO/$GAME_MODULE.toml")'
PREBUILD_CMD=""
POSTBUILD_CMD=""
PROD_CMAKE_FLAGS=( -DVBRECOMP_DEBUG_TOOLS=OFF )
DEBUG_CMAKE_FLAGS=( -DVBRECOMP_DEBUG_TOOLS=ON )
BUNDLE_ID="com.mstan.mariostennisrecomp"
# ============================================================================

CONFIG="prod"; DO_REGEN=1; DO_DMG=1
ARCH="$(uname -m)"   # arm64 on Apple Silicon, x86_64 on Intel
REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$REPO/release-macos"
ROM_PATH="$REPO/roms/$GAME_MODULE.vb"

while [ $# -gt 0 ]; do
  case "$1" in
    --config) CONFIG="$2"; shift 2;;
    --prod) CONFIG="prod"; shift;;
    --debug) CONFIG="debug"; shift;;
    --regen) DO_REGEN=1; shift;;
    --skip-regen) DO_REGEN=0; shift;;
    --rom) ROM_PATH="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"; shift 2;;
    --no-dmg) DO_DMG=0; shift;;
    --arch) ARCH="$2"; shift 2;;
    --out) OUT="$2"; shift 2;;
    -h|--help) sed -n '2,30p' "$0"; exit 0;;
    *) echo "unknown arg: $1" >&2; exit 2;;
  esac
done
case "$CONFIG" in prod) FLAGS=( "${PROD_CMAKE_FLAGS[@]}" );; debug) FLAGS=( "${DEBUG_CMAKE_FLAGS[@]}" );;
  *) echo "--config must be prod or debug" >&2; exit 2;; esac
[ "$(uname -s)" = "Darwin" ] || { echo "ERROR: run this on macOS." >&2; exit 1; }

case "$ARCH" in
  universal) OSX_ARCHS="x86_64;arm64";;
  arm64|x86_64) OSX_ARCHS="$ARCH";;
  *) echo "--arch must be arm64, x86_64, or universal" >&2; exit 2;;
esac

BUILD="$REPO/build-macos-$CONFIG"
echo "==================== $APP_NAME ($CONFIG, $ARCH) ===================="
cd "$REPO"

RAN_PREBUILD=0
cleanup() { [ "$RAN_PREBUILD" = "1" ] && [ -n "$POSTBUILD_CMD" ] && { echo "[postbuild] $POSTBUILD_CMD"; eval "$POSTBUILD_CMD" || true; }; return 0; }
trap cleanup EXIT

if [ "$DO_REGEN" = "1" ] && [ -n "$REGEN_CMD" ]; then
  [ -f "$ROM_PATH" ] || { echo "ERROR: cartridge image not found: $ROM_PATH (pass --rom PATH)" >&2; exit 1; }
  python3 - "$ROM_PATH" "$REPO/game-build.json" <<'PY'
import hashlib, json, sys
want = json.load(open(sys.argv[2], encoding="utf-8"))["sha256"]
got = hashlib.sha256(open(sys.argv[1], "rb").read()).hexdigest()
sys.exit(0 if got == want else "ERROR: unsupported cartridge revision (sha256 %s)" % got)
PY
  echo "[regen] $REGEN_CMD"
  eval "$REGEN_CMD"
elif [ ! -f "$REPO/generated/${GAME_MODULE}_dispatch.c" ]; then
  echo "ERROR: generated/ is empty; drop --skip-regen" >&2; exit 1
fi
if [ -n "$PREBUILD_CMD" ]; then echo "[prebuild] $PREBUILD_CMD"; RAN_PREBUILD=1; eval "$PREBUILD_CMD"; fi

echo "[1/4] configure"
cmake -S "$REPO" -B "$BUILD" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_OSX_ARCHITECTURES="$OSX_ARCHS" "${FLAGS[@]}"
echo "[2/4] build ($CMAKE_TARGET)"
cmake --build "$BUILD" --target "$CMAKE_TARGET" mario-tennis-mods -j"$(sysctl -n hw.ncpu)"

BIN="$(find "$BUILD" -maxdepth 3 -type f -name "$BINARY_NAME" -perm +111 | head -1)"
[ -n "$BIN" ] || { echo "ERROR: no binary named '$BINARY_NAME' under $BUILD" >&2; exit 1; }
echo "      bin: $BIN"

echo "[3/4] bundle $APP_NAME.app"
mkdir -p "$OUT"
APPDIR="$OUT/$APP_NAME.app"
rm -rf "$APPDIR"
mkdir -p "$APPDIR/Contents/MacOS" "$APPDIR/Contents/Resources" "$APPDIR/Contents/Frameworks"
# The real game binary lives next to a launcher that finds the ROM in the same
# folder as the .app and runs from there (so saves land beside the .app).
cp "$BIN" "$APPDIR/Contents/MacOS/$CMAKE_TARGET"
cp -R "$(dirname "$BIN")/assets" "$APPDIR/Contents/Resources/assets"
mkdir -p "$APPDIR/Contents/Resources/licenses"
cp "$REPO/LICENSE.md" "$APPDIR/Contents/Resources/licenses/game-MIT.txt"
cp "$REPO/vbrecomp/runtime/licenses/snes-mod-runtime.txt" "$APPDIR/Contents/Resources/licenses/"
cp "$BUILD/mod-packages/marios-tennis-full-color-0.2.2.vbmod" "$OUT/"
cat > "$APPDIR/Contents/MacOS/$APP_NAME" <<EOF
#!/bin/sh
DIR="\$(cd "\$(dirname "\$0")" && pwd)"
# Folder the .app sits in (writable, user-facing).
APPDIR="\$(cd "\$DIR/../../.." && pwd)"
export SDL_JOYSTICK_HIDAPI_STEAM=1
cd "\$APPDIR" 2>/dev/null || true
ROM=""
for ext in $ROM_EXTS; do
    [ "\$ext" = "none" ] && break
    for f in "\$APPDIR"/*."\$ext"; do [ -e "\$f" ] && ROM="\$f" && break 2; done
done
if [ "\$#" -eq 0 ]; then
    [ -n "\$ROM" ] && exec "\$DIR/$CMAKE_TARGET" --config "\$APPDIR/vbrecomp.cfg" --mods-dir "\$APPDIR/mods" --rom "\$ROM"
    exec "\$DIR/$CMAKE_TARGET" --config "\$APPDIR/vbrecomp.cfg" --mods-dir "\$APPDIR/mods" $EXTRA_ARGS
fi
exec "\$DIR/$CMAKE_TARGET" --config "\$APPDIR/vbrecomp.cfg" --mods-dir "\$APPDIR/mods" "\$@"
EOF
chmod +x "$APPDIR/Contents/MacOS/$APP_NAME"

cat > "$APPDIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>$APP_NAME</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleVersion</key><string>0.2.2</string>
  <key>CFBundleShortVersionString</key><string>0.2.2</string>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
EOF

# Copy + relink the SDL2 dylib (and any other non-system deps) into the bundle.
if command -v dylibbundler >/dev/null 2>&1; then
  dylibbundler -od -b -x "$APPDIR/Contents/MacOS/$CMAKE_TARGET" \
      -d "$APPDIR/Contents/Frameworks" -p @executable_path/../Frameworks
else
  echo "      WARNING: dylibbundler not found — .app will need a system SDL2."
fi
# Ad-hoc codesign so Gatekeeper lets it run locally (no Developer ID required).
codesign --force --deep --sign - "$APPDIR" 2>/dev/null || \
  echo "      (codesign skipped — run 'xattr -dr com.apple.quarantine' if Gatekeeper blocks it)"
echo "      BUILT: $APPDIR"

if [ "$DO_DMG" = "1" ]; then
  echo "[4/4] package .dmg"
  DMG="$OUT/$APP_NAME-macos-$ARCH.dmg"
  rm -f "$DMG"
  if command -v create-dmg >/dev/null 2>&1; then
    create-dmg --volname "$APP_NAME" --app-drop-link 420 180 "$DMG" "$APPDIR" || \
      hdiutil create -volname "$APP_NAME" -srcfolder "$APPDIR" -ov -format UDZO "$DMG"
  else
    hdiutil create -volname "$APP_NAME" -srcfolder "$APPDIR" -ov -format UDZO "$DMG"
  fi
  echo "      BUILT: $DMG"
else
  echo "[4/4] (--no-dmg) skipped"
fi
