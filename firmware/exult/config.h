/* SPDX-License-Identifier: GPL-3.0-only
 *
 * Exult v1.12.1's config.h for the AE350, written by hand in place of the one
 * its configure script generates on a hosted system (EXULT-001).  Only what
 * the port needs is defined: no Exult Studio, no MIDI driver but the built-in
 * ones, no PNG screenshots, no FreeType; zipped saves through zlib.
 */
#ifndef TINYEXULT_CONFIG_H
#define TINYEXULT_CONFIG_H

#define PACKAGE "exult"
#define PACKAGE_NAME "Exult"
#define PACKAGE_VERSION "1.12.1"
#define VERSION "1.12.1"

#define HAVE_SYS_TYPES_H 1
#define HAVE_ZIP_SUPPORT 1
#define NO_SDL_PARACHUTE 1

#endif
