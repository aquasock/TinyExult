/* SPDX-License-Identifier: GPL-3.0-only
 *
 * The video unit's 8-bit indexed mode (TVV2, fpga/ae350_ddr3/video_ddr3.v)
 * on HDMI: a 320x180 frame of palette indexes at TV_VIDEO_BASE + 8 MiB,
 * scaled four times to 1280x720.
 *
 * Built with VID8_SCALE=2 it shows the same screen as 640x360 at 2x (TVV3),
 * each feature twice as many pixels wide, so the picture on HDMI and what
 * tools/vid8_check.py measures are the same either way.
 *
 * It checks the ID, times writing a whole 8-bit frame and loading the whole
 * palette, then draws a test screen: eight colour bars over the top half,
 * through palette entries 0 to 7, red, green, blue and grey ramps of 60
 * entries each under them (entries 9 to 248), and a one-pixel border of
 * entry 8 (white) on the frame's edge, which shows four pixels wide.  The picture is the same as video_test's in shape, so the
 * two compare by eye.  For RUN_S seconds it then rotates the ramps' entries
 * every frame, as Exult cycles water and fire, and once a second prints the
 * frames shown and LATE.  It exits 0 if LATE did not move.
 */
#include <stdint.h>
#include <stdio.h>

#include "tinyvcmi.h"

#ifndef VID8_SCALE
#define VID8_SCALE 4
#endif
#if VID8_SCALE == 2
#define W      TV_VID8X2_WIDTH
#define H      TV_VID8X2_HEIGHT
#define CTRL_SCALE TV_VID_CTRL_SCALE2
#else
#define W      TV_VID8_WIDTH
#define H      TV_VID8_HEIGHT
#define CTRL_SCALE 0u
#endif
#define RUN_S  20u

static uint8_t *const fb = (uint8_t *)(TV_VIDEO_BASE + 0x800000u);
static uint32_t pal[256];

static void load_palette(void)
{
	for (uint32_t i = 0; i < 256; i++)
		TV_VID_PAL = i << 24 | pal[i];
}

int main(void)
{
	static const uint32_t bars[8] = {
		0xffffff, 0xffff00, 0x00ffff, 0x00ff00,
		0xff00ff, 0xff0000, 0x0000ff, 0x000000,
	};
	uint64_t t;
	uint32_t frames0, late0, seconds = 0, rot = 0;

	printf("TinyExult VID8 test\n");
	if (TV_VID_ID != TV_VID_ID_VALUE && !(VID8_SCALE == 4 && TV_VID_ID == TV_VID_ID_TVV2)) {
		printf("BAD VIDEO ID %08lx: this image has no 8-bit mode at %dx\n",
		       (unsigned long)TV_VID_ID, VID8_SCALE);
		return 1;
	}
	TV_VID_CTRL = 0;

	/* entries 0-7 the bars (7 black), 8 white for the border, then four
	 * ramps of 60 entries: 9-68 red, 69-128 green, 129-188 blue, 189-248 grey */
	for (int i = 0; i < 8; i++)
		pal[i] = bars[i];
	pal[8] = 0xffffff;
	for (uint32_t k = 0; k < 60; k++) {
		uint32_t v = k * 255u / 59u;
		pal[9 + k] = v << 16;
		pal[69 + k] = v << 8;
		pal[129 + k] = v;
		pal[189 + k] = v * 0x010101u;
	}
	t = tv_cycles64();
	load_palette();
	t = tv_cycles64() - t;
	printf("TinyExult VID8 palette load %lu us\n",
	       (unsigned long)(t / (TV_CORE_HZ / 1000000u)));

	t = tv_cycles64();
	for (unsigned y = 0; y < H; y++)
		for (unsigned x = 0; x < W; x++) {
			uint8_t c;
			if (x == 0 || y == 0 || x == W - 1 || y == H - 1)
				c = 8;
			else if (y < H / 2)
				c = (uint8_t)(x / (W / 8));
			else
				c = (uint8_t)(9 + 60 * ((y - H / 2) / ((H / 2 + 3) / 4)) +
					      x * 59u / (W - 1));
			fb[y * W + x] = c;
		}
	tv_dcache_wbinval();
	t = tv_cycles64() - t;
	printf("TinyExult VID8 frame draw %lu us\n",
	       (unsigned long)(t / (TV_CORE_HZ / 1000000u)));

	TV_VID_BASE = (uint32_t)(uintptr_t)fb;
	TV_VID_CTRL = TV_VID_CTRL_ON | TV_VID_CTRL_MODE8 | CTRL_SCALE;
	while (TV_VID_STATUS & TV_VID_STATUS_PENDING)
		;
	frames0 = TV_VID_FRAMES;
	late0 = TV_VID_LATE;
	printf("TinyExult VID8 on: %ux%u x%d, page at %08lx, CTRL %lu\n", W, H, VID8_SCALE,
	       (unsigned long)(uintptr_t)fb, (unsigned long)TV_VID_CTRL);

	uint64_t second = tv_cycles64() + TV_CORE_HZ;
	uint32_t last = TV_VID_FRAMES;
	while (seconds < RUN_S) {
		/* each frame, rotate each ramp by one entry */
		if (TV_VID_FRAMES != last) {
			last = TV_VID_FRAMES;
			rot++;
			for (uint32_t r = 0; r < 4; r++)
				for (uint32_t k = 0; k < 60; k++) {
					uint32_t v = ((k + rot) % 60) * 255u / 59u;
					uint32_t c = r == 0 ? v << 16 : r == 1 ? v << 8 :
						     r == 2 ? v : v * 0x010101u;
					TV_VID_PAL = (9 + 60 * r + k) << 24 | c;
				}
		}
		if (tv_cycles64() >= second) {
			second += TV_CORE_HZ;
			seconds++;
			printf("TinyExult VID8 %lu s: frames %lu, LATE %lu\n",
			       (unsigned long)seconds,
			       (unsigned long)(TV_VID_FRAMES - frames0),
			       (unsigned long)(TV_VID_LATE - late0));
		}
	}
	/* leave the still test screen up: pal[] holds the unrotated colours */
	load_palette();
	if (TV_VID_LATE != late0) {
		printf("TinyExult VID8 BAD: LATE moved by %lu\n",
		       (unsigned long)(TV_VID_LATE - late0));
		return 1;
	}
	printf("TinyExult VID8 OK\n");
	return 0;
}
