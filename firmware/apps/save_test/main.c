/* SPDX-License-Identifier: GPL-3.0-only
 *
 * The card-backed /ram directory (firmware/rt/ramfs.c, tv_ram_persist) end
 * to end, through TinyTang's FILE WRITE and UNLINK (its core-log entry 86):
 *
 *   1. /ram/st is kept at exult/saves/test on the card, which must start
 *      empty of this test's names (a leftover is deleted first);
 *   2. a 100 KiB pseudo-random file and a 10-byte one are written and closed,
 *      which writes each to the card in 4 KiB chunks, and the write is timed;
 *   3. /ram/st2 is kept at the same folder, which reads both back in with
 *      the folder's .last, which must name the small one, written last, and
 *      they are compared byte for byte;
 *   4. the small one is deleted through /ram/st, a third directory reads the
 *      folder again and must find only the large one, which is then deleted.
 *
 * It ends "TinyExult SAVE OK" and exits 0, or "TinyExult SAVE BAD <why>".
 */
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#include "tinyvcmi.h"

int tv_ram_persist(const char *name, const char *card_dir);

#define BIG (100u * 1024u)
#define CARD "exult/saves/test"

static int bad(const char *why)
{
	printf("TinyExult SAVE BAD %s\n", why);
	return 1;
}

static int put(const char *path, const uint8_t *data, size_t n)
{
	int fd = open(path, O_CREAT | O_WRONLY | O_TRUNC, 0644);
	if (fd < 0)
		return -1;
	ssize_t w = write(fd, data, n);
	return close(fd) == 0 && w == (ssize_t)n ? 0 : -1;
}

static long get(const char *path, uint8_t *data, size_t room)
{
	int fd = open(path, O_RDONLY);
	if (fd < 0)
		return -1;
	ssize_t r = read(fd, data, room);
	close(fd);
	return r;
}

int main(void)
{
	static uint8_t big[BIG], back[BIG + 16];
	static const uint8_t small[10] = "britannia";
	uint32_t x = 0x12345678u;

	printf("TinyExult save test\n");
	for (uint32_t i = 0; i < BIG; i++) {
		x ^= x << 13; x ^= x >> 17; x ^= x << 5;
		big[i] = (uint8_t)x;
	}
	if (mkdir("/ram/st", 0755) || mkdir("/ram/st2", 0755) || mkdir("/ram/st3", 0755))
		return bad("mkdir");

	int kept = tv_ram_persist("/ram/st", CARD);
	printf("TinyExult SAVE start: %d file(s) already on the card\n", kept);
	unlink("/ram/st/big.sav");		/* a leftover of an earlier run, on the card too */
	unlink("/ram/st/small.sav");
	unlink("/ram/st/.last");

	uint64_t t = tv_cycles64();
	if (put("/ram/st/big.sav", big, BIG) || put("/ram/st/small.sav", small, sizeof small))
		return bad("write");
	t = tv_cycles64() - t;
	printf("TinyExult SAVE wrote %u + %u bytes in %lu ms\n", BIG, (unsigned)sizeof small,
	       (unsigned long)(t / (TV_CORE_HZ / 1000u)));

	kept = tv_ram_persist("/ram/st2", CARD);
	printf("TinyExult SAVE read back %d file(s)\n", kept);
	if (kept != 3)
		return bad("read-back count");
	if (get("/ram/st2/.last", back, sizeof back) != 9 || memcmp(back, "small.sav", 9))
		return bad(".last does not name the last file written");
	if (get("/ram/st2/big.sav", back, sizeof back) != (long)BIG || memcmp(back, big, BIG))
		return bad("big differs");
	if (get("/ram/st2/small.sav", back, sizeof back) != (long)sizeof small ||
	    memcmp(back, small, sizeof small))
		return bad("small differs");

	if (unlink("/ram/st/small.sav"))
		return bad("unlink");
	kept = tv_ram_persist("/ram/st3", CARD);
	struct stat st;
	if (kept != 2 || stat("/ram/st3/big.sav", &st) || stat("/ram/st3/small.sav", &st) == 0)
		return bad("after the delete");
	unlink("/ram/st/big.sav");		/* leave the card as it was */
	unlink("/ram/st/.last");
	printf("TinyExult SAVE OK\n");
	return 0;
}
