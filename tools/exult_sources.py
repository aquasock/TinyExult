#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""List the C and C++ sources of Exult's `exult` program from its automake files.

    tools/exult_sources.py EXULT_SRC_DIR

Prints one path per line, relative to EXULT_SRC_DIR: the top Makefile.am's
EXULTSOURCES and the *_SOURCES of every convenience library in EXULTLIBS
(Android's left out).  Automake conditionals are ignored, so a source listed
under any branch is printed; firmware/apps/exult/Makefile drops the ones this
port does not build.  Headers and other files are not printed.
"""
import os
import re
import sys


def variables(path):
    """name -> list of words, for every `name = ...` (and +=) in an automake file."""
    text = open(path).read().replace("\\\n", " ")
    out = {}
    for line in text.split("\n"):
        m = re.match(r"^([A-Za-z0-9_]+)\s*(\+?=)\s*(.*)$", line)
        if not m:
            continue
        words = m.group(3).split()
        if m.group(2) == "+=":
            out.setdefault(m.group(1), []).extend(words)
        else:
            out[m.group(1)] = out.get(m.group(1), []) + words if m.group(1) in out else words
    return out


def expand(words, env, depth=0):
    res = []
    for w in words:
        m = re.fullmatch(r"\$\(([A-Za-z0-9_]+)\)", w)
        if m and depth < 8:
            res += expand(env.get(m.group(1), []), env, depth + 1)
        else:
            res.append(w)
    return res


def main():
    top = sys.argv[1]
    env = variables(os.path.join(top, "Makefile.am"))
    srcs = expand(env["EXULTSOURCES"], env)
    for lib in expand(env["EXULTLIBS"], env):
        if not lib.endswith(".la") or "android" in lib:
            continue
        d, name = os.path.split(lib)
        sub = variables(os.path.join(top, d, "Makefile.am"))
        key = name[:-3].replace(".", "_").replace("-", "_") + "_la_SOURCES"
        if key not in sub:
            sys.exit(f"{d}/Makefile.am has no {key}")
        srcs += [os.path.join(d, s) for s in expand(sub[key], sub)]
    seen = set()
    for s in srcs:
        s = os.path.normpath(s)
        if s.endswith((".cc", ".cpp", ".c")) and s not in seen:
            seen.add(s)
            print(s)


if __name__ == "__main__":
    main()
