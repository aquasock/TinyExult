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

## 4 COMMIT Unreleased 2026-11-29T10:22:33-07:00

#### Coming From:

Unreleased 2bab380

#### Purpose:

Profile Exult on the A25 and raise its frame rate by rebuilding the FPGA image with an 8-bit indexed video mode, carrying the fabric fix for the DDR3 hand-over race in the same rebuild.

#### Outcome:

Exult now draws through a new 8-bit indexed video mode and the user reported it about three times faster with no flicker; the rebuilt image also fixes DDR3-006 in the fabric. The profiler on the old image (EXULT-003) showed Exult at a flat 4.0 fps in Trinsic with 70% of the A25 in scaling its 320x180 8-bit frame to 32-bit 1280x720 and copying it, the game's own code under 1% and soft-float negligible, and 19.5 MB of the 36.6 MB read from the card being Serpent Isle's though The Black Gate was played. With the user's approval the image was rebuilt: `ctrl_glue` now holds the memory test on `0x3C 0x50` and switches only once its reads have drained, proved by a new hand-over-in-a-read-pass case in `tools/sim_ddr3_ctrl.sh` whose `MUT_HAND` mutant, the old switch, fails on `ddr3_arb`'s own check; and the video unit gained a 320x180 8-bit mode scaled four times through a 256-entry palette, CTRL bit 1 and PAL at `0xe8010018`, ID `TVV2` (VIDEO-004), whose bench checks seven frames across both modes with a new `MUT_ROW8` mutant failing, every other bench and mutant of both scripts passing as before. A first eight-seed sweep was discarded because `tools/openflow_env.sh` fell back to the unpatched nextpnr and the DDR3 I/O check lacked its vendor reference, which lives in TinyVCMI's `build/` and was copied; the sweep `build/ae350/x2` with `NEXTPNR_HIMBAECHEL` set to the patched build closed every clock on seeds 1, 3, 4, 7 and 8, and seed 8 (`ctrl.bin` SHA-256 `c0e63ef96bf32973dfa2aea37c4c7376b6c15415f0229639702ce79d2beaaf62`, pclk 106.17 MHz, bus_clk 78.91) passed the I/O and clock checks and went on the card as `/root/cores/console138k/tinyexult.bin`, `tinyvcmi5.bin` kept. On the board under TinyTang `c448406-dirty.131fec9` it trained `error 0`, lanes `1111`, 422 trials, `d 1 b 2`, the new `firmware/apps/vid8_test` drew a frame in 1.6 ms, loaded the palette in 41 us and ran 20 s at 60 fps with LATE 0. Exult's patch now sends `Image_window::show`'s rectangle of the 8-bit buffer and the palette to the mode (`firmware/apps/exult/video8.cpp`, `firmware/exult/tinyexult_video.h`), falling back on an image without it, and Serpent Isle is configured only with `EXULT_SI=1`, so a run read 26.5 MB and a new game's load fell from about 60 s to 35 s; the menu's profile was 49% `SDL_Delay`. The user drove the intro and menu and loaded Trinsic; at Iolo's greeting, as in the old image's run, input stopped reaching Exult, which a capture of `/dev/video0` showed waiting in `Get_click` with the scene drawn while about 48 INPUT requests a second returned nothing; that is recorded in EXULT-003 as open. The `TV_VID_PAL` and 8-bit definitions were added to `firmware/include/tinyvcmi.h`, and the user's TinyNode relay script power-cycled the board twice. The lessons on nextpnr, the one-wire drop, draining a shared port and bench-plus-mutant regressions went to the tinytang-skills repository at `dd87836`. DDR3-006 was revised and VIDEO-004 and EXULT-003 added to `.ai/core-reference.md`. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing, 128 unique record IDs and every record in the fast index, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 4 of 100 entries.

#### Next Steps:

Find why input stops reaching Exult at Iolo's greeting: record in the runtime's per-window statistics TinyTang's `polls` count from the INPUT reply's size field and the number of non-empty reports, count frames in `tinyexult_show8` so the profiler reports fps again, reproduce to the greeting with the user moving the mouse and pressing keys while it is stuck, and fix the side the counts point to, TinyTang's desk task, the BLE devices after an idle load, or the AE350 side. In the same cycle stop `tinyexult_show8` copying and writing back the whole cache on every pass of Exult's click loop, which took 53% of the A25 there. Still owed: a `TANG_RACE=1` control and power-cycled repeats on `tinyexult.bin`, the start-up's 45 s of card reads, double-buffering the 8-bit page against tearing, and audio (GAP-006); the user decides whether to carry the `ctrl_glue` fix back to TinyVCMI.

#### Files Modified:

- firmware/apps/exult/Makefile
- firmware/apps/exult/main.cpp
- firmware/apps/exult/video8.cpp
- firmware/apps/vid8_test/Makefile
- firmware/apps/vid8_test/main.c
- firmware/exult/exult-1.12.1-ae350.patch
- firmware/exult/tinyexult_video.h
- firmware/include/tinyvcmi.h
- fpga/ae350_ddr3/ae350_sys.sv
- fpga/ae350_ddr3/exts_video.sv
- fpga/ae350_ddr3/tb_video.v
- fpga/ae350_ddr3/top.v
- fpga/ae350_ddr3/video_ddr3.v
- fpga/ddr3_ctrl/ctrl_glue.v
- fpga/ddr3_ctrl/tb_ctrl.v
- tools/ddr3_write.py
- tools/sim_ae350_ddr3.sh
- tools/sim_ddr3_ctrl.sh

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 5 COMMIT Unreleased 2026-11-29T11:15:39-07:00

#### Coming From:

Unreleased e3d43c3

#### Purpose:

Find why input stopped reaching Exult at Iolo's greeting and fix it, and correct the game's speed once frames had become cheap.

#### Outcome:

Exult now plays at Ultima VII's speed with the K06 working through both loads and the greeting, which the user confirmed; the two faults were the SDL port's tick unit and a Bluetooth leak in TinyTang. The runtime now records, per profiler window, TinyTang's count of desk polls from the INPUT reply's size field and the replies carrying input (`firmware/rt/card.c`, `firmware/rt/include/tv_card.h`, the profiler's `desk=` field), and `tinyexult_show8` counts its shows into the frame field; with them the stop read as the desk polling at 25 Hz while every reply was empty. Exult's window also now counts as palettized when the video's palette is its own (the patch's `imagewin.h` hunk), so a palette rotation no longer redraws the screen; one run with it passed the greeting and was first taken for the fix, until the stop recurred. Once frames were cheap the game ran about ten times too fast, because `firmware/sdl/SDL_systimer_tinyvcmi.c` returned microseconds where SDL and Exult's 108 uses expect milliseconds (TOOL-082); it now returns milliseconds and `SDL_Delay` waits on the cycle counter, SDL was rebuilt with `tools/build_sdl2.sh` and the user found speed and graphics right. To read TinyTang's state while the stop was live, an opt-in `INPUT_DEAD_EXIT_S` makes the program exit after that long with no input, returning the shell; `ble` then showed both LE connection objects 'disconnected ref 1 held by -', the K06 having dropped on supervision timeouts during Exult's card loads, and the reference count through the SDK placed one unreleased reference in TinyTang's `hid_by_conn()` for every whitelist reconnection, which TinyTang's entry 63 had not tested. With the user's approval TinyTang was fixed at `daf62b5` (its entry 85, BLE-025 revised): its unmodified tree first rebuilt byte for byte to the installed image, the fixed image passed its builds and 48 host tests, was flashed and reports `c448406-dirty.e4a6996`, and the K06 cycled off and on repeatedly left no object behind; under Exult it dropped during both loads and came back each time. A rebuild that dropped `INPUT_DEAD_EXIT_S` kept the diagnostic in the runtime's `card.c` because the options stamp covered only `main.cpp`, which ended that run after 45 s idle; the stamp now covers the runtime's objects too. EXULT-003 was revised and INPUT-003, which records that this board's input is a Rii K06 on TinyTang's combo slot rather than INPUT-001's Logitech pair, and TOOL-082 were added. The board is left in 2-wire mode at TinyTang's shell on `tinyexult.bin`. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing, 130 unique record IDs and every record in the fast index, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 5 of 100 entries.

#### Next Steps:

Saves live only in `/ram` and are lost when Exult exits or the board reloads, which cost the user a quicksave this cycle: write the savegame directory to the card, through a card write path the runtime does not yet have. Then audio (GAP-006). Smaller items wait: start-up's 45 s of card reads, `tinyexult_show8` copying on every show if speed is ever short, the `TANG_RACE=1` control and power-cycled repeats on `tinyexult.bin`, and the user's decision on carrying the tick and hand-over fixes back to TinyVCMI.

#### Files Modified:

