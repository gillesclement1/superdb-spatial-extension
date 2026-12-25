#!/bin/sh
# usage: sh validation/run-all.sh   (exit 1 at the first failure; about 10 minutes)
# Every check of the extension, in order: lib/DEPENDS current, the scripts in the book equal to scripts/ and lib/,
# every example of the book, then the checks against GEOS and against all the pairs (validation/*/validate.sh).
# Needs: super on the PATH or $SUPER; Go (the book's runner); python3; geosop and GDAL built with SpatiaLite.
set -eu
export LC_ALL=C
cd "$(dirname "$0")/.."
X=$(mktemp -d); trap 'rm -rf "$X"' EXIT
step() { printf '%-28s' "$1"; }
step "lib/DEPENDS"
python3 -I validation/depends/depends.py lib | cmp -s - lib/DEPENDS || { echo "not current: python3 -I validation/depends/depends.py lib > lib/DEPENDS"; exit 1; }
echo ok
step "Library: of pages, README"
python3 -I validation/depends/pages.py lib doc/book-spatial/src README.md > "$X/pages.log" 2>&1 || { echo; cat "$X/pages.log"; exit 1; }
echo ok
step "parameters in subqueries"
python3 -I validation/params/check.py lib > "$X/params.log" 2>&1 || { echo; cat "$X/params.log"; exit 1; }
echo ok
step "diagrams up to date"
python3 -I doc/book-spatial/diagrams/make.py "$X/img" && for f in "$X"/img/*.svg; do cmp -s "$f" "doc/book-spatial/src/images/$(basename "$f")" || { echo; echo "$(basename "$f") differs: run python3 -I doc/book-spatial/diagrams/make.py"; exit 1; }; done
echo ok
step "copies in the book"
for f in lib/*.spq lib/DEPENDS scripts/*.sh; do
  cmp -s "$f" "doc/book-spatial/src/$f" || { echo "doc/book-spatial/src/$f differs from $f"; exit 1; }
done
echo ok
step "examples of the book"
(cd doc/book-spatial/runner && MDDIR=$PWD/../src go test -count=1 ./... > "$X/book.log" 2>&1) || { echo; tail -30 "$X/book.log"; exit 1; }
echo ok
step "tables: super db only"
sh validation/join/check.sh "$X" > "$X/join.log" 2>&1 || { echo; cat "$X/join.log"; exit 1; }
echo ok
step "st_* on unsupported input"
sh validation/errors/validate.sh > "$X/err.log" 2>&1 || { echo; tail -20 "$X/err.log"; exit 1; }
echo ok
step "areas, run after run"
sh validation/determinism/area.sh > "$X/deta.log" 2>&1 || { echo; tail -20 "$X/deta.log"; exit 1; }
echo ok
step "named types (pilot)"
sh validation/types/validate.sh > "$X/ty.log" 2>&1 || { echo; tail -20 "$X/ty.log"; exit 1; }
echo ok
step "named types (drivers)"
sh validation/types/drivers.sh > "$X/td.log" 2>&1 || { echo; grep -v '^geo-' "$X/td.log" | tail -20; exit 1; }
echo ok
step "fixed defects"
sh validation/fixes/validate.sh > "$X/fix.log" 2>&1 || { echo; tail -20 "$X/fix.log"; exit 1; }
echo ok
step "stored bbox"
sh validation/bbox/validate.sh > "$X/bbox.log" 2>&1 || { echo; tail -20 "$X/bbox.log"; exit 1; }
echo ok
step "knn, clusters"
sh validation/knn/validate.sh > "$X/knn.log" 2>&1 || { echo; tail -20 "$X/knn.log"; exit 1; }
echo ok
step "spatial statistics vs R"
sh validation/geostat/validate.sh > "$X/gs.log" 2>&1 || { echo; cat "$X/gs.log"; exit 1; }
echo ok
step "spatial statistics vs R, 2"
sh validation/geostat/validate2.sh > "$X/gs2.log" 2>&1 || { echo; cat "$X/gs2.log"; exit 1; }
echo ok
step "spatial statistics vs R, 3"
sh validation/geostat/validate3.sh > "$X/gs3.log" 2>&1 || { echo; cat "$X/gs3.log"; exit 1; }
echo ok
step "statistics, run after run"
sh validation/geostat/determinism.sh "$X" > "$X/det.log" 2>&1 || { echo; cat "$X/det.log"; exit 1; }
echo ok
step "concave hulls vs GEOS"
python3 -I validation/concave/clouds.py 7 > "$X/c.jsonl"
sh validation/concave/validate.sh "$X/c.jsonl" "$X/cc" 0.2 > "$X/cc.log" 2>&1 || { echo; tail -20 "$X/cc.log"; exit 1; }
grep -q "equal to GEOS: 30 / 30" "$X/cc.log" || { echo; cat "$X/cc.log"; exit 1; }
echo ok
step "buffers vs GEOS"
sh validation/buffer/validate.sh validation/buffer/sample.jsonl "$X/b" 50 > "$X/b.log" 2>&1 || { echo; tail -20 "$X/b.log"; exit 1; }
awk '/^vs / && ($8 + 0 > 0.005 || $NF != 0) { bad = 1 } END { exit bad }' "$X/b.log" || { echo; cat "$X/b.log"; exit 1; }
echo ok
step "overlay vs GEOS"
sh validation/overlay/validate.sh validation/overlay/sample/a.json validation/overlay/sample/b.json "$X/ov" > "$X/ov.log" 2>&1 || { echo; tail -20 "$X/ov.log"; exit 1; }
awk '{ for (i = 1; i <= NF; i++) { if ($i == "valid" && $(i + 2) != 1) bad = 1; if ($i == "gap" && $(i + 2) + 0 > 20) bad = 1 } } END { exit bad }' "$X/ov.log" || { echo; cat "$X/ov.log"; exit 1; }
echo ok
