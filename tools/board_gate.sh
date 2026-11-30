#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Put one AE350 image through the board gate, unattended:
#
#   tools/board_gate.sh IMAGE.bin CARD_NAME
#
# 1. tangput IMAGE.bin to /root/cores/console138k/CARD_NAME, read back by
#    SHA-256 (tools/tang_console.py put).
# 2. tools/tang_up.sh CARD_NAME: DDR3 training error 0 on all four lanes, the
#    memory test clean, the hand-over.
# 3. vid8_test at 4x and at 2x, each followed by tools/vid8_check.py: no
#    one-pixel, block or palette fault in 99 frames (VIDEO-005, VIDEO-007).
#    A capture of the card's own "No Video" screen is retried once.
# 4. audio_test, recorded off the HDMI capture card by tools/audio_check.py:
#    the right pitches, a steady level and no dropout (AUDIO-005).
#
# The vid8_test builds are build/gate/vid8_test-x4.elf and -x2.elf, made
# here when missing.  Logs and captures go to build/runs/gate-CARD_NAME-<time>.
# The operator's eye and ear in Exult remain the last step; this script does
# not start it.  It does not change /root/cores/console138k/tinyexult.bin
# unless CARD_NAME is that.  Exit status 0 only when every step passed.
set -uo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
[[ $# -eq 2 ]] || { sed -n '3,22p' "$0"; exit 2; }
image=$1 name=$2
out=$root/build/runs/gate-$name-$(date +%Y%m%dT%H%M%S)
gate=$root/build/gate
mkdir -p "$out" "$gate"
run() { timeout 200 python3 "$root/tools/tang_ae350run.py" --timeout 120 "$@"; }

for sc in 4 2; do
    [[ -f $gate/vid8_test-x$sc.elf ]] && continue
    make -s -C "$root/firmware/apps/vid8_test" clean >/dev/null 2>&1
    make -s -C "$root/firmware/apps/vid8_test" VID8_SCALE=$sc >/dev/null ||
        { echo "gate: vid8_test x$sc does not build" >&2; exit 1; }
    cp "$root/build/firmware/apps/vid8_test/vid8_test.elf" "$gate/vid8_test-x$sc.elf"
done
make -s -C "$root/firmware/apps/audio_test" >/dev/null ||
    { echo "gate: audio_test does not build" >&2; exit 1; }

fails=0
step() { echo "gate: $1: $2"; [[ $2 == PASS* ]] || fails=$((fails + 1)); }

timeout 300 python3 "$root/tools/tang_console.py" put "$image" \
    "/root/cores/console138k/$name" >"$out/put.log" 2>&1
want=$(sha256sum "$image" | cut -d' ' -f1)
grep -q "host sha256: $want" "$out/put.log" && step upload "PASS $want" ||
    { step upload "FAIL (see $out/put.log)"; exit 1; }

if "$root/tools/tang_up.sh" "$name" >"$out/up.log" 2>&1; then
    step training "PASS $(grep -a 'training:' "$out/up.log" | cut -c1-80)"
else
    step training "FAIL (see $out/up.log)"; exit 1
fi

for sc in 4 2; do
    run "$gate/vid8_test-x$sc.elf" >"$out/vid8-x$sc.log" 2>&1
    grep -aq 'VID8 OK' "$out/vid8-x$sc.log" || step "vid8_test x$sc" "FAIL (see $out/vid8-x$sc.log)"
    for try in 1 2; do
        python3 "$root/tools/vid8_check.py" "$out/check-x$sc" 100 "$sc" >"$out/check-x$sc.txt" 2>&1
        rc=$?
        grep -q 'bar 0 (entry 0): rgb \[0, 0, 0\]' "$out/check-x$sc.txt" || break
        sleep 10            # the card had not locked: its "No Video" screen
    done
    if [[ $rc -eq 0 ]]; then step "picture x$sc" "PASS"
    else step "picture x$sc" "FAIL: $(grep -cE 'faults/frame max +[1-9]' "$out/check-x$sc.txt") bands, $(grep -o 'palette [0-9]* wrong' "$out/check-x$sc.txt") (see $out/check-x$sc.txt)"; fi
done
rm -f "$out"/check-x?.yuyv        # 184 MB each; the verdicts are kept

run "$root/build/firmware/apps/audio_test/audio_test.elf" >"$out/audio.log" 2>&1 &
until grep -aq 'TinyVCMI RUN' "$out/audio.log" 2>/dev/null; do sleep 0.5; done
python3 "$root/tools/audio_check.py" "$out/tone" 10 >"$out/audio_check.txt" 2>&1
rc=$?
wait
grep -a 'AUDIO OK' "$out/audio.log" >/dev/null || step "audio_test" "FAIL (see $out/audio.log)"
if [[ $rc -eq 0 ]]; then step audio "PASS ($(grep -a 'AUDIO OK' "$out/audio.log" | grep -o 'UNDER=[0-9]* DROPS=[0-9]*'))"
else step audio "FAIL: $(grep -E 'gaps|WRONG' "$out/audio_check.txt" | head -2 | tr -s ' ' | tr '\n' ';') (see $out/audio_check.txt)"; fi

echo "gate: $name $([[ $fails -eq 0 ]] && echo PASSED || echo "FAILED $fails step(s)"); logs in $out"
[[ $fails -eq 0 ]]
