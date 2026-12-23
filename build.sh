#!/usr/bin/env bash
# Build helper for Dial 2048 (Connect IQ).
#
# Usage:
#   ./build.sh                build the app file for the default watch (fenix847mm)
#   ./build.sh <device>       build for one product, e.g. ./build.sh venu3
#   ./build.sh run [device]   build, open the Connect IQ simulator and start the app
#   ./build.sh test [device]  build with the unit tests and run them in the simulator
#   ./build.sh all            build every product listed in manifest.xml
#   ./build.sh demo [device]  run it in the simulator, playing by itself
#   ./build.sh release [device]  build without debug info, to copy to the watch
#   ./build.sh export         create the store package (bin/Dial2048.iq)
#
# Environment overrides:
#   CONNECTIQ_HOME   SDK folder (default: the SDK selected in the SDK Manager)
#   DEVELOPER_KEY    signing key (default: VS Code's monkeyC.developerKeyPath)
#   DEVICE           default device (default: fenix847mm)
#   JAVA_HOME        Java to use (the SDK needs Java 11 or newer)
set -euo pipefail
cd "$(dirname "$0")"

APP="Dial2048"
OUT_DIR="bin"
DEFAULT_DEVICE="${DEVICE:-fenix847mm}"
CIQ_DIR="$HOME/Library/Application Support/Garmin/ConnectIQ"
VSCODE_SETTINGS="$HOME/Library/Application Support/Code/User/settings.json"

die() {
  echo "error: $*" >&2
  exit 1
}

find_sdk() {
  if [ -n "${CONNECTIQ_HOME:-}" ]; then
    echo "${CONNECTIQ_HOME%/}"
  elif [ -f "$CIQ_DIR/current-sdk.cfg" ]; then
    local sdk
    sdk="$(head -n 1 "$CIQ_DIR/current-sdk.cfg")"
    echo "${sdk%/}"
  else
    # No SDK Manager selection: use the newest installed SDK.
    ls -d "$CIQ_DIR"/Sdks/connectiq-sdk-* 2>/dev/null | sort -V | tail -n 1
  fi
}

find_key() {
  if [ -n "${DEVELOPER_KEY:-}" ]; then
    echo "$DEVELOPER_KEY"
  elif [ -f "$VSCODE_SETTINGS" ]; then
    sed -n 's/.*"monkeyC.developerKeyPath"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$VSCODE_SETTINGS" | head -n 1
  fi
}

check_java() {
  command -v java >/dev/null || die "Java not found. The Connect IQ SDK needs Java 11 or newer."
  local version major
  version="$(java -version 2>&1 | head -n 1 | awk -F '"' '{print $2}')"
  major="${version%%.*}"
  if [ "$major" = "1" ]; then
    major="$(echo "$version" | cut -d. -f2)"
  fi
  major="${major//[!0-9]/}"
  if [ -n "$major" ] && [ "$major" -lt 11 ]; then
    echo "warning: Java $version found; the Connect IQ SDK documents Java 11 or newer." >&2
  fi
}

products() {
  sed -n 's/.*<iq:product id="\([^"]*\)".*/\1/p' manifest.xml
}

check_product() {
  # grep without -q reads all input, so pipefail can't trip on SIGPIPE.
  products | grep -x "$1" >/dev/null || die "'$1' is not a product in manifest.xml"
}

build() {
  local device="$1"
  check_product "$device"
  # set -e doesn't stop a function called with ||, as `all` does, so return the failure.
  "${MONKEYC[@]}" -d "$device" -o "$OUT_DIR/$APP-$device.prg" || return
  echo "App file: $OUT_DIR/$APP-$device.prg"
}

start_simulator() {
  if ! pgrep -f "ConnectIQ.app/Contents/MacOS/simulator" >/dev/null; then
    "$SDK/bin/connectiq"
    sleep 5 # monkeydo fails if the simulator isn't listening yet
  fi
}

if [ -n "${JAVA_HOME:-}" ]; then
  export PATH="$JAVA_HOME/bin:$PATH"
fi

SDK="$(find_sdk)"
[ -n "$SDK" ] && [ -x "$SDK/bin/monkeyc" ] ||
  die "Connect IQ SDK not found. Install one with the SDK Manager or set CONNECTIQ_HOME."
KEY="$(find_key)"
[ -n "$KEY" ] && [ -f "$KEY" ] ||
  die "Developer key not found. Set DEVELOPER_KEY or monkeyC.developerKeyPath in VS Code."
check_java

# -w shows warnings, -l 3 is strict type checking (same as the VS Code workspace setting).
MONKEYC=("$SDK/bin/monkeyc" -f monkey.jungle -y "$KEY" -w -l 3)
mkdir -p "$OUT_DIR"

case "${1:-}" in
  "")
    build "$DEFAULT_DEVICE"
    ;;
  all)
    failed=()
    for device in $(products); do
      echo "== $device"
      build "$device" || failed+=("$device")
    done
    if [ ${#failed[@]} -gt 0 ]; then
      die "build failed for: ${failed[*]}"
    fi
    echo "All $(products | wc -l | tr -d ' ') products built."
    ;;
  run)
    device="${2:-$DEFAULT_DEVICE}"
    build "$device"
    start_simulator
    "$SDK/bin/monkeydo" "$OUT_DIR/$APP-$device.prg" "$device"
    ;;
  test)
    device="${2:-$DEFAULT_DEVICE}"
    check_product "$device"
    "$SDK/bin/monkeyc" -f "monkey.jungle;test.jungle" -y "$KEY" -w -l 3 -t -d "$device" -o "$OUT_DIR/$APP-$device-test.prg"
    start_simulator
    "$SDK/bin/monkeydo" "$OUT_DIR/$APP-$device-test.prg" "$device" -t
    ;;
  demo)
    # The game plays by itself, to look at every screen.
    device="${2:-$DEFAULT_DEVICE}"
    check_product "$device"
    "$SDK/bin/monkeyc" -f "monkey.jungle;demo.jungle" -y "$KEY" -w -l 3 -d "$device" -o "$OUT_DIR/$APP-$device-demo.prg"
    start_simulator
    "$SDK/bin/monkeydo" "$OUT_DIR/$APP-$device-demo.prg" "$device"
    ;;
  release)
    # A sideload build without debug info: smaller, and the one to try on a real watch.
    device="${2:-$DEFAULT_DEVICE}"
    check_product "$device"
    "${MONKEYC[@]}" -r -d "$device" -o "$OUT_DIR/$APP-$device-release.prg"
    echo "Copy to the watch: $OUT_DIR/$APP-$device-release.prg"
    ;;
  export)
    "${MONKEYC[@]}" -e -r -o "$OUT_DIR/$APP.iq"
    echo "Store package: $OUT_DIR/$APP.iq"
    ;;
  -h | --help | help)
    sed -n '2,18p' "$0"
    ;;
  *)
    build "$1"
    ;;
esac
