/* SPDX-License-Identifier: GPL-3.0-only
 *
 * Host test of firmware/rt/glob.c, built as tv_glob and tv_globfree
 * (run.sh renames them) so the host C library's own are not used, against a
 * directory tree made in a temporary directory.
 */
#include <glob.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static int failures;

#define CHECK(c)                                                              \
	do {                                                                  \
		if (!(c)) {                                                   \
			fprintf(stderr, "%s:%d: CHECK(%s) failed\n", __FILE__,   \
				__LINE__, #c);                                \
			failures++;                                           \
		}                                                             \
	} while (0)

static char top[256];

static void touch(const char *rel)
{
	char p[512];
	snprintf(p, sizeof p, "%s/%s", top, rel);
	FILE *f = fopen(p, "w");
	if (f)
		fclose(f);
}

/* glob pat (relative to top) with flags; returns rc, joins the basenames of
 * the results into out, separated by spaces. */
static int run(const char *pat, int flags, char *out, size_t room)
{
	char p[512];
	snprintf(p, sizeof p, "%s/%s", top, pat);
	glob_t g;
	memset(&g, 0x5a, sizeof g); /* as an uninitialised glob_t */
	int rc = glob(p, flags, NULL, &g);
	out[0] = '\0';
	if (rc == 0) {
		for (size_t i = 0; i < (size_t)g.gl_pathc; i++) {
			const char *s = g.gl_pathv[g.gl_offs + i];
			const char *b = strncmp(s, top, strlen(top)) == 0 ? s + strlen(top) + 1 : s;
			if (i)
				strncat(out, " ", room - strlen(out) - 1);
			strncat(out, b, room - strlen(out) - 1);
		}
		CHECK(g.gl_pathv[g.gl_offs + g.gl_pathc] == NULL);
		globfree(&g);
	}
	return rc;
}

int main(void)
{
	strcpy(top, "/tmp/tv_glob_XXXXXX");
	if (!mkdtemp(top)) {
		perror("mkdtemp");
		return 1;
	}
	char sub[300];
	snprintf(sub, sizeof sub, "%s/save", top);
	mkdir(sub, 0755);
	touch("save/exult00bg.sav");
	touch("save/exult01bg.sav");
	touch("save/exult10si.sav");
	touch("save/.hidden.sav");
	touch("save/readme.txt");
	touch("save/a[1].sav");

	char out[1024];
	CHECK(run("save/exult*bg.sav", 0, out, sizeof out) == 0);
	CHECK(strcmp(out, "save/exult00bg.sav save/exult01bg.sav") == 0);
	CHECK(run("save/*.sav", 0, out, sizeof out) == 0);
	CHECK(strcmp(out, "save/a[1].sav save/exult00bg.sav save/exult01bg.sav save/exult10si.sav") == 0);
	CHECK(run("save/.*.sav", 0, out, sizeof out) == 0);
	CHECK(strcmp(out, "save/.hidden.sav") == 0);
	CHECK(run("save/exult0?bg.sav", 0, out, sizeof out) == 0);
	CHECK(strcmp(out, "save/exult00bg.sav save/exult01bg.sav") == 0);
	CHECK(run("save/exult[!0]*.sav", 0, out, sizeof out) == 0);
	CHECK(strcmp(out, "save/exult10si.sav") == 0);
	CHECK(run("save/exult[0-0][1-9]bg.sav", 0, out, sizeof out) == 0);
	CHECK(strcmp(out, "save/exult01bg.sav") == 0);
	CHECK(run("save/a\\[1\\].sav", 0, out, sizeof out) == 0);
	CHECK(strcmp(out, "save/a[1].sav") == 0);
	CHECK(run("save/*.png", 0, out, sizeof out) == GLOB_NOMATCH);
	CHECK(run("save/*.png", GLOB_NOCHECK, out, sizeof out) == 0);
	CHECK(strcmp(out, "save/*.png") == 0);
	CHECK(run("sa*/exult00bg.sav", 0, out, sizeof out) == GLOB_NOMATCH);
	CHECK(run("save/readme.txt", 0, out, sizeof out) == 0);
	CHECK(strcmp(out, "save/readme.txt") == 0);
	CHECK(run("save/missing.txt", 0, out, sizeof out) == GLOB_NOMATCH);
	CHECK(run("nodir/*.sav", 0, out, sizeof out) == GLOB_NOMATCH);
	CHECK(run("nodir/*.sav", GLOB_ERR, out, sizeof out) == GLOB_ABORTED);
	CHECK(run("sav?", GLOB_MARK, out, sizeof out) == 0);
	CHECK(strcmp(out, "save/") == 0);

	/* GLOB_DOOFFS and GLOB_APPEND. */
	char p[512];
	glob_t g;
	g.gl_offs = 2;
	snprintf(p, sizeof p, "%s/save/*bg.sav", top);
	CHECK(glob(p, GLOB_DOOFFS, NULL, &g) == 0);
	CHECK(g.gl_pathc == 2 && g.gl_pathv[0] == NULL && g.gl_pathv[1] == NULL);
	snprintf(p, sizeof p, "%s/save/*si.sav", top);
	CHECK(glob(p, GLOB_DOOFFS | GLOB_APPEND, NULL, &g) == 0);
	CHECK(g.gl_pathc == 3 && strstr(g.gl_pathv[4], "exult10si.sav") && g.gl_pathv[5] == NULL);
	globfree(&g);

	char cmd[600];
	snprintf(cmd, sizeof cmd, "rm -rf '%s'", top);
	if (system(cmd) != 0)
		failures++;
	if (failures) {
		fprintf(stderr, "glob_test: %d failure(s)\n", failures);
		return 1;
	}
	printf("glob_test: all checks passed\n");
	return 0;
}
