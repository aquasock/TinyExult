## 1 COMMIT Unreleased 2026-11-28T23:46:00-07:00

#### Coming From:

None.

#### Purpose:

Open TinyExult's repository, project log and reference library at the user's direction, carrying over what TinyVCMI established so that the Exult port starts from TinyVCMI v0.2.0's proven base.

#### Outcome:

TinyExult ports Exult, the Ultima VII engine, to the Tang Console 138K as part of the TinyTang ecosystem, on the base TinyVCMI proved at v0.2.0 (TinyVCMI commit 3525a24): the open-flow DDR3-800 controller as the AE350's 1 GiB main memory, the AE350 system and boot ROM, the threaded GCC 15.2 toolchain and runtime with card files, `/ram`, cooperative threads, the profiler and paced link output, SDL2 2.32.10 with the `tinyvcmi` video driver and keyboard and mouse input through TinyTang's `FILE INPUT`, HDMI at 1280x720, and the 5 Mbaud link under TinyTang `c448406`. The user chose Exult because its 8-bit paletted rendering at a low game resolution may avoid TinyVCMI's open cost, the A25 drawing a 32-bit 1280x720 screen in software, and agreed the direction: the game on HDMI silent first, then an 8-bit indexed frame buffer with a palette and integer scaler in the fabric, then audio through TinyPhosphor's I2S and HDMI output with MiSTer-Phosphor's fabric Vorbis decoder ported for music and sound effects decoded once into the DDR3. This first commit is the repository itself: the user wrote `.ai/core.md`, `.ai/core-syntax.md` and `.ai/core-bootstrap.md`, which are committed unchanged; this log was opened; and `.ai/core-reference.md` was created from TinyVCMI's at 3525a24 with its 122 records and four gaps unchanged, a note in its header on how imported records are read here, the VCMI topic renamed as the sibling port's, a new EXULT topic with EXULT-001, PROV-002 recording the import, GAP-005 and GAP-006 for Exult's runtime needs and its music formats, and a new source priority. EXULT-001, read from upstream through the GitHub API, pins v1.12.1 (commit `cacb4f58`, 2026-01-08), GPL-2.0-or-later, the last release on SDL2 (2.0.16 or later) with C++17 and Ogg/Vorbis required, master having moved to SDL3. No engineering file exists yet; nothing was built or loaded, and the board is in 2-wire mode still running TinyVCMI's game. `.ai/core.md` was not changed. The core-syntax audit read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` contents, confirmed `.ai/core.md` as the user wrote it, validated the reference with every YAML block parsing, 123 unique record IDs and every record in the fast index, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 1 of 100 entries.

#### Next Steps:

Propose the first engineering cycle to the user: survey Exult v1.12.1's source for what it needs of the AE350 runtime and at what resolution it draws (GAP-005), then bring TinyVCMI's base into this repository with each file's provenance recorded, build libogg and libvorbis and Exult for the AE350 with music off, put the user's Ultima VII data on the card, and run it to its title screen on HDMI with the keyboard and mouse. The user needs to say where the Ultima VII data is. After that come the fabric frame buffer and scaler, and then audio (GAP-006).

#### Files Modified:

None.

#### Status:

- Build: N/A
- Deployment: N/A
- User Test: N/A

---

## 2 COMMIT Unreleased 2026-11-29T01:20:00-07:00

#### Coming From:

Unreleased c59b359

#### Purpose:

Bring TinyVCMI v0.2.0's base into this repository, build Exult v1.12.1 for the AE350, put the user's GOG Ultima VII on the card and run Exult to its title screen, stopped for an agent handoff by the user with the run still failing.

#### Outcome:

