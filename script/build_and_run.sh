#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
mode="${1:-run}"
case "$mode" in
    run|--resume|--debug|--logs|--telemetry|--verify) ;;
    *)
        echo "Usage: $0 [run|--resume|--debug|--logs|--telemetry|--verify]" >&2
        exit 2
        ;;
esac
app="$PWD/dist/SomaFM.app"
binary="$app/Contents/MacOS/SomaFM"

swift build --product SomaFM
build_binary="$(swift build --show-bin-path)/SomaFM"
# Only stop the copy built in this checkout, after a successful build.
pkill -f -x "$binary( --resume)?" >/dev/null 2>&1 || true
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$build_binary" "$binary"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
codesign --force --sign - "$app"

open_app() {
    /usr/bin/open -n "$app"
}

case "$mode" in
    run) open_app ;;
    --debug) lldb -- "$binary" ;;
    --logs)
        open_app
        /usr/bin/log stream --info --style compact --predicate 'process == "SomaFM"'
        ;;
    --telemetry)
        open_app
        /usr/bin/log stream --info --style compact --predicate 'subsystem == "no.helgesverre.somafm"'
        ;;
    --verify|--resume)
        if [[ "$mode" == --resume ]]; then
            /usr/bin/open -n "$app" --args --resume
        else
            open_app
        fi
        sleep 1
        pgrep -f -x "$binary( --resume)?"
        ;;
esac
