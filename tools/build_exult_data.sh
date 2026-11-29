#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Build Exult's own data files and the headers its sources include.
#
#   build_exult_data.sh EXULT_SRC [OUT_DIR]     default OUT_DIR build/exult-data
#
# Exult v1.12.1 packs its own graphics, fonts and text into exult.flx,
# exult_bg.flx and exult_si.flx with its host tool expack, which also writes
# exult_flx.h, exult_bg_flx.h and exult_si_flx.h, the index headers the
# engine is compiled against.  This script compiles expack for the host from
# the given source (tools/expack.cc and files/'s libu7file sources, as
# tools/Makefile.am links it), copies data/ to OUT_DIR and follows
# data/Makefile.am's rules there, in their order.  The .flx files go on the
# card beside the game; the headers go on firmware/apps/exult's include path.
set -euo pipefail
src=$(cd "$1" && pwd)
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
out=${2:-$root/build/exult-data}
rm -rf "$out" && mkdir -p "$out/host"

# expack for the host.  A minimal config.h: only the version is asked for.
printf '#define VERSION "1.12.1"\n#define PACKAGE "exult"\n' > "$out/host/config.h"
libu7file="Flat.cc Flex.cc Table.cc IFF.cc U7file.cc U7fileman.cc U7obj.cc utils.cc listfiles.cc crc.cc msgfile.cc"
g++ -std=c++17 -O1 -DHAVE_CONFIG_H -DEXULT_DATADIR=\"data\" -I"$out/host" -I"$src" -I"$src/headers" \
    -I"$src/files" -I"$src/conf" -I"$src/imagewin" -I"$src/shapes" -I"$src/usecode" \
    "$src/tools/expack.cc" $(for f in $libu7file; do echo "$src/files/$f"; done) \
    -o "$out/host/expack"

# data/Makefile.am's rules, in dependency order.
cp -a "$src/data" "$out/data"
cd "$out/data"
x=$out/host/expack
$x -i bg/bg_paperdol.in
$x -i bg/bg_mr_faces.in
$x -i bg/introsfx_mt.in
$x -i bg/introsfx_sb.in
$x -i flx.in
$x -i bg/flx.in
$x -i si/flx.in
ls -l exult.flx exult_bg.flx exult_si.flx exult_flx.h exult_bg_flx.h exult_si_flx.h
