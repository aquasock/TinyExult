#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Build the AE350 image, fpga/ae350_ddr3: the DDR3 controller image of
# tools/ddr3_ctrl_sweep.sh with the AE350 system as the controller's second
# client.  Builds the boot ROM firmware, synthesises once, checks the DDR3
# I/O boundary, and places and routes each seed in parallel with every path
# timed, reporting each seed's clocks.
#
#   ae350_ddr3_sweep.sh OUT_DIR SEED...
#
# Eight seeds, not twelve: that is the operator's standing direction for this
# project, and it is cheap now that REUSE_FROM makes a seed five minutes rather
# than thirty (TOOL-085).  Screen the eight through tools/board_gate.sh and
# deploy one that passes.  Go beyond eight only when all eight fail and the
# operator asks, or when a specific seed is being rechecked.
#
# Synthesis and placement are tools/ddr3_ctrl_sweep.sh's (delay-driven
# abc9, --placer-heap-beta 0.7, the patched chipdb of tools/nextpnr_arcs.sh
# as $NEXTPNR_HIMBAECHEL).  The A25's bus clock must reach the AE350 through
# global branch GB10, which nextpnr gives it when it routes bus_clk first
# (TinyNES DEV-016), so NPNR_GOWIN_CLK_FIRST is bus_clk by default, and
# tools/ae350_clock_check.py fails a seed whose routed design does not feed
# the AE350's taps from GB10, whose pixel clock uses an unmeasured clock
# bridge, or whose video block RAM is on two clocks or in another width.
# TINYVCMI_PIX_TRIAL=1 lets a pixel-clock bridge set not yet measured on the
# board through, marked UNMEASURED.
# tools/ae350_place.py keeps the AE350 system's fabric beside the AE350
# macro.  TINYVCMI_SWEEP_STA=1 runs tools/ddr3_sta.py as a nextpnr post-route
# hook for every seed, dumping the routed graph to that seed's own
# $out/s<N>/sta.json, so tools/ddr3_sta.py can list every failing endpoint
# rather than nextpnr's worst path per clock pair.  $TINYVCMI_SWEEP_EXTRA is
# appended to nextpnr's arguments for every seed, for other diagnostics.
# Each seed's line also counts nextpnr's hold violations, and those into the
# video's block RAMs apart.  Those RAMs' inputs come from falling-edge
# registers with half a pixel clock of hold margin (VIDEO-007), so any such
# violation is a regression: something, such as Yosys's read-first write
# delay, has come between those registers and the RAMs again.  A chosen seed
# is accepted only after tools/vid8_check.py passes on the board.
#
# REUSE_FROM=DIR starts each seed from an earlier build's placement
# (tools/reuse_place.py): DIR is a seed directory of a previous sweep
# ($out/s<N>) or its ctrl-routed.json.  Placement then takes seconds instead
# of twenty minutes and lands on the same bels for all but the handful of
# carry chains whose packing changed, so a seed varies only the routing.  It
# needs a nextpnr carrying tools/nextpnr_reuse.patch, and this script refuses
# one that does not.  The reused placement is a sample of the pixel clock's
# skew (TOOL-084), so an image built this way is screened by
# tools/board_gate.sh like any other and is not accepted on its timing alone.
# Nothing here touches the board.  Run tools/sim_ae350_ddr3.sh and
# tools/sim_ddr3_ctrl.sh first.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=tools/openflow_env.sh
source "$root/tools/openflow_env.sh"
out=$(mkdir -p "$1" && cd "$1" && pwd); shift
src="$root/fpga/ddr3_ctrl"; wsrc="$root/fpga/ddr3_write"; ssrc="$root/fpga/ae350_ddr3"
cells="$oss_suite/share/yosys/gowin/cells_xtra_gw5a.v"
[[ -f $(dirname "$nextpnr_himbaechel")/share/himbaechel/gowin/chipdb-GW5AST-138C.bin &&
   -f $(dirname "$nextpnr_himbaechel")/genfix/chipdb.bba ]] ||
    { echo "refused: $nextpnr_himbaechel is not a tools/nextpnr_arcs.sh build, whose timing" >&2
      echo "  leaves every path through a LUT1 to LUT3 untimed (TOOL-065, TOOL-070); set" >&2
      echo "  NEXTPNR_HIMBAECHEL=$tang_tools/nextpnr-tinyvcmi-arcs/nextpnr-himbaechel" >&2
      echo "  (a warning here let three sweeps, x4 to x6, through untimed: VIDEO-006)" >&2
      exit 1; }
