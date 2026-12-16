#!/usr/bin/env python3
"""Report compiler warnings in a build log that are absent from a baseline log.

usage: new-warnings.py <baseline.log> <candidate.log>
Exits 1 when the candidate has a warning the baseline does not.
"""

import re
import sys
from collections import Counter

WARNING = re.compile(r"^(?P<file>\S+?):\d+(?::\d+)?: warning: (?P<msg>.*)$")
TREE = re.compile(r"^.*?/(?:base|pr)/")
SOURCE = re.compile(r"^.*?(?=Modules/)")
TEMP = re.compile(r"\bD\.\d+")


def warnings(path):
    found = Counter()
    lines = {}
    with open(path, errors="replace") as log:
        for line in log:
            m = WARNING.match(line.rstrip("\n"))
            if not m:
                continue
            # Line numbers move with any edit; ccache can report a source under
            # either tree's relative path; GCC numbers its temporaries per build.
            path = m["file"]
            path = SOURCE.sub("", path) if "Modules/" in path else TREE.sub("<build>/", path)
            key = (path, TEMP.sub("D.N", m["msg"]))
            found[key] += 1
            lines.setdefault(key, line.rstrip("\n"))
    return found, lines


def main():
    base, _ = warnings(sys.argv[1])
    cand, lines = warnings(sys.argv[2])
    # Distinct warnings: an old header warning seen from more files is not new.
    new = set(cand) - set(base)
    print(f"distinct warnings: baseline {len(base)}, with import {len(cand)}, new {len(new)}")
    for key in sorted(new):
        print(f"::warning::new compiler warning: {lines[key]}")
    return 1 if new else 0


if __name__ == "__main__":
    sys.exit(main())
