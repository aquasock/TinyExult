#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Check the HDMI audio of firmware/apps/audio_test through the USB capture.

    tools/audio_check.py OUT_PREFIX [SECONDS]     (records; default 10)
    tools/audio_check.py CAPTURE.wav              (an earlier recording)

Start audio_test first (tools/tang_ae350run.py ... audio_test.elf); it plays
a 1 kHz tone on the left and 2 kHz on the right for ten seconds.  This
records SECONDS of the capture card's HDMI audio (the MacroSilicon card's
USB audio device, found by name, 48 kHz stereo) and checks the tone itself,
from the first to the last 10 ms with any signal, half a second in from each
end:

  pitch    each channel's strongest frequency within 5 Hz of 1000 and 2000.
  level    every 100 ms window's RMS within 10 per cent of the median.
  gaps     no run of 1 ms or more of exact digital zero in either channel.

audio_test's own counters (UNDER, DROPS) cover the sample FIFO; this covers
what leaves the board.  A dropout with UNDER=0 is the HDMI side losing
packets, not the program starving the FIFO: on build/ae350/x9 seed 18 the
tone dropped out 27 times in 10 s, about every half second, with UNDER=0,
where x5 seed 9 played it whole (AUDIO-005).  Exit status 1 on any failure.
"""
import re
import subprocess
import sys
import wave

import numpy as np

RATE = 48000
EDGE_S = 0.5


def card():
    out = subprocess.run(["arecord", "-l"], capture_output=True, text=True).stdout
    for line in out.splitlines():
        m = re.match(r"card (\d+): .*\[(.*)\], device (\d+):", line)
        if m and "Video" in m[2]:
            return f"hw:{m[1]},{m[3]}"
    sys.exit("audio_check: no capture card audio device ('Video' in arecord -l)")


def record(prefix, seconds):
    # record a second past SECONDS: the tone is found inside the recording
    path = prefix + ".wav"
    subprocess.run(["arecord", "-q", "-D", card(), "-f", "S16_LE", "-r", str(RATE), "-c", "2",
                    "-d", str(seconds + 1), path], check=True, timeout=seconds + 20)
    return path


def check(path):
    w = wave.open(path)
    fs = w.getframerate()
    a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels()).astype(float)
    # the tone itself: from the first to the last 10 ms with any signal,
    # since the recording starts before audio_test plays and outlasts it
    blk = fs // 100
    live = np.nonzero([np.abs(a[i:i + blk]).max() > 0 for i in range(0, len(a) - blk + 1, blk)])[0]
    if not len(live):
        print("audio_check: no signal at all in %s\naudio_check: FAULTS" % path)
        return 1
    a = a[live[0] * blk + int(EDGE_S * fs):(live[-1] + 1) * blk - int(EDGE_S * fs)]
    bad = 0
    print("audio_check: %.1f s checked of %s" % (len(a) / fs, path))
    for ch, want in ((0, 1000), (1, 2000)):
        x = a[:, ch]
        sp = np.abs(np.fft.rfft(x * np.hanning(len(x))))
        peak = np.fft.rfftfreq(len(x), 1 / fs)[sp.argmax()]
        ok = abs(peak - want) <= 5
        bad += not ok
        print("  ch%d pitch %7.1f Hz (want %d) %s" % (ch, peak, want, "ok" if ok else "WRONG"))
    seg = fs // 10
    rms = np.array([np.sqrt((a[i:i + seg] ** 2).mean()) for i in range(0, len(a) - seg + 1, seg)])
    med = np.median(rms)
    low = int((np.abs(rms - med) > 0.1 * med).sum())
    bad += low > 0
    print("  level %d of %d 100 ms windows off the median (%.0f) by over 10%%%s"
          % (low, len(rms), med, "" if not low else ": " + " ".join(str(int(v)) for v in rms[:40])))
    gaps, longest = 0, 0
    for ch in (0, 1):
        z = np.concatenate(([0], (a[:, ch] == 0).astype(int), [0]))
        d = np.diff(z)
        runs = np.nonzero(d == -1)[0] - np.nonzero(d == 1)[0]
        runs = runs[runs >= fs // 1000]
        gaps += len(runs)
        longest = max(longest, int(runs.max()) if len(runs) else 0)
    bad += gaps > 0
    print("  gaps  %d runs of 1 ms or more of exact zero, longest %.1f ms" % (gaps, longest / fs * 1000))
    print("audio_check: %s" % ("FAULTS" if bad else "clean"))
    return 1 if bad else 0


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    if sys.argv[1].endswith(".wav"):
        return check(sys.argv[1])
    return check(record(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 10))


if __name__ == "__main__":
    sys.exit(main())
