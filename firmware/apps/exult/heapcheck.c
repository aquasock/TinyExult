/* SPDX-License-Identifier: GPL-3.0-only
 *
 * Diagnostic heap checker, linked only with HEAPCHECK=1 (Makefile): the
 * linker's --wrap sends malloc, calloc, realloc and free here, and the heap
 * is walked before and after every call.
 *
 * newlib's malloc (dlmalloc 2.6.4) lays its chunks end to end from
 * __malloc_sbrk_base, each with a size word at offset 4 whose low bit is
 * PREV_INUSE, up to the top chunk, av[2].  A chunk whose size is not a
 * multiple of 8, is below the minimum, or runs past top breaks the chain.
 * At the first broken chain this prints, without allocating:
 *
 *   HEAPCHECK BAD <when> CALL=<n> RA=<caller> LASTOK=<n> LASTRA=<caller>
 *       CHUNK=<address> SIZE=<word> TOP=<address>
 *
 * where <when> is "before" (the damage was done by the program between the
 * last good call and this one) or "after" (this call damaged it), then
 * stops.  Every 4096th call prints a progress line.
 */
#include <stddef.h>
#include <stdint.h>

#include "uart.h"

void *__real_malloc(size_t);
void *__real_calloc(size_t, size_t);
void *__real_realloc(void *, size_t);
void __real_free(void *);

extern char *__malloc_sbrk_base;
extern char *__malloc_av_[];

static unsigned long calls, last_ok_call;
static uintptr_t last_ok_ra;
static int stopped;

static void line(const char *s)
{
	tv_put_str(s);
}

static void hex(const char *name, uint32_t v)
{
	tv_put_str(name);
	tv_put_hex(v);
}

/* 0 if the chain is whole, else the bad chunk's address. */
static uintptr_t walk(uint32_t *bad_size, uintptr_t *top_out)
{
	char *base = __malloc_sbrk_base;
	if (base == (char *)-1 || base == NULL)
		return 0; /* nothing allocated yet */
	uintptr_t p = ((uintptr_t)base + 7) & ~(uintptr_t)7;
	uintptr_t top = (uintptr_t)__malloc_av_[2];
	*top_out = top;
	for (unsigned long n = 0; p != top; n++) {
		uint32_t size = ((uint32_t *)p)[1] & ~(uint32_t)3;
		if (size < 16 || (size & 7) || p + size > top || n > (1u << 24)) {
			*bad_size = ((uint32_t *)p)[1];
			return p ? p : 1;
		}
		p += size;
	}
	return 0;
}

static void check(const char *when, uintptr_t ra)
{
	if (stopped)
		return;
	uint32_t size = 0;
	uintptr_t top = 0;
	uintptr_t bad = walk(&size, &top);
	if (!bad) {
		last_ok_call = calls;
		last_ok_ra = ra;
		return;
	}
	stopped = 1;
	line("\r\nHEAPCHECK BAD ");
	line(when);
	hex(" CALL=", (uint32_t)calls);
	hex(" RA=", (uint32_t)ra);
	hex(" LASTOK=", (uint32_t)last_ok_call);
	hex(" LASTRA=", (uint32_t)last_ok_ra);
	hex(" CHUNK=", (uint32_t)bad);
	hex(" SIZE=", size);
	hex(" TOP=", (uint32_t)top);
	line("\r\n");
	tv_wait_tx_idle();
	for (;;)
		;
}

static void tick(uintptr_t ra)
{
	if ((++calls & 4095) == 0) {
		hex("HEAPCHECK ", (uint32_t)calls);
		hex(" RA=", (uint32_t)ra);
		line("\r\n");
	}
}

#define RA ((uintptr_t)__builtin_return_address(0))

void *__wrap_malloc(size_t n)
{
	uintptr_t ra = RA;
	tick(ra);
	check("before", ra);
	void *p = __real_malloc(n);
	check("after", ra);
	return p;
}

void *__wrap_calloc(size_t n, size_t m)
{
	uintptr_t ra = RA;
	tick(ra);
	check("before", ra);
	void *p = __real_calloc(n, m);
	check("after", ra);
	return p;
}

void *__wrap_realloc(void *old, size_t n)
{
	uintptr_t ra = RA;
	tick(ra);
	check("before", ra);
	void *p = __real_realloc(old, n);
	check("after", ra);
	return p;
}

void __wrap_free(void *p)
{
	uintptr_t ra = RA;
	tick(ra);
	check("before", ra);
	__real_free(p);
	check("after", ra);
}
