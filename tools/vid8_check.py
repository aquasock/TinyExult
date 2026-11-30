#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Check the HDMI picture of firmware/apps/vid8_test through the USB capture.

    tools/vid8_check.py OUT_PREFIX [FRAMES [SCALE]]   (defaults 100 and 4)
    tools/vid8_check.py CAPTURE.yuyv [SCALE]           (an earlier capture)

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
in every frame); neither is a spike by these tests.

A third test reads the palette: a wrong entry is a whole ramp step or bar of
the wrong colour, which neither test above sees (VIDEO-007: x6 seed 12 left
red's top bit of three entries as the entry written before had it).  Over
the frames' median, each ramp step's colour, from the card's YUYV taken as
BT.601, is compared with the mean of its two neighbours (the end steps with
the line through the next two; entry 59 falls on the border and is not
shown), and a step off by more than 16 in any channel, and off more than
either neighbour, is a palette fault.  Each bar's channels must be over 191
where vid8_test's bar has 0xFF and under 64 where it has 0x00, which also
fails a capture the card made with no signal, its "No Video" screen.  Exit
status 1 when any fault is found.
"""
import subprocess
import sys

import numpy as np

BANDS = {"bars": (20, 340), "red": (380, 440), "green": (470, 530),
         "blue": (560, 620), "grey": (650, 705)}
LIMIT = 25
X0, X1 = 8, 1272          # columns examined


def load(path):
    raw = np.fromfile(path, np.uint8).reshape(-1, 720, 1280 * 2)[1:]   # first frame dropped
    return raw


def capture(prefix, frames):
    path = prefix + ".yuyv"
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-f", "v4l2",
                    "-input_format", "yuyv422", "-video_size", "1280x720",
                    "-i", "/dev/video0", "-frames:v", str(frames), "-f", "rawvideo",
                    "-pix_fmt", "yuyv422", "-y", path], check=True, timeout=120)
    return load(path)


def rgb_median(raw):
    """The frames' median picture as RGB, from YUYV taken as BT.601."""
    m = np.median(raw, axis=0).astype(float)          # 720 x 2560
    y = m[:, 0::2]
    u = np.repeat(m[:, 1::4], 2, axis=1) - 128
    v = np.repeat(m[:, 3::4], 2, axis=1) - 128
    y = (y - 16) * 255 / 219
    r = y + 1.596 * v
    g = y - 0.392 * u - 0.813 * v
    b = y + 2.017 * u
    return np.clip(np.stack([r, g, b], axis=-1), 0, 255)


PAL_LIMIT = 16
RAMPS = ("red", "green", "blue", "grey")
# vid8_test's bars, entries 0 to 7
BARS = ((255, 255, 255), (255, 255, 0), (0, 255, 255), (0, 255, 0),
        (255, 0, 255), (255, 0, 0), (0, 0, 255), (0, 0, 0))


def palette_faults(rgb, scale):
    """Ramp steps and bars of the wrong colour: a wrong palette entry."""
    w = 1280 // scale                                   # vid8_test's W
    faults = []
    for r, name in enumerate(RAMPS):
        y0, y1 = BANDS[name]
        steps = []
        for k in range(59):         # entry 59 falls only on the border, x = W - 1
            xs = [x for x in range(1, w - 1) if x * 59 // (w - 1) == k]
            c0, c1 = xs[0] * scale + 3, (xs[-1] + 1) * scale - 3   # clear of the card's softened edges
            steps.append(rgb[y0 + 5:y1 - 5, c0:c1].reshape(-1, 3).mean(axis=0))
        steps = np.array(steps)
        wants, offs = [], []
        for k in range(59):
            if k == 0:
                want = 2 * steps[1] - steps[2]
            elif k == 58:
                want = 2 * steps[57] - steps[56]
            else:
                want = (steps[k - 1] + steps[k + 1]) / 2
            wants.append(want)
            offs.append(np.abs(steps[k] - want).max())
        for k in range(59):
            # a wrong step also throws off its neighbours' expectation by
            # half as much: name only the step that is off the most
            if offs[k] > PAL_LIMIT and offs[k] >= max(offs[max(k - 1, 0):k + 2]):
                want = wants[k]
                faults.append("%s step %d (entry %d): rgb %s, neighbours say %s"
                              % (name, k, 9 + 60 * r + k, steps[k].round().astype(int).tolist(),
                                 want.round().astype(int).tolist()))
    y0, y1 = BANDS["bars"]
    for i in range(8):
        c = rgb[y0 + 5:y1 - 5, i * 160 + 12:(i + 1) * 160 - 12].reshape(-1, 3).mean(axis=0)
        want = np.array(BARS[i])
        if (np.where(want > 0, c < 192, c > 63)).any():
            faults.append("bar %d (entry %d): rgb %s, wanted %s"
                          % (i, i, c.round().astype(int).tolist(), want.tolist()))
    return faults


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
    if sys.argv[1].endswith(".yuyv"):
        scale = int(sys.argv[2]) if len(sys.argv) > 2 else 4
        raw = load(sys.argv[1])
    else:
        frames = int(sys.argv[2]) if len(sys.argv) > 2 else 100
        scale = int(sys.argv[3]) if len(sys.argv) > 3 else 4
        raw = capture(sys.argv[1], frames)
    y = raw[:, :, 0::2].astype(int)                     # luma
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
    pal = palette_faults(rgb_median(raw), scale)
    print("  palette %d wrong entr%s" % (len(pal), "y" if len(pal) == 1 else "ies"))
    for f in pal:
        print("    " + f)
    bad += len(pal)
    print("vid8_check: %s" % ("FAULTS" if bad else "clean"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
