// SPDX-License-Identifier: GPL-3.0-only
//
// Exult on the AE350.  Exult's main (exult.cc, renamed tinyexult_main by
// firmware/exult/exult-1.12.1-ae350.patch) runs on a thread of its own with
// a large stack in the DDR3, since the boot stack is small; this thread waits
// for it and reports how it ended.
//
// Before it starts, Exult's configuration is written to /ram/exult.cfg and
// HOME set to /ram: Exult writes its configuration back, and its saves and
// the running game's gamedat directory, so every path it writes is in /ram,
// and every path it only reads is on the card (/card, TinyTang's card file
// service, PROT-005).  The card holds:
//   exult/data          Exult's exult.flx, exult_bg.flx, exult_si.flx
//                       (tools/build_exult_data.sh)
//   exult/blackgate     The Black Gate's STATIC directory
//   exult/serpentisle   Serpent Isle's STATIC directory
// The command line is TV_EXULT_ARGS and, with TV_PROFILE_HZ set, the sampling
// profiler runs from the start (Makefile).
#include <cerrno>
#include <cstdio>
#include <cstdlib>
#include <exception>
#include <pthread.h>
#include <sys/stat.h>
#include <string>
#include <vector>

#include "tv_profile.h"

int tinyexult_main(int argc, char *argv[]);
// firmware/rt/ramfs.c: a /ram directory kept on the card as well
extern "C" int tv_ram_persist(const char *name, const char *card_dir);

static constexpr size_t exult_stack = 16u << 20;
static int exit_code = -1;

// The game area is 640x360, which the video's 8-bit mode scales by 2 to
// exactly 1280x720 (and SDL does, on an image without it): 320x180 at 4x cut
// the 320x200 dialogs, the save and load one among them, by 10 lines at the
// top and the bottom (core-log entry 6).  Sound is off: SDL is built without audio.  Serpent Isle is
// configured only with EXULT_SI=1 (Makefile): listed, Exult read its 19.5 MB
// of exult_si.flx and shapes.vga at every start, about 55 s of the card's
// time, even to play The Black Gate (core-log entry 4).
static const char config_text[] =
	"<config>\n"
	" <disk>\n"
	"  <data_path>/card/exult/data</data_path>\n"
	"  <game>\n"
	"   <blackgate>\n"
	"    <path>/card/exult/blackgate</path>\n"
	"    <static_path>/card/exult/blackgate/static</static_path>\n"
	"    <savegame_path>/ram/exult/blackgate</savegame_path>\n"
	"    <gamedat_path>/ram/exult/blackgate/gamedat</gamedat_path>\n"
	"   </blackgate>\n"
#if TV_EXULT_SI
	"   <serpentisle>\n"
	"    <path>/card/exult/serpentisle</path>\n"
	"    <static_path>/card/exult/serpentisle/static</static_path>\n"
	"    <savegame_path>/ram/exult/serpentisle</savegame_path>\n"
	"    <gamedat_path>/ram/exult/serpentisle/gamedat</gamedat_path>\n"
	"   </serpentisle>\n"
#endif
	"  </game>\n"
	" </disk>\n"
	" <audio>\n"
	"  <enabled>yes</enabled>\n"
	// 48000, the nearest value Exult offers to the audio unit's own
	// 48,828.125 Hz (TV_AUDIO_RATE_HZ): anything else is a larger resample
	// ratio through the same core that draws the game (core-log entry 18).
	"  <sample_rate>48000</sample_rate>\n"
	"  <speech><enabled>yes</enabled></speech>\n"
	"  <effects><enabled>yes</enabled></effects>\n"
	"  <midi>\n"
	"   <enabled>yes</enabled>\n"
	"   <use_oggs>yes</use_oggs>\n"
	"  </midi>\n"
	" </audio>\n"
	" <video>\n"
	"  <display><width>1280</width><height>720</height></display>\n"
	"  <game><width>640</width><height>360</height></game>\n"
	"  <scale>2</scale>\n"
	"  <scale_method>point</scale_method>\n"
	"  <fill_mode>fit</fill_mode>\n"
	"  <fill_scaler>point</fill_scaler>\n"
	"  <share_video_settings>yes</share_video_settings>\n"
	"  <fullscreen>no</fullscreen>\n"
	" </video>\n"
	"</config>\n";

