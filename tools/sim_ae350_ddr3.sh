#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# The AE350 system's DDR3 bridge.  First its queue alone:
# fpga/ae350_ddr3/tb_xfifo.v runs xfifo_w and xfifo_r with the reader at
# 100 MHz and at 40 MHz, both stalling, and must pass; then two mutants of
# the queue, with its own checks left out, must fail on the data: room
# promised one entry late, and a read handed out ahead of the write before
# it.  Then fpga/ae350_ddr3/tb_ahb_ddr3.v drives ahb_ram and ahb_ddr3 with
# a pipelined AHB master against a behavioural ddr3_ctl request port, the
# bus clock and PCLK at incommensurate periods, prefetch depths 0 to 3, and
# must pass; then seven mutants of the bridge must fail: a write's mask on
# the doubleword after its own, a written line left valid in its way, a
# written line's pending read let through with the old data, the line
# buffer kept past a write to its line, every SEQ beat taken to be in the
# line of the beat before it, and the queue's two.  Then the video path
# (below).  Nothing here touches the board.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=tools/openflow_env.sh
source "$root/tools/openflow_env.sh" >/dev/null
src=$root/fpga/ae350_ddr3
out=$root/build/sim/ae350_ddr3
mkdir -p "$out"
run() {     # name, defines...
    local name=$1; shift
    iverilog -g2012 -Wall -Wno-timescale -o "$out/$name.vvp" "$@" \
        "$src/tb_ahb_ddr3.v" "$src/ahb_ram.sv" "$src/ahb_ddr3.v" >"$out/$name.build.log" 2>&1 ||
        { cat "$out/$name.build.log"; return 2; }
    vvp -n "$out/$name.vvp" >"$out/$name.log" 2>&1
    grep -E "^(PASS|FAIL)" "$out/$name.log" | tail -1
}
xrun() {    # name, defines...
    local name=$1; shift
    iverilog -g2012 -Wall -Wno-timescale -s tb_xfifo -o "$out/xfifo_$name.vvp" "$@" \
        "$src/tb_xfifo.v" "$src/ahb_ddr3.v" >"$out/xfifo_$name.build.log" 2>&1 ||
        { cat "$out/xfifo_$name.build.log"; return 2; }
    vvp -n "$out/xfifo_$name.vvp" >"$out/xfifo_$name.log" 2>&1
    grep -E "^(PASS|FAIL)" "$out/xfifo_$name.log" | tail -1
}
# The video path: fpga/ae350_ddr3/tb_video.v runs ddr3_arb, vid_fetch,
# vid_pix and the TMDS encoders at their real clocks against the same kind
# of request port, with CPU traffic beside them, checks every pixel of nine
# frames, three of 32 bits with two page flips, two in the 8-bit indexed
# mode at 4x and two at 2x through a palette loaded by PAL, and one back in
# 32 bits, LATE and
# the TMDS symbols, and must pass; then six mutants must fail: the arbiter
# routing a word by the wrong read's tag, each pixel pair swapped, one
# disparity update's sign wrong, ready back in the arbiter's
# request-register enable, which reloads the register in the cycle it
# retires a request and loses the one just committed (ddr3_arb's own
# invariant must fail it), the 8-bit mode's source line y / 8, and its 2x
# scale's line y / 4.
vrun() {    # name, defines...
    local name=$1; shift
    iverilog -g2012 -Wall -Wno-timescale -s tb_video -o "$out/video_$name.vvp" "$@" \
        "$src/tb_video.v" "$src/ddr3_arb.v" "$src/video_ddr3.v" "$src/dvi_tx.v" \
        >"$out/video_$name.build.log" 2>&1 || { cat "$out/video_$name.build.log"; return 2; }
    vvp -n "$out/video_$name.vvp" >"$out/video_$name.log" 2>&1
    grep -E "^(PASS|FAIL)" "$out/video_$name.log" | tail -1
}
# Every video case simulates nine 720p frames, about 25 minutes each in
# Icarus, so all ten start here, in parallel, before the bridge's cases run;
# each writes its verdict line to video_<name>.verdict, judged at the end in
# order.  Serially they took 95 minutes.
vstart() {  # name, defines...
    local name=$1
    rm -f "$out/video_$name.verdict"
    ( vrun "$@" >"$out/video_$name.verdict" ) &
}
vstart base
for m in tag:MUT_TAG pair:MUT_PAIR disparity:MUT_DISP load:MUT_LOAD row8:MUT_ROW8 row2:MUT_ROW2; do
    vstart "${m%%:*}" "-D${m##*:}"
done
vstart skew -DVID_RAM_SKEW
vstart poslaunch -DMUT_POSLAUNCH
vstart poslaunch_skew -DMUT_POSLAUNCH -DVID_RAM_SKEW
verdict() { tail -1 "$out/video_$1.verdict" 2>/dev/null; }

rc=0
for v in "base" "slowread -DXFIFO_SLOW_READ"; do
    set -- $v
    line=$(xrun "$@"); echo "$line"; [[ $line == PASS* ]] || rc=1
    grep -E "^      " "$out/xfifo_$1.log"
done
for m in full:MUT_FULL bypass:MUT_BYPASS; do
    line=$(xrun "${m%%:*}" "-D${m##*:}" -DXFIFO_NOCHECK)
    if [[ $line == FAIL* ]]; then echo "PASS  the queue's ${m%%:*} mutant fails: $line"
    else echo "FAIL  the queue's ${m%%:*} mutant passes: $line"; rc=1; fi
done

line=$(run base); echo "$line"; [[ $line == PASS* ]] || rc=1
grep -E "^      " "$out/base.log"
for m in mask:MUT_MASK noinval:MUT_NOINVAL nopoison:MUT_NOPOISON clkeep:MUT_CLKEEP seqline:MUT_SEQLINE full:MUT_FULL bypass:MUT_BYPASS; do
    line=$(run "${m%%:*}" "-D${m##*:}")
    if [[ $line == FAIL* ]]; then echo "PASS  the ${m%%:*} mutant fails: $line"
    else echo "FAIL  the ${m%%:*} mutant passes: $line"; rc=1; fi
done

wait
line=$(verdict base); echo "$line"; [[ $line == PASS* ]] || rc=1
grep -E "^      " "$out/video_base.log"
for m in tag pair disparity load row8 row2; do
    line=$(verdict $m)
    if [[ $line == FAIL* ]]; then echo "PASS  the $m mutant fails: $line"
    else echo "FAIL  the $m mutant passes: $line"; rc=1; fi
done

# The block RAMs' clock skew (VIDEO-005, VIDEO-007): with VID_RAM_SKEW the
# RAMs take their inputs 1 ns after pix_clk, as on the board, where pix_clk is
# general-routed.  The falling-edge launch must pass so; the old rising-edge
# launch (MUT_POSLAUNCH) must pass without the skew, being the old design, and
# fail with it.
line=$(verdict skew); echo "${line/PASS/PASS  skewed RAM clock:}"; [[ $line == PASS* ]] || rc=1
line=$(verdict poslaunch)
if [[ $line == PASS* ]]; then echo "PASS  the old launch passes unskewed: $line"
else echo "FAIL  the old launch fails unskewed: $line"; rc=1; fi
line=$(verdict poslaunch_skew)
if [[ $line == FAIL* ]]; then echo "PASS  the old launch fails skewed: $line"
else echo "FAIL  the old launch passes skewed: $line"; rc=1; fi
exit $rc
