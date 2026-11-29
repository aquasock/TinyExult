# SPDX-License-Identifier: GPL-3.0-only
#
# SDL's software renderer after the window's surface is invalidated: Exult
# creates its window and renderer and then sets the window's size, as SDL
# applications commonly do, before its first clear and present.  Fills a
# canary block in the heap, does that, and reports where the clear's colour
# landed.  Runs under ae350run in 2-wire mode:
# tools/tang_ae350run.py build/firmware/apps/resize_test/resize_test.elf

APP     := resize_test
SOURCES := main.c

app_dir := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
SDL_DIR ?= $(abspath $(app_dir)/../../../build/sdl)
SDL_INC := $(SDL_DIR)/SDL2-2.32.10/include
SDL_LIB := $(SDL_DIR)/libSDL2.a
SDL_PORT := $(abspath $(app_dir)/../../sdl)

CPPFLAGS += -I$(SDL_PORT) -I$(SDL_INC)
EXTRA_OBJECTS := $(SDL_LIB)

include ../../rt/rt.mk