- firmware/apps/exult/Makefile
- firmware/apps/exult/video8.cpp
- firmware/exult/exult-1.12.1-ae350.patch
- firmware/exult/tinyexult_video.h
- firmware/rt/card.c
- firmware/rt/include/tv_card.h
- firmware/rt/profile.c
- firmware/sdl/SDL_systimer_tinyvcmi.c

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 6 COMMIT Unreleased 2026-11-29T16:06:55-07:00

#### Coming From:

Unreleased 471b039

#### Purpose:

Find and stop the one-pixel colour faults on HDMI, show Exult at 640x360 so its dialogs fit, and keep its saves on the card, in one FPGA rebuild.

#### Outcome:

Exult now runs at 640x360 with every dialog whole and keeps its saves across a power cycle, and the operator found the picture, the frame rate and a save loaded after a power cycle all right; the colour faults were a hold race on the pixel clock that only some seeds show. The thin green line in `vid8_test`'s green and grey ramps and the streaks in Exult's intro grass were on `build/ae350/x2` seed 8, the card image of entry 4, on every one of four loads, and on none of seeds 7, 1 and 4 in alternating loads, by the operator's eye and by the new `tools/vid8_check.py`, which captures raw YUYV frames of `vid8_test` from `/dev/video0` and counts one-pixel faults per ramp, naming the lane, apart from four-pixel blocks, which a DDR3 fault would make. The serializer crossings measured by the new nextpnr hook `tools/hdmi_lane_delay.py`, on the four seeds re-run to bit-identical bitstreams, did not separate them; nextpnr's hold report did: the general-routed `pix_clk` reached seed 8's line-buffer RAM 0.77 ns after the flip-flop feeding its `DIA6`, the green channel's top bit, a -0.32 ns hold violation at the bit that flips where the faults showed (VIDEO-005). Every seed of every sweep has `pix_clk` hold violations, TinyVCMI's v0.2.0 image's on green and blue bits but none on red, so its open red speckle is not explained by this. Probes with `hdmi_pll` at `PLL_R[1]` and `PLL_R[2]` left `pix_clk` on general routing (TOOL-075), so `tools/ae350_ddr3_sweep.sh` now prints each seed's hold count and those into the video's block RAMs apart, and a chosen seed is accepted only after `vid8_check` passes. Seed 7 replaced seed 8 on the card meanwhile, and the operator found the grass clean. The video unit gained a 2x scale of the 8-bit mode, CTRL bit 2, 640x360 fetched 20 words a line with each byte one pixel pair, ID `TVV3` (VIDEO-004); the video bench checks nine frames with two at 2x and a new `MUT_ROW2` mutant fails, `tools/sim_ae350_ddr3.sh` and `tools/sim_ddr3_ctrl.sh` pass with every mutant failing, `vid8_test` builds at either scale (`VID8_SCALE`) and `vid8_check` takes the scale. Of the twelve seeds of `build/ae350/x3`, all passing the I/O and clock checks, only seed 11 closed `pclk` (101.27 MHz), with one video-RAM hold violation, on the same `DIA6` pin at -0.09 ns; `vid8_check` found no fault in 99 frames at each scale and the operator saw the bars clean, so seed 11 (`ctrl.bin` SHA-256 `f8b9958bb29d4b1c7ba75c6427bf6fed3a93857f1f112ec661f35cf4364d9850`) is the card's `tinyexult.bin`, with x2 seeds 7, 8, 1 and 4 kept beside it under their names. Exult's game area is now 640x360, which `firmware/apps/exult/video8.cpp` shows at 2x on `TVV3` and still at 4x on a `TVV2` image for 320x180. Saves go to the card through TinyTang's new `FILE WRITE` and `UNLINK` (its entry 86, `251cbb9`, PROT-012): the runtime's `tv_card_write()` sends 4 KiB chunks with their CRC-32s and resends a damaged one, and `tv_ram_persist()` reads a directory's files in from the card and writes each back when closed after writing, which `firmware/apps/exult/main.cpp` applies to `/ram/exult/blackgate` at `exult/saves/blackgate` (PROT-008). The new `firmware/apps/save_test` wrote 100 KiB in 1.67 s, read it back equal and deleted it, and Exult saved a 189,517-byte game, read it back in after a relay power cycle, and the operator loaded it from the load dialog; Journey Onward, which resumes gamedat rather than a save, is refused after a reload. EXULT-003, VIDEO-004 and TOOL-075 were revised and VIDEO-005 and PROT-008 added. The board is in 2-wire mode at TinyTang's shell under `daf62b5-dirty.affbf59`. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing, 132 unique record IDs and every record in the fast index, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 6 of 100 entries.

#### Next Steps:

Make Journey Onward resume after a power cycle by rebuilding Exult's gamedat from its newest save when the program starts, as the operator chose. Then audio (GAP-006). For the next FPGA rebuild: take the video's block-RAM write data and addresses from falling-edge registers so the pixel clock's skew cannot race them (VIDEO-005), and widen the sweep, since `pclk` closed on one seed in twelve. Still open: start-up's 45 s of card reads, the `TANG_RACE=1` control on a current image, double-buffering the 8-bit page, the operator's once-seen edge shimmer, and the user's decisions on carrying the tick, hand-over and hold findings back to TinyVCMI.

#### Files Modified:

- firmware/apps/exult/main.cpp
- firmware/apps/exult/video8.cpp
- firmware/apps/save_test/Makefile
- firmware/apps/save_test/main.c
- firmware/apps/vid8_test/Makefile
- firmware/apps/vid8_test/main.c
- firmware/exult/tinyexult_video.h
- firmware/include/tinyvcmi.h
- firmware/rt/card.c
- firmware/rt/files.h
- firmware/rt/include/tv_card.h
- firmware/rt/ramfs.c
- fpga/ae350_ddr3/ae350_sys.sv
- fpga/ae350_ddr3/exts_video.sv
- fpga/ae350_ddr3/tb_video.v
- fpga/ae350_ddr3/top.v
- fpga/ae350_ddr3/video_ddr3.v
- tools/ae350_ddr3_sweep.sh
- tools/ddr3_write.py
- tools/hdmi_lane_delay.py
- tools/sim_ae350_ddr3.sh
- tools/vid8_check.py

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 7 COMMIT Unreleased 2026-11-29T16:25:22-07:00

#### Coming From:

Unreleased f8b62c8

#### Purpose:

Make Exult's Journey Onward resume the newest save when the AE350 has been reloaded or power-cycled, the operator's option B.

#### Outcome:

Journey Onward now resumes the newest save after a reload and after a power cycle, which the operator confirmed both ways. Exult's gamedat lives only in `/ram`, so after entry 6 Journey Onward was refused once the program had been reloaded, though the saves survived. Exult picks a newest save by its real-world date, and the AE350 has no clock, every save here being dated 1 January 1970, so `firmware/rt/ramfs.c` now writes a directory's `.last`, holding the name of the file just written, to `/ram` and to the card after each file it keeps there (PROT-008); Exult lists only `exult*bg.sav` and never sees it. The Exult patch's new `gamewin.cc` and `gamewin.h` hunk adds `Game_window::tinyexult_restore_newest()`, which `init_gamedat(false)`, Journey Onward's path, calls when gamedat has no IDENTITY and `<SAVEGAME>/.last` exists: it restores the named save with Exult's own `restore_gamedat()` and Journey Onward carries on as if gamedat had been there. `firmware/apps/save_test` now expects `.last` as a third file naming the file written last, and passed on the board (102,400 and 10 bytes in 1,620 ms). The operator saved in Exult, which wrote the 189,529-byte `exult00bg.sav` and a 13-byte `.last`, each read back and verified; after the exit the K06's pointer and click, reaching TinyTang's shell, walked its history and re-ran `ae350run`, which reloaded Exult with an empty `/ram`, and Journey Onward printed 'Resuming the newest save, exult00bg.sav' and resumed; after a relay power cycle it did the same. The launcher's line now counts files read in, which `.last` makes more than saves; that wording was built and not run again. The board fell to 1-wire mode once during a bring-up with no program running, which entry 3 had seen only on a hung program; a relay power cycle recovered it. PROT-008 and EXULT-003 were revised. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing, 132 unique record IDs and every record in the fast index, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 7 of 100 entries.

#### Next Steps:

Audio is next (GAP-006): Exult's music and effects on HDMI through TinyPhosphor's I2S and HDMI audio path and MiSTer-Phosphor's fabric Vorbis decoder, starting with a survey of Exult's audio formats and of what the FPGA image must gain. Real save dates would need a clock, which TinyTang's DS3231 could provide through a new card service request. Entry 6's open items stand: the video RAMs' falling-edge writes and a wider sweep at the next FPGA rebuild, start-up's card reads, the `TANG_RACE=1` control, double-buffering, the once-seen edge shimmer, the unexplained drop to 1-wire mode, and the TinyVCMI carry-back decisions.

#### Files Modified:

