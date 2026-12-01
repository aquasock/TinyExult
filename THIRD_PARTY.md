# Third-party components

What TinyExult imports from elsewhere, under what licence, and what is
obliged in return. TinyExult itself is GPL-3.0-only (`LICENSE`); components
below keep their own licences, and that is recorded here per PROV-001.

Nothing in this file is copied code unless it says so. Measurements, interfaces
and design lessons taken from sibling projects are recorded in
`.ai/core-reference.md` and carry no licence obligation.

---

## TinyVCMI v0.2.0 (the base this project starts from)

- **Use:** everything below the game. The AE350 system, the open-flow DDR3
  controller and their build and simulation tools (`fpga/`, `tools/`), the
  boot ROM and runtime (`firmware/boot`, `firmware/common`, `firmware/rt`),
  the SDL2 port (`firmware/sdl`), the test programs in `firmware/apps`, the
  host tests and the DDR3 documentation in `docs/` were imported from
  TinyVCMI at commit `3525a24` (tag `v0.2.0`), with the VCMI engine port,
  its plan and its screenshot left out (PROV-002).
- **Licence:** GPL-3.0-only, the same author's project; the AE350 system and
  the runtime started from TinyNES's, under the same licence.
- **Modifications since the import** are this repository's history; the
  first are `firmware/rt/glob.c`, the `.cc` rule in `firmware/rt/rt.mk`, and
  `tools/build_sdl2.sh`'s dummy URL backend.

## SDL2 2.32.10

- **Use:** the engine's presentation and input layer. Exult v1.12.1 needs
  SDL2 2.0.16 or later (EXULT-001); this build, its `tinyvcmi` video driver
  and its patches come from TinyVCMI (below). From TinyExult the build also
  compiles SDL's dummy `SDL_OpenURL` backend (`src/misc/dummy`), which
  Exult's menu reaches.
- **Licence:** zlib. SDL2 is not GPL, and linking it does not change this
  project's licence. The files this project adds to SDL's build carry
  `SPDX-License-Identifier: Zlib` in their headers.
- **Not committed:** SDL's source is fetched by `tools/build_sdl2.sh` and
  unpacked under `build/sdl/`, which is ignored. Only this project's own
  additions live in `firmware/sdl/`.
- **Source:** <https://github.com/libsdl-org/SDL>, release
  `release-2.32.10`. The tarball's SHA-256 is pinned in
  `tools/build_sdl2.sh`.
- **Modifications:** four patches, all in `firmware/sdl/`, each carrying a
  TinyVCMI comment at the point of change:
  - `sdl2-riscv-atomics.patch` — `src/atomic/SDL_spinlock.c` gains an RV32A
    branch for `SDL_AtomicTryLock`: an ordinary load of the lock word, then
    `lr.w.aq`/`sc.w`, on every pass, because this A25 completes an atomic
    only on a line already in its D-cache (AE350-011). Entry 37's version, one
    `amoswap.w.aq`, hung on such a miss. The branch is used only by a build
    with the A extension: the default build is `rv32imc`, where
    `SDL_config_tinyvcmi.h` sets `HAVE_GCC_ATOMICS` and SDL's atomics go
    through `firmware/rt/atomic.c`.
  - `sdl2-baremetal-dynapi.patch` — `src/dynapi/SDL_dynapi.h` disables the
    dynamic API for bare-metal RISC-V, as SDL does for PS2, PSP and RISC OS.
  - `sdl2-tinyvcmi-bootstrap.patch` — `src/video/SDL_video.c` declares and
    registers the `tinyvcmi` driver in SDL's bootstrap table.
  - `sdl2-tinyvcmi-zerocopy.patch` — `src/render/software/SDL_render_sw.c`,
    for the `tinyvcmi` driver only, makes a window-sized streaming texture
    over the window surface's own pixels and skips a copy of such a texture
    onto itself, so that the program's screen is drawn straight into the shown page.

## GCC 15.2.0 (libgcc, libstdc++) with POSIX threads, on newlib 4.5.0

- **Use:** the C++ runtime of programs built with `RT_THREADS := 1`
  (`firmware/rt/rt.mk`), so that `std::thread`, `std::mutex`,
  `std::condition_variable`, `std::shared_mutex`, `thread_local` and the
  rest exist for the engines. Exult's game loop is single-threaded, but its
  libraries and the runtime use the same toolchain as TinyVCMI's VCMI. The xPack toolchain's own libraries were configured
  `--disable-threads` and have none of them.
