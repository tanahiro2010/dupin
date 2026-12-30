#!/usr/bin/env bash
set -u
bin=$1
out=$2
launch=${3:-before}
cycles=${CYCLES:-1}

root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$out/config" "$out/data" "$out/runtime"
chmod 700 "$out/runtime"
out=$(cd "$out" && pwd)
bin=$(cd "$(dirname "$bin")" && pwd)/$(basename "$bin")

for tool in vdisplay probe warp; do
    clang -fobjc-arc -framework AppKit -framework CoreGraphics "$root/scripts/repro/$tool.m" -o "$out/$tool" || exit 1
done

export XDG_CONFIG_HOME="$out/config" XDG_DATA_HOME="$out/data" XDG_RUNTIME_DIR="$out/runtime" DUPIN_TRACE=1

snap() {
    sleep 2
    screencapture -x "$out/$1.png" 2>/dev/null
    { echo "== $1"; "$out/probe"; } | tee -a "$out/summary.txt"
}

display_id() { sed -n 's/^display //p' "$1" | tail -1; }

summon() { "$bin" open >> "$out/open.log" 2>&1; }

hide() {
    osascript -e 'tell application "System Events" to key code 53' >> "$out/hide.log" 2>&1
    sleep 2
}

start_dupin() {
    "$bin" > "$out/dupin.stdout.log" 2> "$out/dupin.stderr.log" &
    dupin=$!
    for _ in $(seq 1 90); do
        grep -q 'registered' "$out/dupin.stdout.log" && break
        sleep 1
    done
    sleep 3
}

VD_SERIAL=1 VD_MIRROR=1 "$out/vdisplay" 1470 956 1 main > "$out/builtin.log" 2>&1 &
builtin_pid=$!
sleep 5
builtin=$(display_id "$out/builtin.log")
snap 0-builtin-only

dupin=
[ "$launch" = "before" ] && start_dupin
[ "${SETTINGS_OPEN:-0}" = "1" ] && open -a "System Settings" && sleep 5

for cycle in $(seq 1 "$cycles"); do
    ext_width=${EXT_WIDTH:-1920}
    ext_height=${EXT_HEIGHT:-1080}
    ext_hidpi=${EXT_HIDPI:-0}
    ext_main=${EXT_MAIN:-0}
    if [ "${MIXED_CYCLES:-0}" = "1" ]; then
        case $(( (cycle - 1) % 4 )) in
            0) ext_width=1920; ext_height=1080; ext_hidpi=0; ext_main=1 ;;
            1) ext_width=1280; ext_height=720; ext_hidpi=1; ext_main=0 ;;
            2) ext_width=1280; ext_height=720; ext_hidpi=1; ext_main=1 ;;
            3) ext_width=1920; ext_height=1080; ext_hidpi=0; ext_main=0 ;;
        esac
    fi
    main_arg=()
    [ "$ext_main" = "1" ] && main_arg=(main)
    VD_SERIAL=${EXT_SERIAL:-2} "$out/vdisplay" "$ext_width" "$ext_height" "$ext_hidpi" "${main_arg[@]}" > "$out/external-$cycle.log" 2>&1 &
    external_pid=$!
    sleep 5
    external=$(display_id "$out/external-$cycle.log")
    if [ -n "$dupin" ]; then
        "$out/warp" "$external" | tee -a "$out/summary.txt"
        summon; snap "$cycle-a-open-on-external"
        hide
    fi
    kill $external_pid
    wait $external_pid 2>/dev/null
    sleep 5
    "$out/warp" "$builtin" | tee -a "$out/summary.txt"
    if [ -n "$dupin" ]; then
        summon; snap "$cycle-b-open-after-unplug"
        hide
    else
        snap "$cycle-b-unplugged"
    fi
done

[ -z "$dupin" ] && start_dupin
summon; snap 9-open-on-builtin
hide
summon; snap 9-open-again
hide

kill $dupin
kill $builtin_pid
echo "--- dupin.stderr.log"; tail -200 "$out/dupin.stderr.log"
