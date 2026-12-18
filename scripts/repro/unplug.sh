#!/usr/bin/env bash
set -u
bin=$1
out=$2
width=${3:-2560}
height=${4:-1440}
hidpi=${5:-0}
mode=${6:-hidden}

root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$out/config/dupin" "$out/data" "$out/runtime"
chmod 700 "$out/runtime"
out=$(cd "$out" && pwd)
bin=$(cd "$(dirname "$bin")" && pwd)/$(basename "$bin")

clang -fobjc-arc -framework Foundation -framework CoreGraphics "$root/scripts/repro/vdisplay.m" -o "$out/vdisplay" || exit 1
clang -fobjc-arc -framework AppKit -framework CoreGraphics "$root/scripts/repro/probe.m" -o "$out/probe" || exit 1

printf 'hotkey = "alt+space"\nposition = "%s"\nrows = %s\n' "${POSITION:-center}" "${ROWS:-\"auto\"}" > "$out/config/dupin/config.toml"

export XDG_CONFIG_HOME="$out/config" XDG_DATA_HOME="$out/data" XDG_RUNTIME_DIR="$out/runtime" DUPIN_TRACE=1

snap() {
    local name=$1
    sleep 2
    screencapture -x "$out/$name.png" 2>/dev/null
    { echo "== $name"; "$out/probe"; } | tee -a "$out/summary.txt"
}

summon() { "$bin" open ${QUERY:+--query "$QUERY"} >> "$out/open.log" 2>&1; }

hide() {
    osascript -e 'tell application "System Events" to key code 53' >> "$out/hide.log" 2>&1 \
        || open -a Calculator
    sleep 2
    grep -c 'panel closed' "$out/dupin.log" | sed 's/^/closed events so far: /' | tee -a "$out/summary.txt"
}

"$bin" > "$out/dupin.log" 2>&1 &
dupin=$!
for _ in $(seq 1 90); do
    grep -q 'registered' "$out/dupin.log" && break
    sleep 1
done
sleep 3

snap 0-start
summon; snap 1-baseline-open
hide; snap 1b-baseline-hidden

"$out/vdisplay" "$width" "$height" "$hidpi" > "$out/vdisplay.log" 2>&1 &
vd=$!
sleep 5
snap 2-connected-idle
summon; snap 3-open-while-connected

if [ "$mode" = "hidden" ]; then
    hide; snap 3b-hidden-while-connected
fi

kill $vd
wait $vd 2>/dev/null
sleep 5
snap 4-after-unplug-before-open

summon; snap 5-open-after-unplug
hide; snap 5b-hidden
summon; snap 6-open-again
hide

kill $dupin
echo "--- dupin.log"; cat "$out/dupin.log"
