#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
here=$PWD
tools=$PWD/build/wave-tools/local/usr
out=$PWD/../results/waveforms
work=$PWD/build/trace
export LD_LIBRARY_PATH="$tools/lib/x86_64-linux-gnu:${LD_LIBRARY_PATH:-}"
export PATH="$tools/bin:$PATH"
export GDK_BACKEND=x11
export DISPLAY=:125
export NO_AT_BRIDGE=1 GSETTINGS_BACKEND=memory
cd "$out/views"
if [[ -x $tools/bin/proot && ! -x /usr/bin/xkbcomp ]]; then
    server=(proot -b "$tools/bin/xkbcomp:/usr/bin/xkbcomp" Xvfb -xkbdir "$tools/share/X11/xkb")
else
    server=(Xvfb)
fi
setsid "${server[@]}" "$DISPLAY" -nolisten tcp -screen 0 2100x600x24 -noreset >"$work/display.log" 2>&1 &
sid=$!
trap 'kill -- "-$sid" 2>/dev/null || true' EXIT
sleep 1
kill -0 "$sid"
for view in $(python3 -c 'import sys; sys.path.insert(0,"../../../software"); from wave_scan import groups; print(" ".join(g[0]+".gtkw" for g in groups))'); do
    name=${view%.gtkw}
    if [[ $# -gt 0 && "$name" != "$1" ]]; then continue; fi
    gtkwave -M -r "$here/wave.rc" -S "$name.tcl" "$name.vcd" "$view" >"$work/$name.log" 2>&1 &
    pid=$!
    sleep 1.3
    kill -0 "$pid"
    xwd -silent -root -out "$work/$name.xwd"
    kill "$pid"
    wait "$pid" || true
done
