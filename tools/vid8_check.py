#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Check the HDMI picture of firmware/apps/vid8_test through the USB capture.

    tools/vid8_check.py OUT_PREFIX [FRAMES [SCALE]]   (defaults 100 and 4)

SCALE is the mode vid8_test was built for: 4 (320x180 at 4x) or 2 (640x360
at 2x, VID8_SCALE=2); the two draw the same screen.

Run vid8_test first and let it settle (it leaves its still test screen up),
with nothing else holding /dev/video0.  This captures FRAMES raw YUYV frames
at 1280x720 (the MacroSilicon card's raw mode; its MJPEG mode adds artefacts
of its own), drops the first, which the card delivers black, and counts in
the luma two kinds of fault that the 8-bit mode tells apart (VIDEO-005):

  pixel  a one-pixel spike: a pixel brighter or darker by more than 25 than
         both pixels two away.  vid8_test draws nothing narrower than four
         pixels, so this is the HDMI path: a TMDS lane's serializer (seed 8
         of build/ae350/x2 showed it in the green lane at column 650).
  block  a SCALE-wide blob: a SCALE x SCALE cell differing by more than 25
         from both cells beside it, in the same direction, inside a band of
         ramp steps at least 20 pixels wide.  One wrong source byte, which
         is a DDR3 or fetch fault, would look like this.  At SCALE 2 such a
         byte is also two pixels wide, which the pixel test catches too; the
         block count is then what tells the two kinds apart.

Counts are per band: the bars and the red, green, blue and grey ramps.  A
fault in only the bands that carry one colour names that lane.  The card
softens every edge over a few pixels and sharpens a hard edge into a bright
and a dark pixel beside it (the bars' green-to-magenta edge reads 207 then 47
in every frame); neither is a spike by these tests.  Exit status 1 when any
fault is found.
"""
import subprocess
import sys

import numpy as np

BANDS = {"bars": (20, 340), "red": (380, 440), "green": (470, 530),
         "blue": (560, 620), "grey": (650, 705)}
LIMIT = 25
X0, X1 = 8, 1272          # columns examined


def capture(prefix, frames):
    path = prefix + ".yuyv"
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-f", "v4l2",
                    "-input_format", "yuyv422", "-video_size", "1280x720",
                    "-i", "/dev/video0", "-frames:v", str(frames), "-f", "rawvideo",
                    "-pix_fmt", "yuyv422", "-y", path], check=True, timeout=120)
    raw = np.fromfile(path, np.uint8)
    return raw.reshape(-1, 720, 1280 * 2)[1:, :, 0::2].astype(int)   # luma, first frame dropped


def pixel_faults(y):
    c, l, r = y[:, :, 2:-2], y[:, :, :-4], y[:, :, 4:]
    hit = ((c - l > LIMIT) & (c - r > LIMIT)) | ((l - c > LIMIT) & (r - c > LIMIT))
    return hit, 2


def block_faults(y, cell):
    f, h, w = y.shape
    cells = y[:, :h - h % cell, :w - w % cell].reshape(
        f, h // cell, cell, w // cell, cell).mean(axis=(2, 4))
    c, l, r = cells[:, :, 1:-1], cells[:, :, :-2], cells[:, :, 2:]
    hit = ((c - l > LIMIT) & (c - r > LIMIT)) | ((l - c > LIMIT) & (r - c > LIMIT))
    return hit, cell


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    prefix = sys.argv[1]
    frames = int(sys.argv[2]) if len(sys.argv) > 2 else 100
    scale = int(sys.argv[3]) if len(sys.argv) > 3 else 4
    y = capture(prefix, frames)
    bad = 0
    print("vid8_check: %d frames at %dx" % (y.shape[0], scale))
    for name, (y0, y1) in BANDS.items():
        # clear of the one-pixel border of palette entry 8 (white), shown four
        # pixels wide, whose hard edge the card sharpens into a dark pixel
        band = y[:, y0:y1, X0:X1]
        for kind, (hit, off) in (("pixel", pixel_faults(band)), ("block", block_faults(band, scale))):
            per = hit.reshape(hit.shape[0], -1).sum(axis=1)
            cols = sorted(set((np.nonzero(hit.any(axis=(0, 1)))[0] + 1) * (scale if kind == "block" else 1)
                              + (0 if kind == "block" else off - 1) + X0))
            if per.max():
                bad += 1
            print("  %-5s %-5s faults/frame max %4d, in %3d of %d frames%s"
                  % (name, kind, per.max(), int((per > 0).sum()), len(per),
                     ", columns %s%s" % (cols[:10], " ..." if len(cols) > 10 else "") if cols else ""))
    print("vid8_check: %s" % ("FAULTS" if bad else "clean"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