(cd "$root/tools" && python3 ddr3_write.py --check) || exit 1
make -s -C "$root/firmware/boot" BUILD="$out/firmware" >"$out/firmware.log" 2>&1 ||
    { cat "$out/firmware.log"; exit 1; }
# the ROM's INIT_FILE is read at synthesis, relative to the directory yosys runs in
cd "$out" && mkdir -p build/firmware/boot && cp firmware/boot.hex build/firmware/boot/boot.hex
# hdl-util's HDMI transmitter (fpga/ae350_ddr3/hdmi, TinyNES's fpga/hdmi) takes
# its samples as unpacked array ports, which Yosys's classic front end models
# as memories and rejects, so those files go through read_slang while the rest
# of the design stays on read_verilog (TinyNES's tools/build_ae350_soc.sh takes
# the same split for the same reason).  Primitive visibility needs the cell
# libraries twice over, once as -v sources and once as --blackboxed-module, or
# a primitive is dropped without a word.
shim="$out/shim"
mkdir -p "$shim"
datdir=$(yosys-config --datdir 2>/dev/null)
[[ -n "${datdir:-}" && -d "$datdir/gowin" ]] || datdir="$oss_suite/share/yosys"
awk '/^[[:space:]]*specify[[:space:]]*$/ { skip=1 }
     !skip { print }
     /^[[:space:]]*endspecify[[:space:]]*$/ { skip=0 }' \
    "$datdir/gowin/cells_sim.v" > "$shim/cells_sim_nospecify.v"
cp "$datdir/gowin/cells_xtra_gw5a.v" "$shim/cells_xtra_gw5a.v"
export LC_ALL=C
libmods=$(grep -hoE '^[[:space:]]*module [A-Za-z_][A-Za-z0-9_]*' "$shim"/cells_*.v |
          awk '{print $2}' | sort -u)
dnames=$(grep -rhoE '^[[:space:]]*[A-Za-z_][A-Za-z0-9_]*' "$ssrc" "$ssrc/hdmi" \
              --include=*.v --include=*.sv 2>/dev/null |
         sed 's/^[[:space:]]*//' | sort -u)
bb=$(comm -12 <(echo "$libmods") <(echo "$dnames")) || true
bbflags=$(echo "$bb" | sed 's/^/--blackboxed-module /' | paste -sd' ')
hdmi_srcs="$ssrc/hdmi/hdmi_silent.sv $ssrc/hdmi/hdmi.sv $ssrc/hdmi/packet_assembler.sv $ssrc/hdmi/packet_picker.sv $ssrc/hdmi/audio_sample_packet.sv $ssrc/hdmi/audio_clock_regeneration_packet.sv $ssrc/hdmi/audio_info_frame.sv $ssrc/hdmi/auxiliary_video_information_info_frame.sv $ssrc/hdmi/source_product_description_info_frame.sv $ssrc/hdmi/serializer.sv $ssrc/hdmi/tmds_channel.sv"
yosys -Q -T -q -l "$out/synth.log" -p "
    read_verilog -lib $cells
    read_verilog -lib $shim/cells_xtra_gw5a.v
    read_slang --std 1800-2017 -U SYNTHESIS -D GW_IDE --allow-use-before-declare --allow-lib-module-redef $bbflags -v $shim/cells_sim_nospecify.v -v $shim/cells_xtra_gw5a.v -I $ssrc/hdmi $hdmi_srcs
    read_verilog $ssrc/top.v $wsrc/wr_core.v $wsrc/rd_align.v $wsrc/rd_check.v
    read_verilog $src/ctrl_glue.v $src/dfi_phy.v $src/ddr3_derot.v $src/ddr3_bist.v
    read_verilog $src/ddr3_ctl.v $ssrc/ahb_ddr3.v
    read_verilog $ssrc/ddr3_arb.v $ssrc/ddr3_perf.v $ssrc/video_ddr3.v $ssrc/dvi_tx.v
    read_verilog -sv $ssrc/ahb_boot_rom.sv $ssrc/ahb_ram.sv $ssrc/exts_uart.sv $ssrc/exts_video.sv $ssrc/exts_perf.sv $ssrc/i2s_out.sv
    read_verilog -sv $ssrc/ae350_sys.sv
    synth_gowin -family gw5a -top top -run :map_luts
    sort
    read_verilog -icells -lib -specify +/abc9_model.v
    abc9 -maxlut 8 -W ${ABCW:-3000} -D ${ABCD:-9000}
    clean
    synth_gowin -family gw5a -top top -run map_cells:
    write_json $out/ctrl.json
