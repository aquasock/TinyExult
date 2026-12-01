# TinyExult

TinyExult ports [Exult](https://exult.info/), the open-source engine for
Ultima VII, to the Sipeed Tang Console 138K as part of the TinyTang ecosystem.
The game runs on the GW5AST-138's hard AE350 RISC-V subsystem, with the board's
1 GiB of DDR3 as its main memory, draws on HDMI, reads the game from the SD
card through [TinyTang](https://github.com/aquasock/TinyTang) and is played
with a Bluetooth mouse and keyboard.

Every bitstream is built by Yosys, nextpnr-himbaechel and Apicula; vendor
output may be used as a measurement oracle, but it is not part of the
deliverable.

## Where it comes from

TinyExult starts from [TinyVCMI](https://github.com/aquasock/TinyVCMI) v0.2.0,
which ran VCMI on the same hardware: the open-flow DDR3-800 controller, the
AE350 system and boot ROM, the threaded toolchain and runtime, the SDL2 port
with keyboard and mouse input, and the 5 Mbaud link to TinyTang all come from
there unchanged (`THIRD_PARTY.md`, `.ai/core-reference.md` PROV-002). The
platform's names on the wire (the boot ROM's `TinyVCMI LOAD`, `ae350run`'s
`TinyVCMI FILE` requests, the card's `root/media/vcmi`) are TinyVCMI's still.

Exult suits the A25 better than VCMI did: it draws the game into an 8-bit
paletted buffer at a low resolution and scales it up, where VCMI drew a
32-bit 1280x720 screen in software, and its game loop is single-threaded.

## Current state

- **Playable.** Exult v1.12.1 runs on the A25 with the board's 1 GiB of DDR3
  as main memory: The Black Gate and Serpent Isle, both with their add-ons,
  drawn at 640x360 through the 8-bit indexed video mode (the fabric scales
  and colours it), with music, sound effects and speech on HDMI, read from
  the card and played with a Bluetooth mouse and keyboard. Saves are written
  to the card, and Journey Onward resumes the newest one after a reload or a
  power cycle.
- Exult's own Video Options menu is not offered, and its audio menu is
  trimmed to what this port honours; see `firmware/exult/` and the log.
- The GOG releases of The Black Gate with Forge of Virtue and Serpent Isle
  with The Silver Seed are the game data, on the card under
  `root/media/vcmi/exult`; Exult finds both games and both add-ons.
- On the Tang's desktop it has its own entry, TinyExult, which boots straight
  into the game: no launcher and no console. This needs TinyTang `ffb2468` or
  later, whose app brings up the DDR3 itself.
- `.ai/core-log.md` carries the live state and the next steps.

## Release 0.1.0

The first release: Exult playable on the AE350. The assets are the AE350
image that ran it, in both packings, and the program as the card's
`root/ae350/tinyexult-play.elf`, all with `SHA256SUMS`:

| File | What it is |
|---|---|
| `tinyexult-ae350-v0.1.0.fs` | The image (`pclk` 108.11, `bus_clk` 77.78, `pix_clk` 78.30, `mclk` 798.08, `core.rx.clk` 62.49 MHz, every clock passing) |
| `tinyexult-ae350-v0.1.0.bin` | The same image in TinyTang's packing, for the card's `cores/console138k` |
| `tinyexult-play-v0.1.0.elf` | Exult's program, `objcopy --strip-debug` of `exult.elf`, for the card's `ae350` |
| `SHA256SUMS` | Their digests |

The image is sweep `x12` seed 9, placed from seed 9 of sweep `x8` through
`tools/reuse_place.py`. It ships with the program because the TinyTang
desktop entry needs one on the card, and because Exult links nothing this
repository does not build. **No Ultima VII game data is distributed**; use
your own copy, laid out as `.ai/core-reference.md` PROT-005 describes.

## Building and running

- `tools/build_toolchain_threads.sh` builds the threaded GCC,
  `tools/build_sdl2.sh` SDL2, `tools/build_exult_deps.sh` zlib, libogg and
  libvorbis, and `tools/build_exult.sh` fetches Exult v1.12.1, applies the
  patch, builds Exult's own data files with its host tool and then the
  program, `build/firmware/apps/exult/exult.elf`.
- The card holds `exult/data` (Exult's `exult.flx`, `exult_bg.flx`,
  `exult_si.flx`, from `build/exult-data/data`), `exult/blackgate/static`
  and `exult/serpentisle/static` (each game's `STATIC` directory) under
  `root/media/vcmi`; `tools/tang_put_tree.py` copies a tree and reads every
  file back.
- On the board, in 2-wire mode under TinyTang `c448406` or later:
  `tools/tang_up.sh tinyexult.bin` loads the AE350 image, checks the DDR3
  training, hands the DDR3 to the A25 and moves the link to 5 Mbaud; then
  `tools/tang_ae350run.py build/firmware/apps/exult/exult.elf` runs Exult.
  Any loaded image works, `tools/tang_up.sh` defaulting to `tinyvcmi5.bin`.
  `make -C firmware/apps/exult EXULT_ARGS=--bg` starts The Black Gate
  directly, and `PROFILE_HZ=1000` turns the sampling profiler on.
- `tests/host/run.sh` runs the runtime's host tests. The FPGA image's build
  (`tools/ae350_ddr3_sweep.sh`) and simulation gates
  (`tools/sim_ae350_ddr3.sh`, `tools/sim_ddr3_ctrl.sh`,
  `tools/sim_ddr3_lockstep.sh`) are TinyVCMI's; `docs/ddr3-open-flow.md`
  documents the DDR3 milestone.

## License

TinyExult is free software under the GNU General Public License, version 3
only (GPL-3.0-only); see `LICENSE`. Exult is GPL-2.0-or-later, which permits
its use in a GPL-3.0 work. Third-party components are listed in
`THIRD_PARTY.md`. No Ultima VII game data is in this repository.
