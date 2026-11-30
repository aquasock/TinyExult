#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Build a nextpnr-himbaechel that can start from an earlier build's placement
# (tools/reuse_place.py, tools/nextpnr_reuse.patch, REUSE_FROM in
# tools/ae350_ddr3_sweep.sh).
#
#   nextpnr_reuse.sh [OUT]        (default /home/vash/tools/nextpnr-reuse)
#
# The patch is to common/place/placer_heap.cc: a cell bound from the json is
# fixed by name, but a carry chain or a CLKDIV pair is packed at run time, so a
# design loaded with a stale placement can arrive with a cluster's root bound
# and its members free.  The heap placer places a cluster as a whole from its
# root, so those members would land in neither the solve set nor the location
# map, and total_hpwl() would throw.  normalise_clusters() makes every cluster
# either wholly bound or wholly free before anything reads the design, and a
# log line marks the binary so the sweep can refuse one that lacks it.
#
# The fork is left untouched, as tools/nextpnr_arcs.sh leaves it: the source is
# copied to OUT/src, patched there, and built out of tree into OUT/build.  The
# patched chipdb comes from tools/nextpnr_arcs.sh, which this runs unless
# NEXTPNR_ARCS names an existing build; the two outputs are then one toolchain,
# OUT/nextpnr-himbaechel beside the chipdb it reads.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# openflow_env.sh supplies PYTHONPATH and the Apicula fork the chipdb generator
# imports; without it the build stops at "No module named 'apycula'"
# shellcheck source=tools/openflow_env.sh
source "$root/tools/openflow_env.sh"
out=${1:-/home/vash/tools/nextpnr-reuse}
fork=${NEXTPNR_FORK:-/run/media/vash/GIT/nextpnr-mathieufro}
arcs=${NEXTPNR_ARCS:-/home/vash/tools/nextpnr-tinyvcmi-arcs}
jobs=${JOBS:-$(nproc)}

[[ -f $fork/CMakeLists.txt ]] || { echo "no nextpnr source at $fork" >&2; exit 1; }
[[ -f $arcs/share/himbaechel/gowin/chipdb-GW5AST-138C.bin ]] ||
    { echo "no patched chipdb under $arcs; run tools/nextpnr_arcs.sh first" >&2; exit 1; }

mkdir -p "$out"
rm -rf "$out/src" "$out/build"
mkdir -p "$out/src"
echo "source: $fork (working tree) -> $out/src"
# The working tree, not HEAD: this fork carries uncommitted work of its own that
# the toolchain in use was built with - the NPNR_GOWIN_CLK_FIRST/CLK_LAST global
# router changes in himbaechel/uarch/gowin, which decide whether bus_clk lands on
# GB10 (TinyNES DEV-016) - and a HEAD-only build places, asserts in array2d.h and
# dies.  What was copied is recorded as a diff, so a build can be identified
# later even though the fork has no commit naming it.
(cd "$fork" && git ls-files -z | tar --null -T - -cf -) | tar -xf - -C "$out/src"
(cd "$fork" && git diff HEAD) >"$out/source.diff"
sha256sum "$out/source.diff" | sed 's|^|  local changes recorded: |'
# The reuse patch may already be present when the fork is the one this was
# developed in; apply it only when it is not.
if grep -q "normalise_clusters" "$out/src/common/place/placer_heap.cc"; then
    echo "  reuse patch already present in the copied source"
else
    (cd "$out/src" && patch -p1 --forward --quiet <"$root/tools/nextpnr_reuse.patch")
fi

echo "building: $out/build"
# nextpnr reads its chipdb from <exe dir>/share/, resolved at run time from
# /proc/self/exe (common/kernel/command.cc, proc_share_dirname), so the
# patched chipdb is installed beside the binary below and baked in nowhere
cmake -S "$out/src" -B "$out/build" \
    -DARCH=himbaechel -DHIMBAECHEL_UARCH=gowin -DHIMBAECHEL_GOWIN_DEVICES=GW5AST-138C \
    -DBUILD_GUI=OFF -DBUILD_PYTHON=ON -DCMAKE_BUILD_TYPE=Release \
    >"$out/cmake.log" 2>&1 ||
    { tail -20 "$out/cmake.log"; exit 1; }
make -C "$out/build" -j"$jobs" nextpnr-himbaechel >"$out/build.log" 2>&1 ||
    { tail -20 "$out/build.log"; exit 1; }

mkdir -p "$out/share/himbaechel/gowin"
cp "$arcs/share/himbaechel/gowin/chipdb-GW5AST-138C.bin" "$out/share/himbaechel/gowin/"
cp "$out/build/nextpnr-himbaechel" "$out/nextpnr-himbaechel"
grep -qa "placement reuse support" "$out/nextpnr-himbaechel" ||
    { echo "built binary carries no reuse marker: the patch did not take" >&2; exit 1; }

# The binary must be one that reads that chipdb and does not embed its own.
# Proved by hiding the file: a binary whose chipdb were compiled in would keep
# working, and every timing figure from it would be untimed (TOOL-083).
chipdb="$out/share/himbaechel/gowin/chipdb-GW5AST-138C.bin"
mv "$chipdb" "$chipdb.hold"
if "$out/nextpnr-himbaechel" --device GW5AST-LV138PG484AC1/I0 --json "$out/nonexistent.json" \
        --pack-only --write "$out/nonexistent-out.json" >"$out/probe.log" 2>&1; then
    mv "$chipdb.hold" "$chipdb"
    echo "built binary did not fail without its chipdb: it carries one of its own" >&2
    exit 1
fi
mv "$chipdb.hold" "$chipdb"
grep -q "Unable to read chipdb $chipdb" "$out/probe.log" ||
    { echo "built binary does not look for its chipdb at $chipdb:" >&2; sed -n '1,5p' "$out/probe.log" >&2; exit 1; }
echo "  chipdb read from $chipdb, nothing embedded"

sha256sum "$chipdb" "$out/nextpnr-himbaechel"
echo "NEXTPNR_HIMBAECHEL=$out/nextpnr-himbaechel"
