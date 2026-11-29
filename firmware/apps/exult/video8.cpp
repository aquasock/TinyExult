// SPDX-License-Identifier: GPL-3.0-only
//
// Exult's picture through the video's 8-bit indexed mode (TVV2,
// fpga/ae350_ddr3/video_ddr3.v).  Exult draws its game in a 320x180 buffer of
// palette indexes and then, by default, scales it four times into a 32-bit
// 1280x720 surface and copies that into the frame buffer: two passes of
// 3.6 MB through the DDR3 a frame, which held it to 4 frames a second
// (TinyExult core-log entry 4).  Here the rectangle Exult shows is copied, as
// bytes, into a page the video scales and colours itself, and Exult's palette
// goes to the video's palette, so a palette rotation (water, fire) costs 256
// register writes instead of a redraw of every pixel.
#include <cstdint>
#include <cstring>

#include "../../exult/tinyexult_video.h"
#include "tinyvcmi.h"

// the SDL driver's (firmware/sdl/SDL_tinyvcmivideo.c), linked with it
extern "C" volatile unsigned long tv_video_frames;

namespace {

// Above the 32-bit pages at TV_VIDEO_BASE, inside the 16 MiB the runtime's
// heap leaves to the video; a multiple of 32, as BASE needs.
constexpr uintptr_t PAGE8 = TV_VIDEO_BASE + 0x800000u;

int mode8 = -1;     // -1 not yet asked, then whether the image has the mode
bool shown = false;

bool have_mode8()
{
	if (mode8 < 0)
		mode8 = TV_VID_ID == TV_VID_ID_VALUE;
	return mode8 != 0;
}

} // namespace

bool tinyexult_show8(const unsigned char *bits, int line_width, int bw, int bh,
                     int x, int y, int w, int h)
{
	if (!have_mode8() || bw != (int)TV_VID8_WIDTH || bh != (int)TV_VID8_HEIGHT)
		return false;
	auto *page = reinterpret_cast<unsigned char *>(PAGE8);
	if (!shown) {
		// the whole page at the first show, whatever rectangle it names
		std::memset(page, 0, TV_VID8_FRAME_BYTES);
		x = 0;
		y = 0;
		w = bw;
		h = bh;
	}
	if (x < 0) {
		w += x;
		x = 0;
	}
	if (y < 0) {
		h += y;
		y = 0;
	}
	if (x + w > bw)
		w = bw - x;
	if (y + h > bh)
		h = bh - y;
	for (int r = y; r < y + h && w > 0; r++)
		std::memcpy(page + r * TV_VID8_WIDTH + x, bits + r * line_width + x, w);
	// the video reads the DDR3, not the cache
	tv_dcache_wbinval();
	// the profiler's frame count (firmware/rt/profile.c), which the SDL
	// driver's present keeps when Exult draws through SDL: here it counts
	// shows, of which Exult may make several a frame
	tv_video_frames = tv_video_frames + 1;
	if (!shown) {
		// BASE and the mode are both taken at the next vertical blank
		TV_VID_BASE = PAGE8;
		TV_VID_CTRL = TV_VID_CTRL_ON | TV_VID_CTRL_MODE8;
		shown = true;
	}
	return true;
}

bool tinyexult_palettized()
{
	return have_mode8();
}

void tinyexult_palette8(const unsigned char *rgb)
{
	if (!have_mode8())
		return;
	for (uint32_t i = 0; i < 256; i++)
		TV_VID_PAL = i << 24 | uint32_t(rgb[3 * i]) << 16 | uint32_t(rgb[3 * i + 1]) << 8 |
			     rgb[3 * i + 2];
}
