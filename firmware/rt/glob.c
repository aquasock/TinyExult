/* SPDX-License-Identifier: GPL-3.0-only
 *
 * glob() and globfree() for the runtime: newlib declares them (glob.h) and
 * implements neither.  Exult lists its saves and mods with them
 * (files/listfiles.cc).
 *
 * Only the last path component may hold a pattern: '*', '?' and bracket
 * expressions ('[abc]', '[a-z]', '[!x]').  '\' quotes the next character as
 * the header in use defines it: POSIX's (glibc's) quotes unless GLOB_NOESCAPE
 * is given, newlib's older BSD header has no GLOB_NOESCAPE and quotes only
 * when GLOB_QUOTE is given; newlib's GLOB_ABEND stands for GLOB_ABORTED.  The directory part is opened as
 * written, through opendir and readdir, so it works on /card and /ram alike.
 * A pattern in an earlier component is refused with GLOB_NOMATCH, never
 * matched against itself.  Names beginning with '.' match only a pattern that
 * begins with '.', as POSIX requires.  Matching is case-sensitive.
 *
 * Results are sorted unless GLOB_NOSORT is given; GLOB_APPEND, GLOB_DOOFFS,
 * GLOB_MARK and GLOB_NOCHECK are honoured, GLOB_ERR stops at a directory
 * that cannot be opened, and errfunc is called for it.
 */
#include <dirent.h>
#include <errno.h>
#include <glob.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

#ifndef GLOB_ABORTED
#define GLOB_ABORTED GLOB_ABEND
#endif
#ifdef GLOB_NOESCAPE
#define NO_ESCAPE(flags) (((flags) & GLOB_NOESCAPE) != 0)
#else
#define NO_ESCAPE(flags) (((flags) & GLOB_QUOTE) == 0)
#endif

/* Does name match pattern (one path component, no '/')?  Bracket and
 * escape handling as fnmatch(3) without FNM_PATHNAME's slash rules. */
static int match(const char *p, const char *n, int noescape)
{
	for (;;) {
		char c = *p++;
		switch (c) {
		case '\0':
			return *n == '\0';
		case '?':
			if (*n == '\0')
				return 0;
			n++;
			break;
		case '*':
			while (*p == '*')
				p++;
			if (*p == '\0')
				return 1;
			for (; *n; n++)
				if (match(p, n, noescape))
					return 1;
			return 0;
		case '[': {
			const char *q = p;
			int negate = 0, ok = 0;
			if (*q == '!' || *q == '^') {
				negate = 1;
				q++;
			}
			/* A ']' first in the set is a member. */
			int first = 1;
			while (*q && (first || *q != ']')) {
				char lo = *q++;
				if (lo == '\\' && !noescape && *q)
					lo = *q++;
				char hi = lo;
				if (*q == '-' && q[1] && q[1] != ']') {
					hi = q[1];
					q += 2;
					if (hi == '\\' && !noescape && *q)
						hi = *q++;
				}
				if (*n && (unsigned char)lo <= (unsigned char)*n &&
				    (unsigned char)*n <= (unsigned char)hi)
					ok = 1;
				first = 0;
			}
			if (*q != ']') {
				/* No closing bracket: '[' is an ordinary character. */
				if (*n != '[')
					return 0;
				n++;
				break;
			}
			if (*n == '\0' || ok == negate)
				return 0;
			n++;
			p = q + 1;
			break;
		}
		case '\\':
			if (!noescape && *p)
				c = *p++;
			/* fall through */
		default:
			if (*n != c)
				return 0;
			n++;
			break;
		}
	}
}

static int has_magic(const char *s, size_t len, int noescape)
{
	for (size_t i = 0; i < len; i++) {
		if (s[i] == '\\' && !noescape) {
			i++;
			continue;
		}
		if (s[i] == '*' || s[i] == '?' || s[i] == '[')
			return 1;
	}
	return 0;
}

static int add(glob_t *g, size_t offs, const char *path, int mark)
{
	size_t len = strlen(path);
	int dir = 0;
	if (mark) {
		struct stat st;
		dir = stat(path, &st) == 0 && S_ISDIR(st.st_mode);
	}
	char *copy = malloc(len + 2);
	if (!copy)
		return GLOB_NOSPACE;
	memcpy(copy, path, len);
	if (dir)
		copy[len++] = '/';
	copy[len] = '\0';
	char **v = realloc(g->gl_pathv, (offs + g->gl_pathc + 2) * sizeof *v);
	if (!v) {
		free(copy);
		return GLOB_NOSPACE;
	}
	g->gl_pathv = v;
	v[offs + g->gl_pathc++] = copy;
	v[offs + g->gl_pathc] = NULL;
	return 0;
}