static bool write_config()
{
	// Exult makes only the last directory of its savegame and gamedat paths
	// (U7mkdir, gamemgr/modmgr.cc), so the directory above them must exist,
	// or a new game fails to write gamedat/npc.dat (core-log entry 3).
	static const char *const dirs[] = { "/ram/exult", "/ram/exult/blackgate",
					    "/ram/exult/serpentisle" };
	for (const char *d : dirs)
		if (mkdir(d, 0755) != 0 && errno != EEXIST)
			return false;
	// The saves themselves, not gamedat below them, are kept on the card at
	// /root/media/vcmi/exult/saves/<game>, read in now and written back as
	// Exult writes each (core-log entry 6).
	int kept = tv_ram_persist("/ram/exult/blackgate", "exult/saves/blackgate");
	std::printf("TinyExult: %d Black Gate file(s) read in from the card\n", kept);
#if TV_EXULT_SI
	kept = tv_ram_persist("/ram/exult/serpentisle", "exult/saves/serpentisle");
	std::printf("TinyExult: %d Serpent Isle file(s) read in from the card\n", kept);
#endif
	std::FILE *f = std::fopen("/ram/exult.cfg", "w");
	if (!f)
		return false;
	bool ok = std::fputs(config_text, f) >= 0;
	return std::fclose(f) == 0 && ok;
}

static void *run(void *)
{
	static std::vector<std::string> words;
	static std::vector<char *> argv;
	words.push_back("exult");
	words.push_back("-c");
	words.push_back("/ram/exult.cfg");
	std::string args = TV_EXULT_ARGS;
	for (size_t at = 0; at < args.size();) {
		size_t end = args.find(' ', at);
		if (end == std::string::npos)
			end = args.size();
		if (end > at)
			words.push_back(args.substr(at, end - at));
		at = end + 1;
	}
	for (auto &w : words)
		argv.push_back(w.data());
	argv.push_back(nullptr);
	try {
		exit_code = tinyexult_main((int)words.size(), argv.data());
	} catch (const std::exception &e) {
		std::printf("TinyExult threw: %s\n", e.what());
	} catch (...) {
		std::printf("TinyExult threw an unknown exception\n");
	}
	return nullptr;
}

int main()
{
	std::printf("TinyExult 1.12.1, args \"%s\"\n", TV_EXULT_ARGS);
	setenv("HOME", "/ram", 1);
#if TV_TRAP_ROM
	// Diagnostic: report traps with the boot ROM's handler (trap_entry in
	// firmware/boot/crt0.S, at 0x80000068 in the ROM the image carries),
	// which runs from block RAM and repeats its report every second, so a
	// trap that also breaks the program's own code in the DDR3 is still
	// reported.
	std::printf("TinyExult: traps go to the boot ROM's handler\n");
	__asm__ volatile("csrw mtvec, %0" ::"r"(0x80000068u));
#endif
	if (!write_config()) {
		std::printf("TinyExult: cannot write /ram/exult.cfg\n");
		return 2;
	}
	if (TV_PROFILE_HZ) {
		int rc = tv_profile_start(TV_PROFILE_HZ, TV_PROFILE_MS);
		std::printf("TinyExult profiler %s: %d Hz, a window every %d ms\n", rc ? "FAILED" : "on",
			    TV_PROFILE_HZ, TV_PROFILE_MS);
	}
	std::fflush(stdout);
	pthread_attr_t attr;
	pthread_t thread;
	pthread_attr_init(&attr);
	pthread_attr_setstacksize(&attr, exult_stack);
	if (pthread_create(&thread, &attr, run, nullptr) != 0) {
		std::printf("TinyExult: no thread to run it on\n");
		return 2;
	}
	pthread_join(thread, nullptr);
	if (TV_PROFILE_HZ)
		tv_profile_stop();
	std::printf("TinyExult ended, code %d\n", exit_code);
	return exit_code;
}
