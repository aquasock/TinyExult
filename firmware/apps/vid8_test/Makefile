# SPDX-License-Identifier: GPL-3.0-only
#
# The video unit's 8-bit indexed mode on HDMI (TVV2): a 320x180 test screen
# through the palette, scaled four times, then the palette cycled.
# Run it with: tools/tang_ae350run.py build/firmware/apps/vid8_test/vid8_test.elf

# VID8_SCALE=2 builds the 640x360 at 2x variant (TVV3); the default is 4x.
VID8_SCALE ?= 4
APP     := vid8_test
SOURCES := main.c
CPPFLAGS += -DVID8_SCALE=$(VID8_SCALE)

include ../../rt/rt.mk
