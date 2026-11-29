# SPDX-License-Identifier: GPL-3.0-only
#
# Exult v1.12.1 as one AE350 program: its sources compiled against the
# runtime with its cooperative threads, SDL2 and the libraries
# tools/build_exult_deps.sh builds.  tools/build_exult.sh fetches the pinned
# source with the port's patch into build/exult-src and builds Exult's own
# data files and index headers into build/exult-data.  main.cpp writes
# Exult's configuration into /ram and runs Exult's main on a thread with a
# large stack.  Reads the game from the card and writes to /ram, so it runs
# under ae350run in 2-wire mode:
# tools/tang_ae350run.py build/firmware/apps/exult/exult.elf

APP        := exult
SOURCES    := main.cpp video8.cpp
RT_THREADS := 1

# Exult's command line, and the sampling profiler (firmware/rt/profile.c):
#   make EXULT_ARGS="--bg" PROFILE_HZ=1000 PROFILE_MS=60000
EXULT_ARGS ?=
PROFILE_HZ ?= 0
PROFILE_MS ?= 60000
# TRAP_ROM=1 reports traps with the boot ROM's handler (main.cpp).
TRAP_ROM   ?= 0
# EXULT_SI=1 also configures Serpent Isle, which Exult then reads at start.
EXULT_SI   ?= 0
# INPUT_DEAD_EXIT_S=<s>, a diagnostic: exit once input has stopped for <s>
# seconds (firmware/rt/card.c), so that ae350run returns TinyTang's shell.
INPUT_DEAD_EXIT_S ?= 0
CPPFLAGS   += -DTV_EXULT_ARGS='"$(EXULT_ARGS)"' -DTV_PROFILE_HZ=$(PROFILE_HZ) \
              -DTV_PROFILE_MS=$(PROFILE_MS) -DTV_TRAP_ROM=$(TRAP_ROM) -DTV_EXULT_SI=$(EXULT_SI) \
              -DTV_INPUT_DEAD_EXIT_S=$(INPUT_DEAD_EXIT_S)

app_dir  := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
TOP      := $(abspath $(app_dir)/../../..)
EXULT    ?= $(TOP)/build/exult-src
EDATA    ?= $(TOP)/build/exult-data/data
DEPS     := $(TOP)/build/deps/prefix
SDL_DIR  := $(TOP)/build/sdl
SDL_INC  := $(SDL_DIR)/SDL2-2.32.10/include
SDL_PORT := $(TOP)/firmware/sdl

# Every source of Exult's program (tools/exult_sources.py reads them from its
# Makefile.am files); the platform MIDI drivers, Exult Studio's server and the
# timidity driver compile to nothing without their USE_ macros.
LIB_SOURCES := $(addprefix $(EXULT)/,$(shell python3 $(TOP)/tools/exult_sources.py $(EXULT)))
LIB_CPPFLAGS := -DHAVE_CONFIG_H -DTINYEXULT -DEXULT_DATADIR='"/card/exult/data"' \
                -I$(TOP)/firmware/exult -I$(EDATA)/.. -I$(EDATA) -I$(EXULT)/tools \
                $(addprefix -I$(EXULT)/,. headers imagewin shapes server data gamemgr objs \
                    conf files gumps audio audio/midi_drivers pathfinder usecode \
                    shapes/shapeinf files/zip files/sha1 flic) \
                -I$(SDL_PORT) -I$(SDL_INC) -include $(SDL_PORT)/SDL_config_tinyvcmi.h \
                -I$(DEPS)/include
LIB_CXXFLAGS := -std=gnu++17 -fno-math-errno
LIB_CFLAGS   := -std=gnu11 -fno-math-errno

DEP_LIBS := $(SDL_DIR)/libSDL2.a $(DEPS)/lib/libvorbisfile.a $(DEPS)/lib/libvorbis.a \
            $(DEPS)/lib/libogg.a $(DEPS)/lib/libz.a
LDLIBS := $(DEP_LIBS)

# HEAPCHECK=1 walks the heap at every malloc, calloc, realloc and free
# (heapcheck.c), and stops at the first broken chunk chain.
HEAPCHECK ?= 0
ifeq ($(HEAPCHECK),1)
SOURCES += heapcheck.c
LDFLAGS += -Wl,--wrap=malloc,--wrap=calloc,--wrap=realloc,--wrap=free
endif

include ../../rt/rt.mk

$(BUILD)/$(APP).elf: $(DEP_LIBS)

OPTS_STAMP := $(BUILD)/obj/options-$(shell echo '$(EXULT_ARGS) $(PROFILE_HZ) $(PROFILE_MS) $(TRAP_ROM) $(EXULT_SI) $(INPUT_DEAD_EXIT_S)' | md5sum | cut -c1-12)
$(OPTS_STAMP):
	@mkdir -p $(dir $@)
	@rm -f $(BUILD)/obj/options-*
	@touch $@
# main.cpp takes the options, and the runtime's card.c INPUT_DEAD_EXIT_S: a
# build that changed it once left card.c's diagnostic in (core-log entry 5)
$(call objects,main.cpp) $(RT_OBJECTS): $(OPTS_STAMP)