" || exit 1
python3 "$root/tools/ddr3_boundary_check.py" "$out/ctrl.json" || exit 1
# An earlier build's placement, if one is offered.  nextpnr binds what the
# json says and will not move it, and a partially bound cluster is what the
# patch's normalise_clusters() exists to repair, so both the patch and the
# placement have to be there before a seed runs.
json="$out/ctrl.json"
if [[ -n ${REUSE_FROM:-} ]]; then
    src=${REUSE_FROM}
    [[ -d $src ]] && src="$src/ctrl-routed.json"
    [[ -f $src ]] || { echo "refused: REUSE_FROM=$REUSE_FROM has no ctrl-routed.json" >&2; exit 1; }
    grep -qa "placement reuse support" "$nextpnr_himbaechel" || {
        echo "refused: $nextpnr_himbaechel lacks tools/nextpnr_reuse.patch, and would" >&2
        echo "  throw on a partially bound cluster; build it with tools/nextpnr_reuse.sh" >&2
        exit 1; }
    python3 "$root/tools/reuse_place.py" "$src" "$out/ctrl.json" "$out/reuse.json" \
        --cst "$ssrc/top.cst" || exit 1
    json="$out/reuse.json"
fi
# bus_clk must reach the AE350 through GB10 (TinyNES DEV-016) and the pixel
# clock must use a measured bridge set; tools/ae350_clock_check.py checks
# both on the routed design, whatever this order is.
export NPNR_GOWIN_CLK_FIRST=${NPNR_GOWIN_CLK_FIRST:-bus_clk}
for s in "$@"; do
    sta=""; [[ -n ${TINYVCMI_SWEEP_STA:-} ]] && \
        sta="--post-route $root/tools/ddr3_sta.py"
    (TINYVCMI_CTRL_JSON=$json TINYVCMI_CST=$ssrc/top.cst TINYVCMI_SDC=$ssrc/open.sdc \
     TINYVCMI_STA_DUMP=$out/s$s/sta.json \
     TINYVCMI_PNR_EXTRA="--timing-allow-fail --placer-heap-beta 0.7 --pre-place $root/tools/ae350_place.py $sta ${TINYVCMI_SWEEP_EXTRA:-}" \
     "$root/tools/ddr3_pin_seed.sh" "$s" "$out/s$s" >"$out/s$s.out" 2>&1) &
done
wait
for s in "$@"; do
    log=$out/s$s/nextpnr.log
    if grep -q "Program finished normally" "$log" 2>/dev/null && [[ -f $out/s$s/ctrl.fs ]]; then
        clocks=$(grep -hE "Max frequency for clock" "$log" |
                 awk -F"'" '{last[$2] = $0} END {for (k in last) print last[k]}' | sort |
                 sed 's/.*clock *//' | tr -s ' ' | tr '\n' ' ')
        # nextpnr's hold violations, which a passing Fmax does not show: on
        # the pixel clock, which runs on general routing (TOOL-075), a race
        # into the video's block RAMs (vpix.*_mem) corrupted pixels and
        # palette entries (VIDEO-005, VIDEO-007), so those are counted apart
        # and should be none
        holds=$(grep -m1 -oE '[0-9]+ Hold/min time violations' "$log" | cut -d' ' -f1)
        rams=$(awk '/Hold\/min time violation for clock .posedge pix_clk/{p=1} /Hold\/min time violation for clock/ && !/pix_clk/{p=0} p && /hold -?[0-9.]+ -?[0-9.]+ Source vpix\.[a-z]+_mem/' "$log" | wc -l)
        holdtxt=" holds ${holds:-0} (video RAM ${rams})"
        if check=$(python3 "$root/tools/ae350_clock_check.py" ${TINYVCMI_PIX_TRIAL:+--trial-pixel-bridges} \
                   "$out/s$s/ctrl-routed.json" 2>&1); then
            echo "seed $s: $clocks$holdtxt$(grep -o 'pix_clk bridges:.*' <<<"$check")$(grep -q UNMEASURED <<<"$check" && echo ' UNMEASURED')"
        else
            echo "seed $s: FAIL clocks: $(grep FAIL <<<"$check" | tr '\n' ' ')$clocks"
        fi
    else
        echo "seed $s: refused ($(grep -h ERROR "$log" 2>/dev/null | head -1)$(cat "$out/s$s/FAILED" 2>/dev/null))"
    fi
done