- **Licence:** libgcc and libstdc++ are GPL-3.0-or-later with the GCC
  Runtime Library Exception 3.1, which lets the programs linked with them be
  distributed under their own terms, as with the xPack toolchain's copies.
  newlib (libc, libm) is under its own permissive licences, unchanged from
  the xPack's build. GMP, MPFR, MPC and ISL are used only by the compiler on
  the host and do not reach the AE350.
- **Not committed:** `tools/build_toolchain_threads.sh` fetches the GCC
  tarball (SHA-256 pinned; its GNU signature by RSA key
  `7F74F97C103468EE5D750B583AB00996FC26A641` verified on 2026-11-28), runs
  GCC's own `contrib/download_prerequisites`, copies the xPack's newlib
  headers and `rv32imc/ilp32` libraries into a private sysroot, and builds
  everything under `build/toolchain/`, which is ignored.
- **Source:** <https://ftp.gnu.org/gnu/gcc/gcc-15.2.0/>, and the newlib
  4.5.0.20241231 the xPack `riscv-none-elf-gcc` 15.2.0-1 ships.
- **Modifications:** two, both made by the build script with a `TinyVCMI`
  marker at the point of change and none to the compiler's or libraries'
  code: the sysroot copy's `sys/features.h` turns on newlib's POSIX thread,
  timeout, reader-writer lock, timer, monotonic clock and clock selection
  options, so that `<pthread.h>` and `<time.h>` declare what
  `firmware/rt/pthread.c` provides; and libstdc++'s generated `configure`
  gains a case for bare-metal `elf` targets that marks `nanosleep`,
  `sched_yield` and the monotonic and real-time clocks present, which it
  cannot test by linking in a cross build.
- **Obligations:** none beyond the exception's, for programs; the
  toolchain itself, if passed on, goes with its source.

## zlib 1.3.1, libogg 1.3.6, libvorbis 1.3.7

- **Use:** linked into Exult, which requires Ogg Vorbis (its digital music
  and sound packs) and uses zlib for zipped saves (EXULT-001). Built by
  `tools/build_exult_deps.sh` with the threaded toolchain through
  `tools/cmake/ae350-threads.cmake` into `build/deps/prefix`.
- **Licences:** zlib — zlib licence; libogg and libvorbis — BSD-3-Clause
  (Xiph.Org).
- **Not committed:** each tarball is fetched with its SHA-256 pinned: zlib's
  as TinyVCMI pinned it, libogg's and libvorbis's from downloads.xiph.org on
  2026-11-28, equal to the SHA256SUMS Xiph publishes beside them.
- **Modifications:** none.
- **Obligations:** the libraries' copyright notices and licence texts go
  with a distributed binary.

## Exult v1.12.1

- **Use:** the game engine this project ports (EXULT-001), compiled from its
  own sources into one AE350 program by `firmware/apps/exult`.
- **Licence:** GPL-2.0-or-later, which permits its use in a GPL-3.0 work.
- **Not committed:** `tools/build_exult.sh` clones
  <https://github.com/exult/exult> at tag `v1.12.1`, checks the commit is
  `cacb4f584901dab59ff288c750d3622d3378435b` and applies the port's patch,
  under `build/`, which is ignored.
- **Modifications:** `firmware/exult/exult-1.12.1-ae350.patch`, whose header
  says what it changes: `exult.cc`'s `main` renamed for
  `firmware/apps/exult/main.cpp` to run on a thread, SDL initialised with
  video only, and `files/listfiles.cc`'s "no match" test made portable.
  `firmware/exult/config.h` replaces the header Exult's configure script
  generates.
- **Data:** `tools/build_exult_data.sh` builds Exult's own `exult.flx`,
  `exult_bg.flx` and `exult_si.flx` from its `data/` directory with its
  `expack` tool compiled for the host; they are Exult's GPL data and go on
  the card beside the game, not into this repository.
- **Obligations:** a distributed program must come with Exult's source and
  the patch, as the GPL requires; both are public.

## Ultima VII (game data, not distributed)

The Black Gate and Serpent Isle data the port runs is the user's own copy, the
GOG releases (installers `setup_ultima_vii_-_the_black_gate_1.0_(22308).exe`
and `setup_ultima_vii_-_serpent_isle_1.0_(22308).exe`), unpacked with
`innoextract` under `build/gog/` and copied to the card. It is copyright
Origin Systems and Electronic Arts, and none of it is in this repository or
its releases.

