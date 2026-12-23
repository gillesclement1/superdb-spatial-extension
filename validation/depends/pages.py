"""The "Library:" paragraph of every page of the book names the files of lib/ that its examples need: each file it
names with all the files that file needs (lib/DEPENDS), geo-types.spq included since 2.0.  With README, the column
"Needs" of its table of lib/ is the list of lib/DEPENDS, file for file (a note in parentheses aside).
usage: python3 -I validation/depends/pages.py lib doc/book-spatial/src [README.md]   (exit 1 and the differences)"""
import glob
import os
import re
import sys

lib, src = sys.argv[1], sys.argv[2]
dep = {}
for line in open(os.path.join(lib, "DEPENDS")):
    if line.startswith("#") or ":" not in line:
        continue
    k, v = line.split(":", 1)
    dep[k.strip()] = v.split()


def closure(files):
    s = set(files)
    todo = list(files)
    while todo:
        for d in dep.get(todo.pop(), []):
            if d not in s:
                s.add(d)
                todo.append(d)
    return s


bad = 0
for page in sorted(glob.glob(os.path.join(src, "**", "*.md"), recursive=True)):
    if os.sep + "lib" + os.sep in page:
        continue
    for m in re.finditer(r"Library:(.*?)(?:\n\n|$)", open(page).read(), re.S):
        named = re.findall(r"`([a-z0-9-]+\.spq)`", m.group(1))
        if named and "geo-types.spq" not in named and "geo-types.spq" in closure(named):
            print(f"{os.path.relpath(page, src)}: Library: does not name geo-types.spq ({', '.join(named)})")
            bad = 1
if len(sys.argv) > 3:
    for line in open(sys.argv[3]):
        m = re.match(r"^\| `([a-z0-9-]+\.spq)` \| .* \| ([^|]*) \|$", line.rstrip("\n"))
        if not m or m.group(1) not in dep:
            continue
        needs = re.findall(r"`([a-z0-9-]+\.spq)`", re.sub(r"\(.*?\)", "", m.group(2)))
        if needs != dep[m.group(1)]:
            print(f"README.md: {m.group(1)} needs {', '.join(dep[m.group(1)]) or 'nothing'} (lib/DEPENDS), not {', '.join(needs) or 'nothing'}")
            bad = 1
sys.exit(bad)
