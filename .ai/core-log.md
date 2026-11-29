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