static int cmp(const void *a, const void *b)
{
	return strcmp(*(char *const *)a, *(char *const *)b);
}

static int glob_impl(const char *pattern, int flags, int (*errfunc)(const char *, int), glob_t *g);

/* A failed call that appended nothing leaves no array behind: callers such as
 * Exult's listfiles.cc call globfree only after a success. */
int glob(const char *pattern, int flags, int (*errfunc)(const char *, int), glob_t *g)
{
	int rc = glob_impl(pattern, flags, errfunc, g);
	if (rc != 0 && !(flags & GLOB_APPEND) && g->gl_pathc == 0) {
		free(g->gl_pathv);
		g->gl_pathv = NULL;
	}
	return rc;
}

static int glob_impl(const char *pattern, int flags, int (*errfunc)(const char *, int), glob_t *g)
{
	const int noescape = NO_ESCAPE(flags);
	/* gl_offs is the caller's only with GLOB_DOOFFS; globfree reads it, so
	 * it is cleared otherwise, as glibc does (Exult's glob_t is not
	 * initialised). */
	if (!(flags & GLOB_DOOFFS))
		g->gl_offs = 0;
	const size_t offs = g->gl_offs;

	if (!(flags & GLOB_APPEND)) {
		g->gl_pathc = 0;
		g->gl_pathv = calloc(offs + 1, sizeof *g->gl_pathv);
		if (!g->gl_pathv)
			return GLOB_NOSPACE;
	}
	const size_t old = (size_t)g->gl_pathc;

	const char *slash = strrchr(pattern, '/');
	const char *base = slash ? slash + 1 : pattern;
	size_t dlen = slash ? (size_t)(slash - pattern) : 0;
	int rc = 0;

	if (has_magic(pattern, dlen, noescape)) {
		rc = GLOB_NOMATCH;
	} else if (!has_magic(base, strlen(base), noescape)) {
		/* No pattern: the path itself, its escapes removed, if it exists. */
		size_t len = strlen(pattern);
		char *plain = malloc(len + 1), *w = plain;
		if (!plain)
			return GLOB_NOSPACE;
		for (const char *r = pattern; *r; r++) {
			if (*r == '\\' && !noescape && r[1])
				r++;
			*w++ = *r;
		}
		*w = '\0';
		struct stat st;
		if (stat(plain, &st) == 0)
			rc = add(g, offs, plain, flags & GLOB_MARK);
		free(plain);
	} else {
		char *dir = malloc(dlen + 2);
		if (!dir)
			return GLOB_NOSPACE;
		if (slash) {
			memcpy(dir, pattern, dlen);
			dir[dlen] = '\0';
			if (dlen == 0)
				strcpy(dir, "/");
		} else {
			strcpy(dir, ".");
		}
		DIR *d = opendir(dir);
		if (!d) {
			if ((errfunc && errfunc(dir, errno)) || (flags & GLOB_ERR))
				rc = GLOB_ABORTED;
		} else {
			struct dirent *e;
			while (rc == 0 && (e = readdir(d)) != NULL) {
				if (e->d_name[0] == '.' && base[0] != '.')
					continue;
				if (!match(base, e->d_name, noescape))
					continue;
				size_t nlen = strlen(e->d_name);
				char *path = malloc(dlen + nlen + 2);
				if (!path) {
					rc = GLOB_NOSPACE;
					break;
				}
				if (slash) {
					memcpy(path, pattern, dlen + 1);
					memcpy(path + dlen + 1, e->d_name, nlen + 1);
				} else {
					memcpy(path, e->d_name, nlen + 1);
				}
				rc = add(g, offs, path, flags & GLOB_MARK);
				free(path);
			}
			closedir(d);
		}
		free(dir);
	}
	if (rc)
		return rc;
	if ((size_t)g->gl_pathc == old) {
		if (!(flags & GLOB_NOCHECK))
			return GLOB_NOMATCH;
		rc = add(g, offs, pattern, 0);
		if (rc)
			return rc;
	}
	if (!(flags & GLOB_NOSORT))
		qsort(g->gl_pathv + offs + old, (size_t)g->gl_pathc - old, sizeof *g->gl_pathv, cmp);
	return 0;
}

void globfree(glob_t *g)
{
	if (!g->gl_pathv)
		return;
	size_t offs = g->gl_offs;
	for (size_t i = 0; i < (size_t)g->gl_pathc; i++)
		free(g->gl_pathv[offs + i]);
	free(g->gl_pathv);
	g->gl_pathv = NULL;
	g->gl_pathc = 0;
}
