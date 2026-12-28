#!/usr/bin/env python3
"""Translate the text of the SVG figures copied from the English book into French.

The figures of doc/book-spatial are generated in English from downloaded data. partage.sh copies them into the
French book, then runs this script on the copies: it replaces the text of every <text>, <tspan>, <title> and <desc>
element, and every aria-label attribute, by its French version from svg_fr.tsv, next to this script. The English
figures are never touched.

Usage: python3 svg_fr.py DIR [--check]

DIR is searched recursively for *.svg files, which are rewritten in place. With --check, nothing is written.

A text that needs translating and has no entry in svg_fr.tsv is reported and the script exits with status 1, so a
figure regenerated in English cannot reach the French book unnoticed. A text needs an entry when it holds a letter
other than a unit (km, m, N) or a number with a decimal point or a thousands comma; integers and ranges of integers
pass as they are. French texts are longer than English ones: when adding entries, render the figure (for instance
with rsvg-convert) and shorten any text that runs past the frame or into its neighbour.
"""

import html
import pathlib
import re
import sys
import xml.dom.minidom

HERE = pathlib.Path(__file__).resolve().parent
TABLE = HERE / "svg_fr.tsv"

TEXT_RE = re.compile(r"(<(text|tspan|title|desc)\b([^>]*)>)([^<]*)(</\2>)")
ARIA_RE = re.compile(r'(aria-label=")([^"]*)(")')
UNITS = {"km", "m", "N"}


def norm(s):
    return " ".join(s.replace("\u00a0", " ").replace("\u202f", " ").split())


def french_spacing(s):
    """No-break spaces of French typography, as in the French book."""
    s = re.sub(r" (?=[:%])", "\u00a0", s)
    s = re.sub(r" (?=[;?!])", "\u202f", s)
    s = s.replace("« ", "«\u00a0").replace(" »", "\u00a0»")
    s = re.sub(r"(?<=\d) (?=\d{3}(?!\d))", "\u00a0", s)
    return s


def load_table():
    table = {}
    for n, line in enumerate(TABLE.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        if line.count("\t") != 1:
            sys.exit(f"{TABLE.name}:{n}: expected one tab")
        en, fr = line.split("\t")
        key = norm(en)
        if key in table:
            sys.exit(f"{TABLE.name}:{n}: duplicate entry: {en}")
        if fr == "=":
            table[key] = None
        else:
            table[key] = french_spacing(fr.replace("\\u00a0", "\u00a0"))
    return table


def needs_entry(s):
    words = re.findall(r"[^\W\d_]+", s)
    if any(w not in UNITS for w in words):
        return True
    return re.search(r"\d[.,]\d", s) is not None


def translate_file(path, table, missing, stats):
    svg = path.read_text(encoding="utf-8")

    def lookup(raw):
        text = html.unescape(raw)
        key = norm(text)
        if not key:
            return None
        local = f"{path.name}|{key}"
        if local in table:
            fr = table[local]
        elif key in table:
            fr = table[key]
        else:
            if needs_entry(key):
                missing.setdefault(key, set()).add(path.name)
            return None
        if fr is None:
            return None
        lead = text[: len(text) - len(text.lstrip())]
        trail = text[len(text.rstrip()):]
        stats["labels"] += 1
        return lead + fr + trail

    def on_text(m):
        fr = lookup(m.group(4))
        if fr is None:
            return m.group(0)
        return m.group(1) + html.escape(fr, quote=False) + m.group(5)

    def on_aria(m):
        fr = lookup(m.group(2))
        if fr is None:
            return m.group(0)
        return m.group(1) + html.escape(fr, quote=True) + m.group(3)

    out = ARIA_RE.sub(on_aria, TEXT_RE.sub(on_text, svg))
    xml.dom.minidom.parseString(out.encode("utf-8"))
    if out != svg:
        stats["files"] += 1
    return out


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv[1:]
    if len(args) != 1:
        sys.exit(__doc__)
    table = load_table()
    missing, stats = {}, {"files": 0, "labels": 0}
    files = sorted(pathlib.Path(args[0]).rglob("*.svg"))
    for path in files:
        out = translate_file(path, table, missing, stats)
        if not check:
            path.write_text(out, encoding="utf-8")
    print(f"svg_fr: {stats['labels']} texts translated in {stats['files']} of {len(files)} figures", file=sys.stderr)
    if missing:
        print(f"svg_fr: {len(missing)} English texts without a French entry in {TABLE.name}:", file=sys.stderr)
        for key, names in sorted(missing.items()):
            print(f"  {key}\t({', '.join(sorted(names))})", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
