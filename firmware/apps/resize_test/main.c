/* SPDX-License-Identifier: GPL-3.0-only
 *
 * Does SDL's software renderer still draw into the frame buffer page after
 * the window's surface has been invalidated?  Exult v1.12.1 creates its
 * window and renderer, sets the window's size (to the size it already has),
 * clears and presents; on the AE350 that clear landed in the program's own
 * memory (TinyExult core-log entry 2).  This does the same with a canary
 * block of 8 MiB in the heap, then scans the canary and the frame buffer
 * page for the clear's colour, and reports:
 *
 *   TinyExult RESIZE <step> page=<words of the colour in the page>
 *       canary=<words changed in the canary> first=<address of the first>
 *
 * after a clear and present with no resize (the control), then after one
 * with SDL_SetWindowSize, and ends "TinyExult RESIZE OK" or "... BAD".
 * The colour is 0xff102030, so a black page from an earlier run does not
 * count.  The raster is stopped while the page is read back.
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "SDL.h"
#include "tinyvcmi.h"

#define CANARY_WORDS (2u << 20) /* 8 MiB */
#define CANARY 0x5a5a5a5au
#define COLOUR 0xff102030u

static uint32_t *canary;

static int check(const char *step)
{
	const volatile uint32_t *page = (const volatile uint32_t *)TV_VIDEO_BASE;
	unsigned long in_page = 0, changed = 0;
	/* The raster off while the page is read back: the A25 reading the page
	 * while the video unit scans it out is TinyVCMI's open DDR3 read hang
	 * (its core-log entry 31), which this test is not about. */
	uint32_t ctrl = TV_VID_CTRL;
	TV_VID_CTRL = 0;
	uintptr_t first = 0;
	for (uint32_t i = 0; i < TV_VID_WIDTH * TV_VID_HEIGHT; i++)
		in_page += page[i] == COLOUR;
	for (uint32_t i = 0; i < CANARY_WORDS; i++) {
		if (canary[i] != CANARY) {
			if (!changed)
				first = (uintptr_t)&canary[i];
			changed++;
			canary[i] = CANARY;
		}
	}
	TV_VID_CTRL = ctrl;
	printf("TinyExult RESIZE %s page=%lu canary=%lu first=%08lx\n", step, in_page,
	       changed, (unsigned long)first);
	return in_page == TV_VID_WIDTH * TV_VID_HEIGHT && changed == 0;
}

static void clear(SDL_Renderer *r)
{
	SDL_SetRenderDrawColor(r, 0x10, 0x20, 0x30, 0xff);
	SDL_RenderClear(r);
	SDL_RenderPresent(r);
}

int main(void)
{
	int ok = 1;
	printf("TinyExult resize test\n");
	if (SDL_Init(SDL_INIT_VIDEO) < 0) {
		printf("SDL_Init: %s\n", SDL_GetError());
		return 1;
	}
	SDL_Window *w = SDL_CreateWindow("", SDL_WINDOWPOS_UNDEFINED, SDL_WINDOWPOS_UNDEFINED,
					 TV_VID_WIDTH, TV_VID_HEIGHT, 0);
	SDL_Renderer *r = w ? SDL_CreateRenderer(w, -1, 0) : NULL;
	if (!r) {
		printf("window or renderer: %s\n", SDL_GetError());
		return 1;
	}
	canary = malloc(CANARY_WORDS * 4u);
	if (!canary) {
		printf("no canary\n");
		return 1;
	}
	for (uint32_t i = 0; i < CANARY_WORDS; i++)
		canary[i] = CANARY;

	/* The control: a clear and present before any resize. */
	clear(r);
	ok &= check("control");
	/* Blank the page so the next check counts only the next clear. */
	SDL_SetRenderDrawColor(r, 0, 0, 0, 0xff);
	SDL_RenderClear(r);
	SDL_RenderPresent(r);
	check("blank");

	/* Exult's sequence: the same size again, then clear and present. */
	SDL_SetWindowSize(w, TV_VID_WIDTH, TV_VID_HEIGHT);
	clear(r);
	ok &= check("resized");

	printf("TinyExult RESIZE %s\n", ok ? "OK" : "BAD");
	SDL_DestroyRenderer(r);
	SDL_DestroyWindow(w);
	SDL_Quit();
	return ok ? 0 : 1;
}
