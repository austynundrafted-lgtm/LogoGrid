#!/bin/bash
# Builds LogoGrid.app.
#   --install     copy the built app into ~/Applications
#   --native      compile only for the host CPU architecture (faster local dev builds)
#   --skip-tests  skip the Node engine test suites
set -euo pipefail

INSTALL=0
NATIVE=0
TESTS=1
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    --native) NATIVE=1 ;;
    --skip-tests) TESTS=0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD="$ROOT/build"
APP="$BUILD/LogoGrid.app"
VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
BUILD_NUMBER="$(git -C "$ROOT" rev-list --count HEAD 2>/dev/null || echo 1)"

if [[ "$TESTS" == 1 ]]; then
  echo "→ Running engine tests in parallel"
  TEST_TMP="$(mktemp -d)"
  trap 'rm -rf "$TEST_TMP"' EXIT
  SUITES=(geometry accuracy refine)
  PIDS=()
  for suite in "${SUITES[@]}"; do
    node "$ROOT/tests/$suite.test.js" > "$TEST_TMP/$suite.log" 2>&1 &
    PIDS+=($!)
  done
  TEST_FAILED=0
  for i in "${!SUITES[@]}"; do
    if ! wait "${PIDS[$i]}"; then
      suite="${SUITES[$i]}"
      echo "✗ $suite.test.js failed:" >&2
      grep -A3 FAIL "$TEST_TMP/$suite.log" >&2 || tail -n 20 "$TEST_TMP/$suite.log" >&2
      TEST_FAILED=1
    fi
  done
  [[ "$TEST_FAILED" == 0 ]] || exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

SOURCES=("$ROOT/app/macos/main.swift" "$ROOT/app/macos/Updater.swift")
if [[ "$NATIVE" == 1 ]]; then
  HOST_ARCH="$(uname -m)"
  echo "→ Compiling LogoGrid $VERSION ($BUILD_NUMBER) for $HOST_ARCH (--native)"
  swiftc -O -swift-version 5 -target "$HOST_ARCH-apple-macos13.0" "${SOURCES[@]}" -o "$APP/Contents/MacOS/LogoGrid"
else
  echo "→ Compiling LogoGrid $VERSION ($BUILD_NUMBER) for Apple Silicon and Intel in parallel"
  swiftc -O -swift-version 5 -target "arm64-apple-macos13.0" "${SOURCES[@]}" -o "$BUILD/LogoGrid-arm64" &
  PID_ARM=$!
  swiftc -O -swift-version 5 -target "x86_64-apple-macos13.0" "${SOURCES[@]}" -o "$BUILD/LogoGrid-x86_64" &
  PID_X86=$!
  wait "$PID_ARM"
  wait "$PID_X86"
  lipo -create "$BUILD/LogoGrid-arm64" "$BUILD/LogoGrid-x86_64" -output "$APP/Contents/MacOS/LogoGrid"
  rm -f "$BUILD/LogoGrid-arm64" "$BUILD/LogoGrid-x86_64"
fi

cp "$ROOT/app/macos/Info.plist" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
cp -R "$ROOT/app/web" "$APP/Contents/Resources/web"

ICNS="$BUILD/AppIcon.icns"
if [[ ! -f "$ICNS" || "$ROOT/app/macos/make_icon.swift" -nt "$ICNS" ]]; then
  echo "→ Rendering icon"
  ICONSET="$BUILD/AppIcon.iconset"
  rm -rf "$ICONSET" && mkdir -p "$ICONSET"
  swift "$ROOT/app/macos/make_icon.swift" "$BUILD/icon-1024.png"
  SIPS_PIDS=()
  for s in 16 32 128 256 512; do
    sips -z $s $s "$BUILD/icon-1024.png" --out "$ICONSET/icon_${s}x${s}.png" > /dev/null &
    SIPS_PIDS+=($!)
    sips -z $((s * 2)) $((s * 2)) "$BUILD/icon-1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" > /dev/null &
    SIPS_PIDS+=($!)
  done
  for pid in "${SIPS_PIDS[@]}"; do
    wait "$pid"
  done
  iconutil -c icns "$ICONSET" -o "$ICNS"
fi
cp "$ICNS" "$APP/Contents/Resources/AppIcon.icns"

echo "→ Signing (ad hoc)"
codesign --force --deep --sign - "$APP" > /dev/null 2>&1

if [[ "$INSTALL" == 1 ]]; then
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/LogoGrid.app"
  cp -R "$APP" "$HOME/Applications/LogoGrid.app"
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$HOME/Applications/LogoGrid.app" > /dev/null 2>&1 || true
  echo "✓ Installed to ~/Applications/LogoGrid.app"
else
  echo "✓ Built $APP"
fi