- firmware/apps/exult/main.cpp
- firmware/apps/save_test/main.c
- firmware/exult/exult-1.12.1-ae350.patch
- firmware/rt/ramfs.c

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 8 COMMIT Unreleased 2026-11-29T20:06:40-07:00

#### Coming From:

Unreleased e4560d9

#### Purpose:

Give the AE350 a digital audio output on HDMI by vendoring TinyNES's HDMI transmitter and its I2S sample FIFO rather than writing either, and prove a tone is audible before touching Exult.

#### Outcome:

Sound now leaves the board on HDMI. The port had picture but no audio because `fpga/ae350_ddr3/dvi_tx.v` was a DVI-only encoder that sends no data islands, which its own header said and which every HDMI sink accepts; it is replaced by hdl-util's transmitter, copied unchanged from TinyNES at commit `7013393` along with its `LICENSE-MIT` (eleven sources, every SHA-256 matching) behind `hdmi_silent.sv`, the scalar-port wrapper that keeps the rest of the design on `read_verilog` because the transmitter's unpacked array ports need `read_slang`. `fpga/ae350_ddr3/i2s_out.sv` came across verbatim as well; TinyNES's bus clock is the same 75 MHz (`MDIV_SEL(15), ODIV0_SEL(10)`), so its `MCLK_DIV` 6 gives the same 75,000,000 / 1536 = 48,828.125 Hz here, and the audio crosses into the transmitter's pixel domain by the toggle and one-pixel-clock gated `clk_audio` that TinyNES found necessary, a free-running clock from the bus domain having carried nothing. The transmitter owns the raster, so `vid_pix` stopped counting its own and follows `cx`/`cy` with a lead of two pixels, which is what the bench could not check and the board did. The sweep took `build/ae350/x4`'s twelve seeds to twelve bitstreams with every seed closing timing: `pclk` reached 100.91 to 124.49 MHz on all twelve, where `x3` had closed it on seed 11 alone (101.27 MHz) and failed on the other eleven at 83.95 to 99.70 MHz, while `pix_clk` closed on all twelve in both sweeps, now at 98.91 to 110.45 MHz against `x3`'s 90.85 to 102.73 MHz. Two things went wrong and are worth carrying forward: `fpga/ae350_ddr3/top.v` is generated by `tools/ddr3_write.py`, and the sweep's staleness gate refused the first run with `stale: top.v` after the wiring had been hand-edited there, so the change was moved into the generator and regenerated; and seed 2, the only one of the twelve with no video-RAM hold violation and the pick on paper, failed DDR3 training on lane 3 with no passing taps and no write alignment on two consecutive loads, while the previous image trained clean immediately afterwards, so the hold count does not predict training and seed 9 (`ctrl.bin` `a84cb3dcd1af3ff8...`, five holds of which one is into a video block RAM) was deployed instead, training `1111` and handing over. On that image the colour bars were clean with no column shift, `vid8_test` ran 1200 frames with `LATE 0`, and Exult came up and ran; `firmware/apps/audio_test`, TinyNES's app retargeted to the `TV_AUDIO_*` registers, reported 48,827.965 Hz against 48,828.125 wanted, 488,289 frames with zero underruns and zero drops over ten seconds and 1,464,851 over thirty, and the operator heard the 1 kHz left and 2 kHz right tone and passed it. Separately, `tools/audio_pack_check.py` answered GAP-006 on the host: Exult's digital music is 76 stereo 22050 Hz Ogg Vorbis tracks and its four SFX packs are 22050 Hz 16-bit WAV in Flex archives, the GOG data carrying no music at all, and every track meets MiSTer-Phosphor's fabric decoder except its rate gate, so the fabric decoder stays unused and Exult will decode in software with the libvorbis it already links. The board was reset once with `/home/vash/Desktop/reboot_in 2_wire.py` after Exult held the UART, since a new ELF needs the console and Exult does not give it back. `AUDIO-001`, `AUDIO-002` and `VIDEO-006` were added to the reference and GAP-006 answered; `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing, 136 unique record IDs and every record in the fast index, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 8 of 100 entries.

#### Next Steps:

Write the SDL2 audio driver so Exult's own mixer feeds the FIFO, then turn audio on in `firmware/apps/exult/main.cpp` with digital music and an SFX pack, the packs already staged on the card under `root/media/vcmi/exult/data`; the 22050 Hz sources and the 48,828.125 Hz device are both resampled by Exult's mixer, so the open question is whether the A25 can decode Ogg and mix while holding frame rate, which `PROFILE_HZ` will show. The I2S pins are absent from `top.cst`, so a Pmod speaker would need constraints added. Entry 6 and 7's open items stand: the video RAMs' falling-edge writes (VIDEO-005), start-up's 45 s of card reads, the `TANG_RACE=1` control, double-buffering the 8-bit page, the once-seen edge shimmer, and the user's decisions on carrying the tick, hand-over, hold and audio findings back to TinyVCMI and TinyNES.

#### Files Modified:

- THIRD_PARTY.md
- firmware/apps/audio_test/Makefile
- firmware/apps/audio_test/main.c
- firmware/include/tinyvcmi.h
- fpga/ae350_ddr3/ae350_sys.sv
- fpga/ae350_ddr3/hdmi/LICENSE-MIT
- fpga/ae350_ddr3/hdmi/audio_clock_regeneration_packet.sv
- fpga/ae350_ddr3/hdmi/audio_info_frame.sv
- fpga/ae350_ddr3/hdmi/audio_sample_packet.sv
- fpga/ae350_ddr3/hdmi/auxiliary_video_information_info_frame.sv
- fpga/ae350_ddr3/hdmi/hdmi.sv
- fpga/ae350_ddr3/hdmi/hdmi_silent.sv
- fpga/ae350_ddr3/hdmi/packet_assembler.sv
- fpga/ae350_ddr3/hdmi/packet_picker.sv
- fpga/ae350_ddr3/hdmi/serializer.sv
- fpga/ae350_ddr3/hdmi/source_product_description_info_frame.sv
- fpga/ae350_ddr3/hdmi/tmds_channel.sv
- fpga/ae350_ddr3/i2s_out.sv
- fpga/ae350_ddr3/tb_video.v
- fpga/ae350_ddr3/top.v
- fpga/ae350_ddr3/video_ddr3.v
- tools/ae350_ddr3_sweep.sh
- tools/audio_pack_check.py
- tools/ddr3_write.py

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 9 COMMIT Unreleased 2026-11-29T20:37:51-07:00

#### Coming From:

Unreleased 03b18d3

#### Purpose:

Carry Exult's own mixer to the audio FIFO through SDL so the game makes sound, not just a test tone.

#### Outcome:

Exult plays its music and sound effects through HDMI. `firmware/sdl/SDL_tinyvcmciaudio.c` is a new SDL backend, registered in `SDL_audio.c` by `sdl2-tinyvcmi-audio-bootstrap.patch` the way the video driver is registered in `SDL_video.c`, and it sets `ProvidesOwnCallbackThread`: this SDL is built with `SDL_THREADS_DISABLED`, so `SDL_CreateThread` fails and a normal backend cannot open, and the driver instead runs SDL's callback loop on a pthread from the runtime's cooperative layer. It converts nothing itself, so SDL's own resampler takes 22050 Hz material to the unit's 48,828 Hz. Three faults stood between it and sound, each found on the board and each instructive. The bootstrap's `demand_only` flag was set, which makes SDL use a backend only when a program names it, so `SDL_Init(SDL_INIT_AUDIO)` answered `No available audio device`; `demand_only` is `SDL_FALSE` now. `OpenDevice` enabled the unit before the thread existed, so its real-time drain counted seven underruns in the ten seconds of startup before the first buffer was written, and a first build that polled the FIFO every 1000 us made no difference to that count, which is what ruled the poll interval out; the unit is enabled in `PlayDevice` with the first buffer already written. With both fixed the tone was clean -- `firmware/apps/sdl_audio_test` reported 478 callbacks in ten seconds at the negotiated 48,828 Hz with `UNDER=0` and `DROPS=0` -- but Exult was still silent, and the cause was that `SDL_Delay` in `firmware/sdl/SDL_systimer_tinyvcmi.c` spun on the cycle counter, so Exult's frame limiter (`exult.cc`'s `SDL_Delay(10 - ...)`) held the A25 and the audio thread was never scheduled at all, there being no preemption (AE350-005); `SDL_Delay` now calls `tv_thread_yield` weakly while it waits, so SDL still links into a program without the thread layer, and the driver's own pthread references are weak for the same reason, with `OpenDevice` failing cleanly rather than the link failing. Exult now reports `Audio opened using format: 48828 Hz 2 Channels`, `Digital music : /card/exult/data/music` and `OGG Vorbis Digital Music: Enabled`, and the operator heard the game's audio after loading a save. `firmware/apps/exult/main.cpp` enables audio at a 22050 Hz mixer rate with effects and Ogg digital music; the packs were already staged on the card by entry 8. `AUDIO-003` was added to the reference and `THIRD_PARTY.md` now lists the driver and the new patch. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing, 137 unique record IDs and every record in the fast index, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 9 of 100 entries.

#### Next Steps:

Measure what audio costs the A25 in play with `PROFILE_HZ=1`, since decoding Ogg and mixing now share the loop with drawing and the frame rate is the question: the mixer runs on its own thread only between the game loop's yields, so a long frame delay shows as `UNDER` growing in the audio unit's register, and `firmware/apps/sdl_audio_test` is the isolated control. The SFX pack is the Roland one (`sqsfxbg.flx`); the Sound Blaster packs are on the card too if it sounds wrong. Entry 6 to 8's open items stand: the video RAMs' falling-edge writes (VIDEO-005), start-up's 45 s of card reads, the `TANG_RACE=1` control, double-buffering the 8-bit page, the once-seen edge shimmer, the absent I2S pin constraints, and the user's decisions on carrying these findings back to TinyVCMI and TinyNES.

#### Files Modified:

- THIRD_PARTY.md
- firmware/apps/exult/main.cpp
- firmware/apps/sdl_audio_test/Makefile
- firmware/apps/sdl_audio_test/main.c
- firmware/sdl/SDL_config_tinyvcmi.h
- firmware/sdl/SDL_systimer_tinyvcmi.c
- firmware/sdl/SDL_tinyvcmciaudio.c
- firmware/sdl/sdl2-tinyvcmi-audio-bootstrap.patch
- tools/build_sdl2.sh

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 10 COMMIT Unreleased 2026-11-29T22:38:32-07:00

#### Coming From:

Unreleased f6f5868

#### Purpose:

Stop the clicks heard under Exult's speech, and find whether they were the audio FIFO running dry.

#### Outcome:

The clicks were the audio FIFO running dry, and the FIFO is now 8192 sample pairs instead of 2048. Nothing preempts the A25 (AE350-005), so the audio thread runs only when the main thread waits, and in this port that wait is the one `sched_yield` in the video driver's present: the FIFO is refilled exactly once per presented frame. A frame that outlasts the FIFO drains it before the next refill, and the intro's plasma-and-speech frames outlast 42 ms, which is why the clicks were worst while the Guardian spoke and why music alone played clean. `i2s_out` is now instantiated with `DEPTH_BITS 13` in `ae350_sys.sv`, 168 ms of audio for about 32 KiB of block RAM, chosen at the instantiation so `i2s_out.sv` stays TinyNES's file unchanged. Two things went wrong in reaching that, both worth carrying forward. The first test of the deeper bitstream clicked exactly as before, and the cause was a stale program: `TV_AUDIO_DEPTH` had been changed to 8192 but Exult had not been rebuilt, so its driver kept refilling to a 2048 ceiling and stayed at the old effective depth, which looks identical to a failed fix; the FIFO level made it visible, 1908 to 2036 under the stale program and 8057 median under the rebuilt one. The second was a wrong diagnosis on the way there: the unit's underrun register climbs into the tens of thousands and was read as starvation twice, but it is cleared by the flush that every `SDL_OpenAudioDevice` performs and Exult reopens its mixer several times a run, and its level is sampled after the refill. A click counter in the driver, counting steps between neighbouring samples larger than a quarter of full scale, settled it: zero such steps under the deeper FIFO and clean speech to the operator's ear; it and the underrun reporting were removed once the cause was known, leaving `SDL_tinyvcmciaudio.c` as entry 9 committed it. Speech had also been disabled in entry 9's configuration, so the Guardian's voice had never played at all; it is enabled now. The twelve seeds of `build/ae350/x6` all closed timing, `pclk` 101.6 to 125.9 MHz and `pix_clk` 97.2 to 117.5 MHz, but the deeper FIFO moved placement and no seed now has zero video block RAM hold violations, where x4 had one at zero: seed 12 has the fewest at one, seed 8 two, and seeds 9 and 11 three each. The operator saw one-pixel glitches on the deployed `build/ae350/x5` seed 9, which has three (VIDEO-005's race, as expected), so the picture is open and seed 12 is the candidate to load next. `AUDIO-001`'s depth figures were revised, `VIDEO-006` gained the x6 placement result, and `AUDIO-004` was added. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing, 137 unique record IDs and every record in the fast index, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 10 of 100 entries.

#### Next Steps:

Load `build/ae350/x6/s12/ctrl.bin` (SHA-256 `0cf2f698aa96deee0ab298391f96613bcfb9ab74853647305e41c0a917191536`) on the board: upload it to `/root/cores/console138k/tinyexult.bin`, `tools/tang_up.sh tinyexult.bin` and confirm DDR3 training reaches `lanes locked 1111` with error 0, since a seed that trains badly shows here and not in the sweep (x4's cleanest seed, seed 2, failed lane 3 entirely). Then accept the picture only if `tools/vid8_check.py` finds no one-pixel fault at both scales, the gate entry 6 set, and judge the audio by ear with Exult's speech; the firmware must be rebuilt if the FIFO depth changes again (`TV_AUDIO_DEPTH` must match `DEPTH_BITS`) or it silently refills to the old ceiling. The driver's temporary underrun and click diagnostics were removed, so if clicks return the first step is to reinstate that counter. Entry 6 to 9's open items stand: the video RAMs' falling-edge writes (VIDEO-005), which would remove the seed lottery rather than only choosing a better seed, start-up's 45 s of card reads, the `TANG_RACE=1` control, double-buffering the 8-bit page, the once-seen edge shimmer, the absent I2S pin constraints, the up-to-168 ms audio latency, and the user's decisions on carrying these findings back to TinyVCMI and TinyNES.

#### Files Modified:

- firmware/apps/exult/main.cpp
- firmware/include/tinyvcmi.h
- fpga/ae350_ddr3/ae350_sys.sv

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: FAIL

---

## 11 COMMIT Unreleased 2026-11-30T13:49:37-07:00

#### Coming From:

Unreleased 4c092c1

#### Purpose:

Load entry 10's candidate image, and when its picture failed, remove the video block RAMs' hold races in RTL, screen images by measurement rather than by seed choice, and deploy an image whose picture and sound both pass.

#### Outcome:

x8 seed 9 is the card's `tinyexult.bin` (`ctrl.bin` SHA-256 `b71dd583eb9402d6baeca0f9bba0aed6eab5cbdb745be94d40438ce486980806`), and the operator found Exult's picture and sound perfect on it, twice, after resuming a saved game each time. Entry 10's candidate, x6 seed 12, trained clean but corrupted three palette entries (VIDEO-007), which `tools/vid8_check.py` missed until it gained a palette test, a saved-capture mode and a check that fails the capture card's own "No Video" screen. With the user's approval `fpga/ae350_ddr3/video_ddr3.v` now launches every input of its three block RAMs from 112 instantiated `DFFN` on `pix_clk` (`vid_negff`), and the bench gained `VID_RAM_SKEW`, under which the fix passes and the old launch (`MUT_POSLAUNCH`) fails; `tools/sim_ae350_ddr3.sh` passed serially in 94m45s and, with its ten video cases now run in parallel, in 28m22s beside a sweep. Sweep x7 was the first fully timed sweep since entry 4: it showed that x4 to x6, deployed in entries 8 to 10, had run on the unpatched nextpnr, every clock improving at once and `mclk` reading 1242.24 MHz on two sweeps (TOOL-083), so both sweep scripts now refuse an unpatched nextpnr. It also showed two real faults. First, `bus_clk` failed on every seed at 51.64 to 65.66 MHz because `i2s_out.sv`, copied from TinyNES in entry 8, resets asynchronously, so its reset is now synchronous, the one change to that file, recorded in its header and `THIRD_PARTY.md` (TOOL-073, AUDIO-001). Second, the RAM races came from Yosys's read-first write delay, rising-edge registers it puts at the RAM pins after the `DFFN`, which `(* no_rw_check *)` on the three memories removes (VIDEO-007). In x8 to x10, 36 seeds, no seed had a video-RAM hold. x8 seed 8, loaded with one reported flop hold, `wptr[3]` to `wptr[4]` at -0.09 ns, showed the whole picture in 32-pixel blocks from the wrong place; a byte-identical rerun with `tools/ddr3_sta.py` as its hook put every `DFFN` to RAM route at 2.23 ns or less of the 6.73 ns half period, so the fault was the counter, not the launch (TOOL-084). No seed of the 36 both closed every clock and had zero holds, and the hold count predicted nothing on the board: seeds with 13 and 15 holds passed, while x9 seed 18, whose picture the operator found perfect, lost HDMI audio packets with `UNDER=0` (AUDIO-005). The new `tools/audio_check.py` records `audio_test`'s tone off the capture card and fails any dropout. The new `tools/board_gate.sh` runs the upload, training, `vid8_check` at both scales and `audio_check` in two minutes. Both checks were proved both ways on recordings the operator also judged. Of nine seeds screened through the gate, six passed every step and x8 seed 9, three holds, was deployed and passed it again from a fresh boot. One gate attempt failed because the operator had unplugged the board, and two more because the BL616 link misbehaved until the operator rebooted it. The user approved this interim acceptance rule, every clock closed and the gate passed, in place of zero reported holds. `/home/vash/tinyexult-gui.sh`, outside the repository, now opens any sweep seed's routed design in nextpnr's GUI with the patched chipdb. VIDEO-005, VIDEO-006, AUDIO-001 and TOOL-073 were revised, and VIDEO-007, AUDIO-005, TOOL-083 and TOOL-084 added. Five records of entries 8 to 10 (AUDIO-001 to AUDIO-004 and VIDEO-006) had been written after the records block's closing fence, outside any YAML, which those entries' audits did not catch; the fence now closes after the last record. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing, all 141 record IDs unique, inside a YAML block and in the fast index and the routing table, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 11 of 100 entries.

#### Next Steps:

Put the pixel clock on the global network, which would end the placement lottery that TOOL-084 describes. The fork's global router admits a PLL output only through a clock-plane wire such as `PLL_R[0]` CLKOUT0's `TRPLL0CLK0` (`himbaechel/uarch/gowin/globals.cc`), so the first step is to find in the chipdb and Apicula's database which PLL sites and outputs have one, and whether `hdmi_pll` can use one, or reach the spines through a `DQCE` or `DCS`. Before that next build, prototype reusing the last good placement for unchanged cells to shorten it, as the user asked. Until then, accept an image only when it closes every clock and passes `tools/board_gate.sh`, and then the operator's eye and ear in Exult. Exult's new-game intro, with the Guardian's speech, was not exercised on x8 seed 9 this cycle, since both of the operator's runs resumed a save. Entries 6 to 10's open items stand: start-up's card reads, the `TANG_RACE=1` control, double-buffering the 8-bit page, the absent I2S pin constraints, the up-to-168 ms audio latency, and the user's decisions on carrying these findings back to TinyVCMI and TinyNES, now including `i2s_out`'s asynchronous reset and the `no_rw_check` write delay.

#### Files Modified:

- THIRD_PARTY.md
- fpga/ae350_ddr3/i2s_out.sv
- fpga/ae350_ddr3/video_ddr3.v
- tools/ae350_ddr3_sweep.sh
- tools/audio_check.py
- tools/board_gate.sh
- tools/ddr3_ctrl_sweep.sh
- tools/sim_ae350_ddr3.sh
- tools/vid8_check.py

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 12 COMMIT Unreleased 2026-11-30T16:28:15-07:00

#### Coming From:

Unreleased 6b1c13a

#### Purpose:

Make a build start from an earlier build's placement, as the operator asked, so the sweep's ~28 minutes a seed stop gating every RTL iteration on nextpnr's placer.

#### Outcome:

A nextpnr build now starts from an earlier build's placement, cutting placement from 1,381 s to 13 s and a seed's place, route and pack from about 28 minutes to 5m01s, and the operator accepted it. nextpnr restores any cell carrying `NEXTPNR_BEL` from the json and its placers never move a bound cell (`common/kernel/basectx.cc`, `placer_heap.cc`), so `tools/reuse_place.py` copies bel names from a previous `ctrl-routed.json` onto a freshly synthesised netlist, leaving the `.cst`'s cells, the bel families the placer does not own and any name or type it cannot match; it refuses below 95 per cent coverage of the cells the placer owns. That alone was not enough: a cell is bound by name but a cluster is placed as a whole from its root, and a stale placement arrives with 746 clusters, mostly ALU carry chains and the CLKDIV pair, whose roots are bound while members created during packing are not, and those members then sit in neither the solve set nor the location map, which ended the run with `std::out_of_range` in `total_hpwl()`. `tools/nextpnr_reuse.patch` adds `normalise_clusters()`, which makes every cluster wholly bound, binding 12,289 members beside their roots, or wholly free, releasing 26, before the placer reads the design, and logs a marker both `tools/ae350_ddr3_sweep.sh` (its new `REUSE_FROM`) and `tools/reuse_place.py` require; `tools/nextpnr_reuse.sh` builds such a binary out of tree from the fork without touching it, and proves by hiding the chipdb that the result reads the patched one rather than carrying its own, the fault of TOOL-083; a rebuild from scratch reproduced all 116,027 bound cells of x11 seed 9 in 13.43 s. Copying the fork's committed tree alone is not enough and is how one build here failed: the fork carries uncommitted work of its own, the `NPNR_GOWIN_CLK_FIRST`/`CLK_LAST` global-router changes that decide whether `bus_clk` reaches the AE350 through GB10, and a `HEAD`-only build placed, asserted in `array2d.h` and died, so the script copies the working tree, records `git diff HEAD` beside the build as `source.diff` and applies the reuse patch only when it is not already there. Reuse reproduces a placement exactly: x8 seed 9's own placement came back with 116,017 of 116,027 cells on the identical bel and the ten that moved were released carry chains, and the patched binary through the normal flow, with no injection, put 116,027 of 116,027 on the identical bel and produced `ctrl.fs` `74be1023...` and `ctrl.bin` `b71dd583...980806`, byte-identical to the deployed image, so the patch is inert on the normal path. Sweep x11 reused x8 seed 9's placement: seed 9 took 6m33s beside two others and repeated `ae2990a6...95414f6c` exactly, all clocks closing with 1 hold, and `tools/board_gate.sh` passed its upload, training, `vid8_check` at both scales and `audio_check` with `UNDER=0 DROPS=0`, the operator finding the colour bars perfect. Two limits came with it. Routing still varies with the seed, so `pix_clk`, on general routing (TOOL-084), failed at 73.71 MHz on x11 seed 2 though it closed on seed 9; and x11 seed 1 failed placement outright, one tile in the HDMI region, `X159Y62`, having no room for the route-through LUTs packing inserts once 12,289 members were bound rigidly, which a seed retry costs six minutes to escape. Not tested is reuse onto a netlist whose RTL actually changed, which is the case the feature exists for. TOOL-085 was added. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing and all 142 record IDs unique, inside a YAML block and in the fast index and the routing table, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 12 of 100 entries.

#### Next Steps:

Reuse is ready for the next RTL change, and the first thing to try it on is the pixel clock's global route (TOOL-084), which is the finding that made this work worth doing: with a seed at 5m01s, a sweep can screen many placements. Two things are owed first. The binary carrying `tools/nextpnr_reuse.patch` is outside the repository at `/home/vash/tools/nextpnr-reuse`, built by `tools/nextpnr_reuse.sh`; until it is rebuilt from a checkout, no sweep can reuse, so it should be built once per session and its `NEXTPNR_HIMBAECHEL` exported. And `tools/board_gate.sh` has passed `ae2990a6...` but `/root/cores/console138k/tinyexult.bin` is still x8 seed 9, `b71dd583...`, whose image the operator has played; promoting the reuse image needs the operator's word, since it is a different routing of the same placement. The operator directed that future sweeps run eight seeds rather than twelve. Entries 6 to 11's open items stand: start-up's card reads, the `TANG_RACE=1` control, double-buffering the 8-bit page, the absent I2S pin constraints, the up-to-168 ms audio latency, Exult's new-game intro with the Guardian's speech never exercised on the current image, and the operator's decisions on carrying these findings back to TinyVCMI and TinyNES.

#### Files Modified:

- tools/ae350_ddr3_sweep.sh
- tools/nextpnr_reuse.patch
- tools/nextpnr_reuse.sh
- tools/reuse_place.py

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 13 COMMIT Unreleased 2026-11-30T16:40:43-07:00

#### Coming From:

Unreleased e8dca01

#### Purpose:

Move every TinyTang toolchain out of `/home/vash`, where the operator directed nothing TinyTang may build, into the synced `Tang-Build` checkout beside this repository.

#### Outcome:

The toolchains now live under `/run/media/vash/GIT/Tang-Build/toolchain` and the flow runs from there, verified end to end; `tools/openflow_env.sh` derives `TANG_TOOLS` from this repository's own location (`../Tang-Build/toolchain`) instead of naming a home directory, and exports it with `GOWINHOME` besides the `OSS_CAD_SUITE`, `NEXTPNR_HIMBAECHEL`, `APICULA_FORK` and `PYDEPS` overrides it already had, so a checkout moved anywhere still finds its tools. `Tang-Build/toolchain/` is gitignored and holds oss-cad-suite 2.6 GB, the Gowin IDE 2.6 GB, the xPack and arm-gnu cross toolchains, `pydeps`, the three nextpnr builds including the reuse one, and the loose vendor artefacts; `Tang-Build/build/`, already ignored, took the FPGA experiments (seventeen `clock-smoke-*`, `pnr-test`, `desktop-*`, `hdmi-capture`) rather than polluting `toolchain`. Every copy was checked by apparent byte size and file count, which caught a real fault: `rsync -a` without `-H` had duplicated the 102 hardlinked files of arm-gnu-toolchain, making the copy 66 MB larger than the source, so it was recopied with `-H` and the file lists compared identical. Nine scripts that named the Gowin IDE fallback in `/home/vash/tools` now take `GOWINHOME` and fall back to `$TANG_TOOLS/gowin-1.9.11.03`, failing with a message when neither resolves, and five more absolute paths became `$tang_tools` or `$OSS_CAD_SUITE` references; `grep` finds no `/home/vash` left anywhere in `tools/`. Proven working from the new location with the environment cleared: yosys 0.69+260, nextpnr 0.11.1-78-g16237b0f, apycula and msgspec importing, the Gowin `prim_sim.v` present, the patched chipdb `ec0b7e93` beside the arcs binary, and `tools/reuse_place.py` plus the relocated reuse nextpnr reproducing x11 seed 9's 116,027 cells with no difference. The old `/home/vash/tools` and `/home/vash/oss-cad-suite` were left in place deliberately: ten repositories under `/run/media/vash/GIT` name those paths (Tang-Build 32 files, TinyVCMI 14, Tang-Phosphor 14, TinyTang 6, Tang-PSX 3, TinyMaps 3, Tiny89 2, MiSTer-DCSS, TinyPhosphor and TinyExult), so deleting them breaks nine other projects until each is migrated in its own cycle, and the operator owns that decision. `qmk-keychron`, `qmk-py`, `k2he-ps3` and `k2he-restore` were left untouched as keyboard work rather than TinyTang's. The move put `/run/media/vash/GIT` at 98 per cent used. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing and all 142 record IDs unique, inside a YAML block and in the fast index and the routing table, and checked this entry's six sections, ordering, prose, Status values, numbering and the active log's 13 of 100 entries.

#### Next Steps:

Migrate the other nine repositories to `Tang-Build/toolchain` in their own cycles, Tang-Build first since its `TOOLCHAIN.md` is what documents the paths, and only then delete `/home/vash/tools` and `/home/vash/oss-cad-suite`, which is what actually frees the 10 GB and completes the operator's directive; the files under `/home/vash` at the project root also want moving, `tinyexult-gui.sh`, `tinynes-gui.sh` and the `Desktop/reboot_in` that entry 11 names. Two open risks: `/run/media/vash/GIT` stands at 98 per cent used with 20 GB free, so the next large build or sweep may fill it, and the reuse toolchain depends on the fork's uncommitted `globals.cc` and `gowin.cc` work, which `tools/nextpnr_reuse.sh` records as `source.diff` beside each build but which no commit protects. Entry 12's remainder stands: the first RTL change to try reuse on is the pixel clock's global route, `tinyexult.bin` on the card is still `b71dd583...` rather than the gate-passed `ae2990a6...`, and sweeps now run eight seeds. Entries 6 to 11's open items stand unchanged.

#### Files Modified:

- tools/ae350_ddr3_sweep.sh
- tools/build_ddr3_ctrl_variant.sh
- tools/ddr3_ctrl_sweep.sh
- tools/dqs_port_probe.py
- tools/fs_site_diff.py
- tools/nextpnr_arcs.sh
- tools/nextpnr_reuse.sh
- tools/openflow_env.sh
- tools/run_ddrdll_oracle.sh
- tools/sim_ddr3_mpr.sh
- tools/sim_ddr3_phy_bringup.sh
- tools/sim_ddr3_write.sh
- tools/vendor_memsync_trace.py
- tools/vendor_read_cal_trace.py
- tools/vendor_read_gate_trace.py

#### Status:

- Build: PASS
- Deployment: N/A
- User Test: N/A

---

## 14 COMMIT Unreleased 2026-11-30T17:05:47-07:00

#### Coming From:

Unreleased a79cba1

#### Purpose:

Repair every remaining reference to the toolchains that entry 13 moved and then deleted, which entry 13's inventory missed because it searched for `/home/vash` and not for `$(HOME)` or `~`.

#### Outcome:

After entry 13 deleted `/home/vash/tools` and `/home/vash/oss-cad-suite`, the first seed build failed at the boot ROM with `make: /home/vash/tools/xpack-riscv-none-elf-gcc-15.2.0-1/bin/riscv-none-elf-gcc: No such file or directory`, which exposed a class of reference the earlier sweep had not looked for: `firmware/boot/Makefile` and `firmware/rt/rt.mk` named the cross toolchain as `$(HOME)/tools/xpack-riscv-none-elf-gcc-15.2.0-1/bin`, and four Python tools resolved it through `os.path.expanduser("~/tools/...")`, one of them `tools/tang_ae350run.py`, which is how every program reaches the board. Both makefiles now take `TANG_TOOLS ?= $(abspath $(ROOT)/../Tang-Build/toolchain)` and `RISCV_BIN` from it, as Tiny89's did, and `tools/fcsr_hazard_scan.py`, `tools/profile_report.py` and `tools/tang_ae350run.py` take `RISCV_OBJDUMP`, `RISCV_NM` and `RISCV_OBJCOPY` from the environment and otherwise derive the shared path from their own location; the `Path` import each needed was added and missed once, which made `tang_ae350run.py` fail with `NameError` until it was, and the three were then run to confirm they load. `tools/build_sdl2.sh` and `tools/build_toolchain_threads.sh` resolve the same toolchain from `tang_tools`, the latter gaining the derivation it lacked because it does not source `openflow_env.sh`. Also found and fixed was a fault of the deletion itself rather than of the scripts: the nextpnr binaries carry `RUNPATH=/home/vash/oss-cad-suite/lib` baked in at link time and could no longer load `libpython3.11.so.1.0`, so all three were repointed with `patchelf --set-rpath` to the relocated suite, and a scan of every ELF under the toolchain found no other binary with a stale path. The whole flow was then proved from a stripped environment (`env -i`, no inherited variables): the reuse placement reproduced x11 seed 9's 116,027 cells with no difference, and a full sweep seed built and closed every clock, its `ctrl.bin` `ae2990a6...95414f6c` byte-identical to the gate-passed image. `tools/profile_report.py` was left resolving without `Path` because it uses `os.path.expanduser` nowhere it still needs. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, checked this entry's six sections and their canonical order, prose in Outcome and Next Steps, allowed Status values, and that the active log holds 14 of the 100 entries the ring buffer allows.

#### Next Steps:

Five further repositories are broken by the same deletion and are not yet repaired: TinyNES, TinyGBC, TinyGBA, TinySNES and TinyPhosphor, thirty-eight files between them, all defaulting to `$HOME/oss-cad-suite` or `$HOME/tools` with no override set, so their builds fail until each is migrated in its own cycle; the operator's decision is needed on whether to do that. `tinydesk-shell` and `tinytang-skills` mention `~/tools` only in examples and are not affected. Within this repository nothing else is outstanding: entry 12's remainder stands, with the pixel clock's global route the next RTL change, `tinyexult.bin` on the card still `b71dd583...` rather than the gate-passed `ae2990a6...`, and sweeps at eight seeds.

#### Files Modified:

- firmware/boot/Makefile
- firmware/rt/rt.mk
- tools/build_sdl2.sh
- tools/build_toolchain_threads.sh
- tools/fcsr_hazard_scan.py
- tools/profile_report.py
- tools/tang_ae350run.py

#### Status:

- Build: PASS
- Deployment: N/A
- User Test: N/A

---

## 15 COMMIT Unreleased 2026-11-30T17:50:04-07:00

#### Coming From:

Unreleased 6f09108

#### Purpose:

Play the reuse-placed image on the board and, if it passed, promote it to the card's default, which entry 12 left as the operator's decision.

#### Outcome:

The reuse-placed image is the card's `tinyexult.bin` and the operator found it perfect, closing the two items entries 11 and 12 left open: the new-game intro with the Guardian's speech had never been exercised on this image, and the gate-passed image had not been promoted. The board was cold-cycled over the relay (`Desktop/reboot_in 2_wire.py`, three steps acknowledged, console back), `build/ae350/x12` seed 9, `ctrl.bin` `ae2990a6...95414f6c`, was put to `/root/cores/console138k/tinyexult-reuse9.bin` and read back by SHA-256, `tools/tang_up.sh` trained it clean at `error 0`, lanes `1111`, 422 trials with write alignment `d 1 b 2` and rotations `[0,0,0,0]`, and `tools/tang_ae350run.py` resumed the newest save, `exult00bg.sav`. The operator listened to the whole intro — the Guardian's voice clear with no pops, the case the audio gate cannot cover because it proves only a steady tone — then resumed a game and played, reporting video and audio perfect. One operational fault was found and is worth carrying: the TinyTang console stops answering while a program holds the link, so the first attempt to write the card while Exult ran timed out on `tangput: ready for` with an empty buffer rather than failing visibly, and the promotion has to happen before a program is started, or after a board cycle. The promotion followed on a second cold cycle: the old image was preserved as `/root/cores/console138k/tinyexult_prev.bin`, `b71dd583...980806`, then `tinyexult.bin` was overwritten with the new one and read back verified, and `tools/tang_up.sh tinyexult.bin` trained the promoted default clean at `error 0`, lanes `1111`. VIDEO-007's index line and verification were revised to name the new card image, the old one's hash and where it is kept. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing and all 142 record IDs unique, checked this entry's six sections and their canonical order, prose in Outcome and Next Steps, allowed Status values, and that the active log holds 15 of the 100 entries the ring buffer allows.

#### Next Steps:

Reuse is now proven on the board through a full play session, so the next RTL change can use it: the pixel clock's global route (TOOL-084), which is what would end the placement lottery that TOOL-085 records reuse only partly sidesteps. Start with the chipdb and Apicula question of which PLL sites and outputs have a clock-plane wire, then prototype placement reuse of the last good seed to shorten the sweep, which entry 12's tools already support through `REUSE_FROM`. Entries 6 to 11's open items stand: start-up's card reads, the `TANG_RACE=1` control, double-buffering the 8-bit page, the absent I2S pin constraints, the up-to-168 ms audio latency, and the operator's decisions on carrying these findings back to TinyVCMI and TinyNES. Sweeps run eight seeds by the operator's direction.

#### Files Modified:

None.

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 16 COMMIT Unreleased 2026-11-30T18:57:34-07:00

#### Coming From:

Unreleased 1c8448d

#### Purpose:

Put the pixel clock on the global network to end the placement lottery TOOL-084 records, by fixing the device database as the operator chose.

#### Outcome:

The pixel clock is still on general routing: every route to a global clock was tried and each is blocked by a measured reason, so no image was built and the tree is as it was. The database route came first and found the defect precisely. A clock-plane wire exists at every PLL site and every site's CLKOUT0 reaches its own wire, but only two of the eight have pips onward: `X177Y27/TRPLL0CLK0` (cpu_pll, PLL_R[0]) and `X1Y27/TLPLL0CLK0` (ddr_pll, PLL_L[0]) each reach `X93Y54/SPINE8..13` through the central mux, while `X177Y81/TRPLL0CLK0` (hdmi_pll, PLL_R[3]) has none, which is the 1516 `Failed to route` lines behind TOOL-075. Apicula's `_gw5a_pll_clk_wires` names only slots 0 and 4, and its own fuzz note in `shapes/clocking_pll_bottom.py` says why the rest are absent: a non-bridge site's spine rows, driven by the vendor through a logic-to-clock gate, "the database dropped every such row". Recovering them is not a filter change, because the source rows are not in the vendor's clock-mux data for those tile types; it needs an oracle build per site through the Gowin IDE to read back what the vendor actually routes, which is the fuzz harness's work and is scoped for its own cycle rather than attempted here. The CLKDIV route the generator's own comment had already rejected was confirmed: TOOL-074 and the comment at `tools/ddr3_write.py` record that the fork lets a CLKDIV clock into the centre mux at one point only, and `pclk` holds it. A third route was tried and failed, and it is the useful new finding: the pixel clock was driven through a `BUFG`, since nextpnr's Gowin arch has 48 BUFG bels and `core.rx.clk` already routes through one. GW5A's Gowin cell library has no `BUFG` (only gw1n and gw2a do) and nextpnr's packer inserts one only for an IO-driven clock, skipping a clock source, so the RTL asks for one through a `(* blackbox *)` declaration. That built, and made the design worse rather than better: `pclk` lost its global routing entirely, only `bus_clk` and `mclk` still routing globally, and `pix_clk5` was left with 4552 unrouted arcs, the first of them to the TMDS serializer's `FCLK`, so nextpnr refused the seed. The global clock network is therefore scarce in a way that reuse and demotion do not relieve: routing blocks it further, not just reorders it, and `NPNR_GOWIN_CLK_LAST=core_clk,mclk` changed nothing. The generator change was reverted and `tools/ddr3_write.py --check` passes with a clean tree. TOOL-075 was revised with the plane-wire pip counts, the slot-0-and-4 limit, the dropped-row explanation and the BUFG result. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing and all 142 record IDs unique, checked this entry's six sections and their canonical order, prose in Outcome and Next Steps, allowed Status values, and that the active log holds 16 of the 100 entries the ring buffer allows.

#### Next Steps:

The pixel clock's global route needs the vendor's clock-mux rows for the six PLL sites that lack them, which is a toolchain cycle of its own: for each site, build an oracle design on the Gowin IDE with an output on that site clocking fabric, read back which spine and source the vendor routes, and add the row to Apicula's tables the way `_gw5a_pll_clk_wires` was extended for `PLL_L[0]` CLKOUT2 on 2026-10-31. That work is offline and does not touch this repository's RTL, and it benefits every Tiny project. Until then the standing practice holds: sweep eight seeds with `REUSE_FROM`, screen them through `tools/board_gate.sh`, and deploy one that passes, which costs about forty minutes per RTL change rather than a rebuild-and-pray. Entries 6 to 11's open items stand, with double-buffering closed by the operator's decision that the picture is perfect: start-up's card reads, the `TANG_RACE=1` control, the absent I2S pin constraints, the up-to-168 ms audio latency, and the operator's decisions on carrying these findings back to TinyVCMI and TinyNES.

#### Files Modified:

None.

#### Status:

- Build: N/A
- Deployment: N/A
- User Test: N/A

---

## 17 COMMIT Unreleased 2026-11-30T19:19:38-07:00

#### Coming From:

Unreleased 5e9fabd

#### Purpose:

Remove Exult's Video Options from the game menu, which the operator asked for after finding that none of it applies to this port and one of its settings breaks the picture.

#### Outcome:

Video Options is no longer offered, which the operator confirmed on the board, and the survey behind it found the menu was not merely useless but hazardous. The HDMI mode is fixed at 1280x720 by the fabric and the SDL driver refuses any other window size outright (`SDL_tinyvcmivideo.c`, `CreateWindowFramebuffer`); only one display mode exists; HighDPI is meaningless on bare metal; the scaler, fill quality, fill mode and AR correction all belong to the 32-bit scaling path that the 8-bit video mode bypasses (`firmware/apps/exult/video8.cpp`); and Game Area offers 320x200, which `tinyexult_show8` does not accept — it takes only 320x180 or 640x360 — so choosing it silently drops the port to the 32-bit path at the measured 4 fps of EXULT-003, with nothing on screen to explain why. The change is one `#ifndef TINYEXULT` around the button's construction in `gumps/Gamemenu_gump.cc`, matching the file's own existing idiom for entries a platform cannot use, and it lives in the patch rather than the checkout so `tools/build_exult.sh`'s reset to the pin keeps it; the patch was regenerated from the working tree with its header preserved and applies cleanly to a fresh `cacb4f5`, checked with `git apply --check` after resetting. The build then failed before it could be tested, for an unrelated reason worth recording: `tools/build_toolchain_threads.sh` configures the threaded GCC with `--with-as` and `--with-ld` naming paths under the old `/home/vash` xpack install, so after the toolchain moved to `Tang-Build/toolchain` GCC searched `PATH` for a bare `as`, found the host x86 assembler at `/usr/bin/as`, and reported `invalid -march= option: rv32imfdc_zicsr_zifencei`, blaming the architecture rather than the assembler. `COMPILER_PATH` did not help because GCC looks for exactly the name it was configured with; `-B` pointing at a directory holding bare `as` and `ld` symlinks does, and covers both assembly and linking, so `firmware/rt/rt.mk` now generates that shim under `build/` from `$(RISCV_BIN)` and adds `-B` to its arch flags — a per-build shim rather than a rebuild of GCC, which would have cost a long compile for the same result. The rebuilt `exult.elf`, SHA-256 `a7811065d363d357...`, has 4,062,497 bytes of text against the previous 4,075,413, consistent with removing a menu, and the operator ran it on the promoted image `ae2990a6...95414f6c` after a cold cycle and reported the result good. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing and all 142 record IDs unique, checked this entry's six sections and their canonical order, prose in Outcome and Next Steps, allowed Status values, and that the active log holds 17 of the 100 entries the ring buffer allows.

