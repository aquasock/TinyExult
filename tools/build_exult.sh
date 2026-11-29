#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Fetch Exult v1.12.1 with the port's patch, build its data, then the program.
#
#   build_exult.sh
#
# 1. Clones github.com/exult/exult at tag v1.12.1 into build/exult-src, checks
#    the commit is cacb4f584901dab59ff288c750d3622d3378435b (EXULT-001) and
#    applies firmware/exult/exult-1.12.1-ae350.patch; an existing checkout is
#    reset to that commit first, so the tree is always the pin plus the patch.
# 2. Builds Exult's exult.flx, exult_bg.flx and exult_si.flx and their index
#    headers into build/exult-data (tools/build_exult_data.sh).
# 3. Builds firmware/apps/exult, the AE350 program, into
#    build/firmware/apps/exult/exult.elf.
# tools/build_toolchain_threads.sh, tools/build_sdl2.sh and
# tools/build_exult_deps.sh must have run.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
src=$root/build/exult-src
pin=cacb4f584901dab59ff288c750d3622d3378435b

if [[ ! -d $src/.git ]]; then
    git clone -q --depth 1 --branch v1.12.1 https://github.com/exult/exult.git "$src"
fi
git -C "$src" checkout -q --force "$pin" 2>/dev/null ||
    { git -C "$src" fetch -q --depth 1 origin tag v1.12.1 && git -C "$src" checkout -q --force "$pin"; }
[[ $(git -C "$src" rev-parse HEAD) == "$pin" ]] || { echo "exult-src is not at $pin" >&2; exit 1; }
git -C "$src" clean -q -fdx
git -C "$src" apply "$root/firmware/exult/exult-1.12.1-ae350.patch"
echo "exult-src: v1.12.1 ($pin) with the AE350 patch"

"$root/tools/build_exult_data.sh" "$src" "$root/build/exult-data"
make -C "$root/firmware/apps/exult" -j"${JOBS:-16}"
