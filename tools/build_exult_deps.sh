#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Build the libraries Exult v1.12.1 links, for the AE350 with C++ threads.
#
#   build_exult_deps.sh [STEP...]     default: every step, in order
#
# Steps: zlib ogg vorbis.  Exult's configure.ac requires ogg >= 1.0,
# vorbis >= 1.0.1 and vorbisfile, and uses zlib for zipped saves
# (EXULT-001).  Each builds unmodified with the threaded GCC
# (tools/build_toolchain_threads.sh, which must have run) through
# tools/cmake/ae350-threads.cmake, as static libraries installed into
# build/deps/prefix, and leaves a stamp so that a later run skips it; remove
# build/deps/stamps/<step> to build one again.  Logs go to build/deps/logs.
#
# Adapted from TinyVCMI 3525a24 tools/build_vcmi_deps.sh.  Each tarball's
# SHA-256 is pinned: zlib's as TinyVCMI pinned it, libogg's and libvorbis's
# fetched from downloads.xiph.org on 2026-11-28 and equal to the SHA256SUMS
# Xiph publishes beside them.  Nothing is written outside build/deps;
# nothing fetched is committed.
set -uo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
out=$root/build/deps
dl=$out/dl src=$out/src bld=$out/build prefix=$out/prefix
stamps=$out/stamps logs=$out/logs
toolchain=$root/tools/cmake/ae350-threads.cmake
jobs=${JOBS:-16}
mkdir -p "$dl" "$src" "$bld" "$prefix" "$stamps" "$logs" || exit 1
[[ -x $root/build/toolchain/gcc-posix/bin/riscv-none-elf-g++ ]] ||
    { echo "run tools/build_toolchain_threads.sh first" >&2; exit 2; }
command -v cmake >/dev/null && command -v ninja >/dev/null ||
    { echo "cmake and ninja are needed" >&2; exit 2; }

declare -A url sum file dir
url[zlib]=https://github.com/madler/zlib/releases/download/v1.3.1/zlib-1.3.1.tar.gz
sum[zlib]=9a93b2b7dfdac77ceba5a558a580e74667dd6fede4585b91eefb60f03b72df23
file[zlib]=zlib-1.3.1.tar.gz dir[zlib]=zlib-1.3.1
url[ogg]=https://downloads.xiph.org/releases/ogg/libogg-1.3.6.tar.xz
sum[ogg]=5c8253428e181840cd20d41f3ca16557a9cc04bad4a3d04cce84808677fa1061
file[ogg]=libogg-1.3.6.tar.xz dir[ogg]=libogg-1.3.6
url[vorbis]=https://downloads.xiph.org/releases/vorbis/libvorbis-1.3.7.tar.xz
sum[vorbis]=b33cc4934322bcbf6efcbacf49e3ca01aadbea4114ec9589d1b1e9d20f72954b
file[vorbis]=libvorbis-1.3.7.tar.xz dir[vorbis]=libvorbis-1.3.7

# fetch <step>: the pinned tarball, checked.
fetch() {
    local f=$dl/${file[$1]}
    [[ -s $f ]] || curl -sfL --retry 3 -o "$f" "${url[$1]}" ||
        { echo "$1: download failed" >&2; return 1; }
    local got; got=$(sha256sum "$f" | cut -d' ' -f1)
    [[ $got == "${sum[$1]}" ]] ||
        { echo "$1: ${file[$1]} digest $got, expected ${sum[$1]}" >&2; return 1; }
}

# unpack <step>: into src/, once.
unpack() {
    [[ -d $src/${dir[$1]} ]] || tar xf "$dl/${file[$1]}" -C "$src"
}

# cm <step> [cmake args...]: configure, build and install, logged.
cm() {
    local name=$1; shift
    cmake -S "$src/${dir[$name]}" -B "$bld/$name" -G Ninja \
        -DCMAKE_TOOLCHAIN_FILE="$toolchain" \
        -DCMAKE_INSTALL_PREFIX="$prefix" -DCMAKE_PREFIX_PATH="$prefix" \
        -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
        -DBUILD_SHARED_LIBS=OFF "$@" &&
    cmake --build "$bld/$name" -j"$jobs" &&
    cmake --install "$bld/$name"
}

step_zlib() {
    cm zlib -DZLIB_BUILD_EXAMPLES=OFF || return 1
    # On a Generic system zlib's CMake names its archives libzlib.a and
    # libzlibstatic.a; -lz wants libz.a.
    install -m644 "$prefix/lib/libzlibstatic.a" "$prefix/lib/libz.a"
}

step_ogg() {
    cm ogg -DBUILD_TESTING=OFF -DINSTALL_DOCS=OFF
}

step_vorbis() {
    cm vorbis -DOGG_ROOT="$prefix" -DBUILD_TESTING=OFF
}

steps=("$@")
[[ ${#steps[@]} -gt 0 ]] || steps=(zlib ogg vorbis)
for s in "${steps[@]}"; do
    [[ -n ${url[$s]:-} ]] || { echo "unknown step $s" >&2; exit 2; }
    if [[ -e $stamps/$s ]]; then echo "$s: built"; continue; fi
    echo "$s: building"
    { fetch "$s" && unpack "$s" && "step_$s"; } > "$logs/$s.log" 2>&1 ||
        { echo "$s: FAILED, see $logs/$s.log" >&2; tail -25 "$logs/$s.log" >&2; exit 1; }
    touch "$stamps/$s"
done
echo "installed into $prefix"
