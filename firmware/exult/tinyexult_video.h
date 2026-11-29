// SPDX-License-Identifier: GPL-3.0-only
//
// Exult's picture through the image's 8-bit indexed mode (TinyExult
// firmware/apps/exult/video8.cpp), called from Exult's imagewin by
// firmware/exult/exult-1.12.1-ae350.patch.
#ifndef TINYEXULT_VIDEO_H
#define TINYEXULT_VIDEO_H

// Copies the rectangle (x, y, w, h) of Exult's 8-bit buffer, bw by bh pixels
// at bits with line_width bytes a line, into the frame buffer page the video
// shows in its 8-bit mode, and shows it.  Returns false, doing nothing, when
// the image cannot show the buffer: 320x180 needs the 8-bit mode at 4x (video
// ID TVV2 or TVV3) and 640x360 at 2x (TVV3); anything else returns false, so
// that Exult scales and presents through SDL as before.
bool tinyexult_show8(const unsigned char *bits, int line_width, int bw, int bh,
                     int x, int y, int w, int h);

// Loads the video's palette from 256 entries of 8-bit red, green and blue;
// nothing without the 8-bit mode.
void tinyexult_palette8(const unsigned char *rgb);

// Whether the video's palette is Exult's, as an 8-bit window's is: a
// palette rotation then needs no redraw (Image_window::is_palettized).
bool tinyexult_palettized();

#endif