#### Next Steps:

The same treatment is wanted for the rest of the game menu, one menu per cycle: Audio Options is the next to survey, since it is the other menu whose controls may not all apply, while Game Display, Game Engine and Game Input carry settings the port does honour. The binutils shim in `firmware/rt/rt.mk` is a workaround, not a repair: `tools/build_toolchain_threads.sh` still configures GCC against a path that no longer exists, so a future rebuild of the threaded toolchain would bake in whatever `$xpack` it finds at that moment, and it should be configured against a stable path or rebuilt where the toolchain lives. Entries 6 to 11's open items stand: start-up's card reads, the `TANG_RACE=1` control, the absent I2S pin constraints, the up-to-168 ms audio latency, and the operator's decisions on carrying findings back to TinyVCMI and TinyNES; the pixel clock's database work is parked by the operator's decision.

#### Files Modified:

- firmware/exult/exult-1.12.1-ae350.patch
- firmware/rt/rt.mk

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 18 COMMIT Unreleased 2026-11-30T19:43:09-07:00

#### Coming From:

Unreleased 8d0a830

#### Purpose:

Trim Exult's Audio Options to what this port honours, after the operator found the menu worth keeping rather than removing.

#### Outcome:

Audio Options keeps every useful control and loses the ones that cannot work, which the operator confirmed by ear and eye on the board. Pinning the sample rate was the change that mattered, and doing it exposed a defect the entry caught in its own first attempt: the port's configuration set `sample_rate` to 22050, not the 44100 assumed when the menu was first trimmed, so the menu would have displayed 48000 while the game actually ran at 22050 until somebody pressed Apply — a menu misreporting the state it exists to report. `firmware/apps/exult/main.cpp` now writes `<sample_rate>48000</sample_rate>`, and the value was confirmed present in the built ELF by reading its strings rather than trusting the text size, which did not move because the two numbers are the same length. The rate is 48000 because the audio unit runs at 48,828.125 Hz fixed (AUDIO-001), so every value the menu used to offer was a resample ratio rather than a device rate; 11025 was the hazard, since it would have had SDL upsample 4.4 times through the same un-preempted core that draws the game (AUDIO-004), and 48000 is both nearest and cheapest. In `gumps/AudioOptions_gump.cc` the rate list is now the single entry "48000" and the index mapping in `load_settings` is rewritten to match it, since `save_settings` writes `sample_rates[sample_rate]` and the index and the value must agree; the midi driver row is not built and its label is not painted, though the driver index and its settings still run so the rest of the gump's state stays consistent. The `conversion` row needed nothing: `ENABLE_MIDISFX` is not defined for this port, so it was already compiled out. Everything else the gump offers — the volume mixer, music, SFX with its pack list, speech, looping, speaker type — is honoured and was left alone. Two process faults were made and corrected here and are worth carrying: the first build was wasted because the working tree was edited without regenerating the patch, and `tools/build_exult.sh` resets the checkout to the pin, so the edits vanished and the build came out byte-identical, which the unchanged text size revealed; and the second was the 22050/44100 rate above. The final `exult.elf`, SHA-256 `adbea9b4094553ae...`, has 4,060,779 bytes of text, and the operator ran it on the promoted image `ae2990a6...95414f6c` after a cold cycle and reported it perfect. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, validated the reference with every YAML block parsing and all 142 record IDs unique, checked this entry's six sections and their canonical order, prose in Outcome and Next Steps, allowed Status values, and that the active log holds 18 of the 100 entries the ring buffer allows.