Exult builds and starts on the A25 but does not yet reach a picture. TinyVCMI's tree at `3525a24` was imported by `git archive`, without `.ai/`, its VCMI port, plan and screenshot, and later without the SDL2_ttf, SDL2_image and SDL2_mixer builds, FreeType, the codepage generator and the tests that served VCMI only; `README.md` and `THIRD_PARTY.md` were rewritten for TinyExult, `tools/tang_vcmi_up.sh` became `tools/tang_up.sh` and now retries while the DDR3 training reports itself busy, since the probe's banner wait made it ask before training's ten seconds were up. TinyVCMI's installed threaded toolchain was copied into `build/toolchain` rather than rebuilt, and SDL2, `sdl_test`, `card_test` and `transport_probe` rebuilt from the imported scripts. `tools/build_exult_deps.sh` builds zlib 1.3.1, libogg 1.3.6 and libvorbis 1.3.7, Xiph's tarballs pinned to the digests Xiph publishes; `tools/build_exult.sh` clones Exult at `v1.12.1`, checks commit `cacb4f58`, applies `firmware/exult/exult-1.12.1-ae350.patch`, builds Exult's own `exult.flx`, `exult_bg.flx` and `exult_si.flx` and their index headers with its host `expack` (`tools/build_exult_data.sh`) and then `firmware/apps/exult`, whose sources `tools/exult_sources.py` reads from Exult's `Makefile.am` files and whose `main.cpp` writes Exult's configuration to `/ram` and runs Exult's main on a 16 MiB thread; reproduced from a clean clone, `exult.elf` has 4,075,413 bytes of text (SHA-256 `e180b02093dbb9c277a589ffb16914c2edc9de69988626ece9085f4877ecc09a`). The runtime gained `firmware/rt/glob.c`, since newlib declares `glob` and implements none (TOOL-081), with `tests/host/glob_test.c` passing under AddressSanitizer and UBSan and three planted faults each failing it, `rt.mk` compiles `.cc` library sources as C++, and SDL's dummy `SDL_OpenURL` backend joins the SDL build. The GOG installers were unpacked with `innoextract` into `build/gog`, and the card's `root/media/vcmi/exult` now holds Exult's data and both games' `STATIC` directories, 411 files and 53,657,879 bytes, all read back equal (tree SHA-256 `f00ec97a662bd268422736a647b05d8d573249c745a12f3e04a1377ced8692c0`). On the board, in 2-wire mode under TinyTang `c448406-dirty.131fec9` on TinyVCMI v0.2.0's image (`tinyvcmi5.bin`) at 5 Mbaud, every bring-up training `error 0`, lanes `1111`, 422 trials, `d 1 b 2`, Exult printed its version, found The Black Gate as `FORGE` and Serpent Isle as `SILVER SEED`, brought up SDL video and checked its rendering support, and then died during its first `SDL_RenderPresent` after creating its window and renderer, setting the window's size and clearing it. In each of eight runs its memory in the DDR3 had been overwritten with the clear's colour, `0xff000000`, at a different victim each time, and the runtime's own trap handler, itself in the DDR3, looped on its code until `TRAP_ROM=1` sent traps to the boot ROM's handler; a heap walker at every allocation (`HEAPCHECK=1`) found the chunk chain intact, fullscreen off made no difference, and Exult's `Image_window` was seen to leave two members uninitialised, harmlessly. `firmware/apps/resize_test`, the same SDL sequence with a canary, turned the HDMI picture its colour, as the user saw, then stopped with the fabric's STALL report while reading the page back with the raster on, and on its next run stopped with a STALL report on the program's first access to `0x40000000`. EXULT-002 records all of this and holds TinyVCMI's open DDR3 read fault (its entry 31) as the leading but unproven explanation; EXULT-002 and TOOL-081 were added to `.ai/core-reference.md`. The Tang was power-cycled about ten times by the relay script in the last hour and is left in 2-wire mode with the A25 stalled in `resize_test`. The user did not test this cycle. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the new records with every YAML block parsing, 125 unique record IDs and every record in the fast index, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 2 of 100 entries.

#### Next Steps:

Establish whether the board's DDR3 path is healthy before changing any software: after the board has been fully off for a while, bring it up with `tools/tang_up.sh` and run TinyVCMI's known-good `sdl_test` and `card_test` and the DDR3 memory test; if they hang or STALL, the fault is TinyVCMI's entry 31 read fault and has to be found in the fabric (`ddr3_arb`'s read tags and `ahb_ddr3_pclk`), and if they pass, run `firmware/apps/resize_test` until it reports, then Exult again with `TRAP_ROM=1`. Once Exult reaches its menu, have the user drive it, then the fabric's 8-bit indexed frame buffer with a palette and integer scaler, then audio (GAP-006). Smaller items wait: the card layout and wire names are still TinyVCMI's, the `HEAPCHECK` walker is a diagnostic only, and saves live only in `/ram`.

#### Files Modified:

- .gitignore
- LICENSE
- README.md
- THIRD_PARTY.md
- docs/
- fpga/
- tests/
- firmware/boot/
- firmware/common/
- firmware/include/
- firmware/sdl/
- firmware/apps/
- firmware/apps/exult/Makefile
- firmware/apps/exult/main.cpp
- firmware/apps/exult/heapcheck.c
- firmware/apps/resize_test/Makefile
- firmware/apps/resize_test/main.c
- firmware/exult/config.h
- firmware/exult/exult-1.12.1-ae350.patch
- firmware/rt/
- firmware/rt/glob.c
- firmware/rt/rt.mk
- tests/host/glob_test.c
- tests/host/run.sh
- tools/
- tools/build_exult.sh
- tools/build_exult_data.sh
- tools/build_exult_deps.sh
- tools/build_sdl2.sh
- tools/exult_sources.py
- tools/tang_up.sh

#### Status:

- Build: PASS
- Deployment: FAIL
- User Test: NOT RUN

---

## 3 COMMIT Unreleased 2026-11-29T07:59:24-07:00

#### Coming From:

Unreleased 04dce10

#### Purpose:

Establish whether the board's DDR3 path was healthy, find what killed Exult at its first present, and run Exult to its menu and into a game with the user driving it.

#### Outcome:

Exult v1.12.1 now runs on the A25 into a new Black Gate game, which the user drove from the intro and menu to the opening scene in Trinsic with Iolo's greeting drawn correctly on HDMI, slowly; the cause of entry 2's failure was a race in the DDR3 hand-over, not Exult or SDL. After a cold power-up in 2-wire mode under TinyTang `c448406-dirty.131fec9` on `tinyvcmi5.bin` at 5 Mbaud, with every bring-up training `error 0`, lanes `1111`, 422 trials, `d 1 b 2` and the controller's own memory test clean, `ddr3_test` (built from the imported source) passed its full 1022 MiB twice from the A25, but this repository's `sdl_test` stopped at its first present with the A25 sending `0x0d` without end, a reload stalled on the boot ROM's first DDR3 read, two more loads passed `ddr3_test`, and TinyVCMI's own `sdl_test` build stopped at the same point, printing a truncated trap report until the board fell to 1-wire mode, which the user says it sometimes does on a hang; the user saw a black screen with distorted pixels at the left. Decoding the STALL report's `ST` word, `ddr3_arb`'s state, showed a word returned to the CPU with no CPU read open and the read-tag FIFO's read pointer 17 and 5 entries ahead of its write pointer with the video off, and the code explains it: `ctrl_glue`'s hand-over command `0x3C 0x50` switches the controller to the AE350 at once while `ddr3_bist` is still running, which `tools/tang_up.sh` did after its 30 s soak, so reads the test had in flight return as the CPU's and the tags stay out of step for good, harmless until the video reads too, when the A25's cache fills receive frame-buffer words and the video the CPU's. This is recorded as DDR3-006 and is the likeliest cause of TinyVCMI's entry 31 as well. With the user's approval the fix for now is in the tools: `tools/ddr3_write_probe.py handover` stops the test (`0x3C 0x20`) and reads the status before sending `0x50`, `--race` keeps the old order as a control, and `tools/tang_up.sh` passes it under `TANG_RACE=1` and prints how it handed over. On the first load so made both `sdl_test` builds exited 0, `resize_test` reported OK with its canary untouched, and Exult reached its menu, but a new game exited 2 failing to write `gamedat/npc.dat`, because Exult's `U7mkdir` makes only the last directory of its savegame and gamedat paths and nothing made `/ram/exult`; `firmware/apps/exult/main.cpp` now makes `/ram/exult` and both games' directories before Exult starts. The next run on that load stopped after `VideoInit` when the board's console dropped, cause not read, and the user rebooted the board; on a fresh load the user started a new game, which created gamedat, loaded `exult_bg.flx` and reached Trinsic about seven minutes after the program was loaded, intro and menu included (`exult.elf` built with `TRAP_ROM=1`, 4,075,597 bytes of text, SHA-256 `7fad62e1a88c36ed104940d67f1c745d7920943d6e7aa20753a958d81d9d25f8`); the board is left running it. The power-cycle relay script was found to be the user's `reboot_in 2_wire.py`, which brought the board back from 1-wire mode once. EXULT-002 was revised in place and DDR3-006 added to `.ai/core-reference.md`. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing, 126 unique record IDs and every record in the fast index, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 3 of 100 entries.

#### Next Steps:

Measure before optimising: run Exult with the runtime's sampling profiler (`PROFILE_HZ=1000`) through the start of a new game and in play, and split the time between card reads, the A25's software scaling and copy to the DDR3, and the game itself; then bring over TinyVCMI's card cache (TOOL-080) or its equivalent for the game's data, and design the fabric's 8-bit indexed frame buffer with a palette and integer scaler, followed by audio (GAP-006). Still owed from this cycle's plan, best done in the same session as the profiling: several bring-ups power-cycled with `reboot_in 2_wire.py` running both `sdl_test` builds, `resize_test` and Exult with the stopped hand-over, and a `TANG_RACE=1` control showing the failure return. The fabric fix for DDR3-006, `0x50` stopping the test and switching only once its reads have drained, with a simulation regression, waits by the user's decision for the next FPGA rebuild, and the user decides whether to carry it back to TinyVCMI. Smaller items wait: saves live only in `/ram`, the card layout and wire names are still TinyVCMI's, and the `HEAPCHECK` walker is a diagnostic only.

#### Files Modified:

- firmware/apps/exult/main.cpp
- tools/ddr3_write_probe.py
- tools/tang_up.sh

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---