`docs/images/exult-trinsic-v0.1.0.png`, the release's screenshot, is a capture
of that same copy running on the board: it shows Ultima VII's graphics, which
are those copyright holders' art and are not covered by this repository's
licence. It is included at the operator's request, as TinyVCMI's release notes
include a screenshot of Heroes III.

## SDL2 drivers written for this project

`firmware/sdl/SDL_tinyvcmivideo.c`, `SDL_tinyvcmivideo.h`,
`SDL_tinyvcmciaudio.c` and `SDL_systimer_tinyvcmi.c` implement SDL's platform
interfaces for the AE350.  The audio driver is registered in SDL's
`SDL_audio.c` by `sdl2-tinyvcmi-audio-bootstrap.patch`, the same arrangement
the video driver's `sdl2-tinyvcmi-bootstrap.patch` makes.
`firmware/sdl/SDL_trace_tinyvcmi.c` is a GCC `-finstrument-functions` hook
linked only into the diagnostic build that `SDL_TRACE=1 tools/build_sdl2.sh`
makes.
They are this project's code, written against SDL's driver contract, and are
released under the zlib licence so that they can be compiled as part of SDL;
they are not derived from any SDL driver's source.

`firmware/sdl/SDL_config_tinyvcmi.h` and `SDL_config.h` configure SDL for
`rv32imac` bare metal, with the audio driver (`SDL_AUDIO_DRIVER_TINYVCMI`)
selected and SDL's own thread layer left out (the audio driver runs the
callback on the runtime's pthreads instead, AUDIO-003). `SDL_config_minimal.h` in SDL's own tree was read as a
starting point for which `HAVE_*` macros matter; the file is otherwise this
project's.

## hdl-util's HDMI transmitter (fpga/ae350_ddr3/hdmi)

- **Use:** the HDMI transmitter that replaces the DVI-only `dvi_tx.v`:
  `hdmi.sv`, `packet_picker.sv`, `packet_assembler.sv`,
  `audio_sample_packet.sv`, `audio_clock_regeneration_packet.sv`,
  `audio_info_frame.sv`, `auxiliary_video_information_info_frame.sv`,
  `source_product_description_info_frame.sv`, `tmds_channel.sv` and
  `serializer.sv`, with `hdmi_silent.sv`, the scalar-port wrapper that lets
  Yosys's classic front end keep the rest of the design on `read_verilog`.
- **Source:** hdl-util's <https://github.com/hdl-util/hdmi>, vendored into
  TinyNES at commit `7013393` (`fpga/hdmi/`) and copied from there without
  change on 2026-11-29; every file's SHA-256 matches TinyNES's copy.
- **Licence:** MIT, Copyright (c) 2019 Sameer Puri; the licence text is
  vendored beside the sources as `fpga/ae350_ddr3/hdmi/LICENSE-MIT`, and
  every file keeps its original header.
- **Obligation:** the MIT notice and permission text must travel with the
  source and with any binary that embeds it; `LICENSE-MIT` satisfies this
  and is not to be removed.

## `i2s_out.sv` (stereo I2S and the sample FIFO)

- **Use:** `fpga/ae350_ddr3/i2s_out.sv`, a stereo sample FIFO the CPU fills
  through registers, which also hands each frame to the HDMI transmitter.
- **Source:** TinyNES at commit `7013393` (`fpga/ae350_soc/i2s_out.sv`),
  copied, then changed once: its reset is synchronous here, where TinyNES's
  is asynchronous, because nextpnr times an asynchronous reset as a path
  through the register and failed the bus clock on it (TOOL-073; the file's
  header says so). Apart from that one sensitivity list and the header note,
  it is TinyNES's. TinyNES's bus
  clock is 75 MHz, the same as this image's, so its `MCLK_DIV = 6` gives the
  same 75 MHz / 1536 = 48,828.125 Hz frame rate here.
- **Licence:** GPL-3.0-only, the same author's project.

## Prior art consulted, not imported

- **MiSTer-VCMI** (`76e1e1c`, `sdl-driver/mister/SDL_mistervideo.c`) showed,
  for TinyVCMI, that the cheap shape is SDL's software renderer plus a
  window-framebuffer driver; the driver here is written against SDL's
  headers. The finding is recorded in `.ai/core-reference.md`.