#### Next Steps:

The game menu audit continues one menu per cycle: Game Display, Game Engine and Game Input remain, and all three carry settings the port honours, so they are worth a survey for individual rows rather than wholesale removal. The binutils shim in `firmware/rt/rt.mk` is still a workaround, and `tools/build_toolchain_threads.sh` still configures GCC against paths that no longer exist, so a future rebuild of the threaded toolchain would inherit the same fault. Entries 6 to 11's open items stand: start-up's card reads, the `TANG_RACE=1` control, the absent I2S pin constraints, the up-to-168 ms audio latency, and the operator's decisions on carrying findings back to TinyVCMI and TinyNES; the pixel clock's database work is parked by the operator's decision.

#### Files Modified:

- firmware/apps/exult/main.cpp
- firmware/exult/exult-1.12.1-ae350.patch

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---

## 19 VERSION v0.1.0 2026-11-30T20:45:04-07:00

#### Coming From:

Unreleased 122acc3

#### Purpose:

Release TinyExult 0.1.0, Exult playable on the AE350, at the operator's direction, on the terms TinyVCMI's v0.2.0 used because `.ai/core.md`'s Releasing section is still empty.

#### Outcome:

Version 0.1.0 is the first release, the operator's acceptance of entry 15 and the work after it: Exult v1.12.1 runs on the GW5AST-138's hard AE350 with the board's 1 GiB of DDR3 as main memory, draws The Black Gate and Serpent Isle at 640x360 through the fabric's 8-bit indexed video mode, plays music, sound effects and speech on HDMI, reads the game from the card through TinyTang, keeps its saves on the card and resumes the newest one after a reload or a power cycle, and starts from the Tang's own desktop with no launcher and no console. It is the first release under `.ai/core.md`'s Versioning rules, which name 0.1.0 as the first. The release is the annotated git tag `v0.1.0` on the commit carrying this entry, pushed to aquasock/TinyExult, and a GitHub release of the same name whose notes state what is proven, how it is run and its limits, and whose assets are `tinyexult-ae350-v0.1.0.fs` (build/ae350/x12 seed 9's `ctrl.fs`, SHA-256 `9236bf9e3e6d5e8722dedccd68e0fcd2b50d9976e0adef90243b9a676c42ebbf`, 38,274,872 bytes), the same image in TinyTang's packing as `tinyexult-ae350-v0.1.0.bin` (`ae2990a62111ddd4d0cba293ff841dd7e828e7c1b897d8d0c9e18f8d95414f6c`, 4,780,726 bytes, the card's `tinyexult.bin`), Exult's program as `tinyexult-play-v0.1.0.elf` (`4d08607d9d09a30668b50e5cb46e6cb42fcb4b5bf91d0606bf97168bdf058ac7`, 4,893,868 bytes, the card's `root/ae350/tinyexult-play.elf`), and their `SHA256SUMS`. The image is sweep x12 seed 9, placed from x8 seed 9 through `tools/reuse_place.py`, and it closes `pclk` at 108.11, `bus_clk` at 77.78, `pix_clk` at 78.30, `mclk` at 798.08 and `core.rx.clk` at 62.49 MHz with every clock passing and one hold violation; those are nextpnr's final, post-route figures, not the placement estimate an earlier point in the same log prints, which reads as several failures and would mislead anyone quoting it. The program is shipped, unlike VCMI's, because the desktop entry needs one on the card and because Exult links only what this repository builds: the runtime, SDL2 and the three Xiph libraries, whose sources are the pinned tarballs the build scripts fetch. The README's Current state section was wrong in the other direction — it still said **Not yet playable**, with EXULT-002's first-screen-clear failure, which entry 3 had already disproved — and is replaced by what the port does now plus a Release 0.1.0 section; its run instructions named TinyVCMI's `tinyvcmi5.bin` rather than this image. The operator's screenshot of Trinsic on the board is `docs/images/exult-trinsic-v0.1.0.png` (1280x720, SHA-256 `a4a1133272ef18828bb1008c367eb38564c3769ba66f617da5d3342c1953f454`), checked across four captured frames for a stable, untorn picture before it was accepted, and `THIRD_PARTY.md` records that it shows Ultima VII art from the operator's own copy, not covered by this repository's licence. Nothing was rebuilt or loaded for this release beyond what the operator was already playing. `.ai/core.md` was not changed. The core-syntax audit re-read `.ai/core.md` and `.ai/core-syntax.md`, inspected the complete `.ai/` diff, confirmed `.ai/core.md` unchanged and that no settled log entry was altered, checked this entry's six sections, the VERSION header's four fields, prose in Outcome and Next Steps, allowed Status values, and that the active log's 19 of 100 entries are numbered 1 to 19 with `19` the only VERSION.

#### Next Steps:

The pixel clock's global route remains the one finding that would remove a class of failure rather than work around it, and it is parked by the operator's decision: it needs the vendor's clock-mux rows for the six PLL sites that lack them, read one at a time from Gowin IDE oracle builds and added to Apicula's tables. Entry 18's trim of the game menus continues with Game Display, Game Engine and Game Input. Entries 6 to 11's open items stand: start-up's card reads, the `TANG_RACE=1` control, the absent I2S pin constraints, the up-to-168 ms audio latency, and the operator's decisions on carrying findings back to TinyVCMI and TinyNES. Two smaller ones: `tools/tang_up.sh` and TinyTang's `tang_ae350_ddr3_up()` now perform the same DDR3 bring-up in two places and should share one, and the operator may fill `.ai/core.md`'s Releasing section from what v0.1.0 did.

#### Files Modified:

- README.md
- THIRD_PARTY.md

#### Status:

- Build: PASS
- Deployment: PASS
- User Test: PASS

---
