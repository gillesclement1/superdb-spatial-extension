#!/bin/sh
# Copies into the French book the files it shares with the English one (maps, library, scripts, benchmark styles),
# before `mdbook build doc/book-spatial-fr`. The copies are not in git (.gitignore): the English book is their source.
# The text of the copied figures is then translated from outils/svg_fr.tsv; an English text missing from it stops here.
set -eu
cd "$(dirname "$0")"
rm -rf src/images src/lib src/scripts theme/benchmarks.css
cp -R ../book-spatial/src/images ../book-spatial/src/lib ../book-spatial/src/scripts src/
cp ../book-spatial/theme/benchmarks.css theme/
python3 outils/svg_fr.py src/images
