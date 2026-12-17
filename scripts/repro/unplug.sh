#!/usr/bin/env bash
set -u
bin=$1
out=$2
width=${3:-2560}
height=${4:-1440}
hidpi=${5:-0}
mode=${6:-closed}

root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$out/config/dupin" "$out/data" "$out/runtime"
chmod 700 "$out/runtime"
out=$(cd "$out" && pwd)
bin=$(cd "$(dirname "$bin")" && pwd)/$(basename "$bin")

clang -fobjc-arc -framework Foundation -framework CoreGraphics "$root/scripts/repro/vdisplay.m" -o "$out/vdisplay" || exit 1

printf 'hotkey = "alt+space"\nposition = "center"\nrows = "auto"\n' > "$out/config/dupin/config.toml"

export XDG_CONFIG_HOME="$out/config" XDG_DATA_HOME="$out/data" XDG_RUNTIME_DIR="$out/runtime" DUPIN_TRACE=1

screens() {
    osascript -l JavaScript -e 'ObjC.import("AppKit"); JSON.stringify(ObjC.deepUnwrap($.NSScreen.screens).map(s => ({frame: s.frame, scale: s.backingScaleFactor})))' 2>&1
}

panel() {
    osascript -l JavaScript -e 'ObjC.import("CoreGraphics"); JSON.stringify(ObjC.deepUnwrap($.CGWindowListCopyWindowInfo($.kCGWindowListOptionAll, 0)).filter(w => String(w.kCGWindowOwnerName).toLowerCase() === "dupin" && w.kCGWindowBounds.Width > 100).map(w => ({bounds: w.kCGWindowBounds, onscreen: w.kCGWindowIsOnscreen, layer: w.kCGWindowLayer})))' 2>&1
}

snap() {
    local name=$1
    sleep 2
    screencapture -x "$out/$name.png" 2>/dev/null
    {
        echo "== $name"
        echo "screens: $(screens)"
        echo "dupin windows: $(panel)"
    } | tee -a "$out/summary.txt"
}

summon() { "$bin" open >> "$out/open.log" 2>&1; }
dismiss() { open -a Finder; sleep 1.5; }

"$bin" > "$out/dupin.log" 2>&1 &
dupin=$!
for _ in $(seq 1 90); do
    grep -q 'registered' "$out/dupin.log" && break
    sleep 1
done
echo "--- dupin.log head"; head -20 "$out/dupin.log"

snap 0-before-any-panel
summon; snap 1-baseline-open
dismiss

"$out/vdisplay" "$width" "$height" "$hidpi" > "$out/vdisplay.log" 2>&1 &
vd=$!
sleep 5
cat "$out/vdisplay.log"
snap 2-connected-idle

if [ "$mode" = "open" ]; then
    summon; snap 3-open-while-connected
fi

kill $vd
wait $vd 2>/dev/null
sleep 5
snap 4-unplugged-before-open

if [ "$mode" = "open" ]; then
    dismiss
fi
summon; snap 5-open-after-unplug
dismiss
summon; snap 6-open-again
dismiss

kill $dupin
echo "done: $out"
