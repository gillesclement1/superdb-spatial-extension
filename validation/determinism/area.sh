#!/bin/sh
# shellcheck disable=SC2086  # $L and $A are split on purpose
# usage: sh validation/determinism/area.sh [RUNS]   (exit 1 when two runs differ; RUNS 10 by default)
# The areas of intersections (spatial.intersection_area, spatial.area_shares), the lengths in polygons (spatial.length_in) and
# spatial.areas give the same bytes on every run.  Their floating-point sums follow joins and forks, whose order changes
# from run to run (under super db, the parallel plan also splits a collect that follows fork ... | sort into partial
# collects, one per branch): the library sorts the collected array, then sums pairwise (spatial._gs_fsum), never with the
# aggregate's sum.  Synthetic layers (no real data in the repository): A, a 12 x 12 grid of cells of 0.05 degree whose sides
# carry 24 jittered vertices each; B, a 9 x 9 grid of the same kind, shifted and larger; lines, the rows of B's
# cells' outer rings (MultiLineString, as geo-prepare_lines takes).  The defect showed in the atlas on regions x municipalities (2 outputs alternating).
set -eu
export LC_ALL=C
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
N=${1:-10}
L="-I validation/import.spq"
T=${KEEP:-$(mktemp -d)}; [ -n "${KEEP:-}" ] || trap 'rm -rf "$T"' EXIT
# a cell (i, j) of size s from (x0, y0): its ring, 24 vertices per side, moved by a fixed pseudo-random jitter
cells() {
  awk -v n="$1" -v s="$2" -v x0="$3" -v y0="$4" -v seed="$5" 'function jit() { seed = (seed * 16807) % 2147483647; return (seed / 2147483647 - 0.5) * s / 400 }
  BEGIN { m = 24; f = 0
    for (i = 0; i < n; i++) for (j = 0; j < n; j++) {
      f++; ax = x0 + i * s; ay = y0 + j * s; r = ""
      for (k = 0; k < m; k++) r = r sprintf("[%.9f,%.9f],", ax + k * s / m, ay + (k ? jit() : 0))
      for (k = 0; k < m; k++) r = r sprintf("[%.9f,%.9f],", ax + s + (k ? jit() : 0), ay + k * s / m)
      for (k = 0; k < m; k++) r = r sprintf("[%.9f,%.9f],", ax + s - k * s / m, ay + s + (k ? jit() : 0))
      for (k = 0; k < m; k++) r = r sprintf("[%.9f,%.9f],", ax + (k ? jit() : 0), ay + s - k * s / m)
      printf "{\"fid\":%d,\"geometry\":{\"type\":\"MultiPolygon\",\"coordinates\":[[[%s[%.9f,%.9f]]]]}}\n", f, r, ax, ay
    } }'
}
cells 12 0.05 -71.6 46.6 7 > "$T/a.json"
cells 9 0.07 -71.583 46.613 11 > "$T/b.json"
$S -j -c "values {fid, geometry:{type:'MultiLineString', coordinates:[geometry.coordinates[0][0]]}}" "$T/b.json" > "$T/l.json"
prepare() {  # LAKE LAYER-A OP-A LAYER-B
  $S db init -q "$1" > /dev/null
  for t in "eid geo_aedges" "key geo_acells" "key geo_bands" "fid geo_boxes" "a geo_across" "fid la" "fid lb"; do
    $S db -attach "$1" create -q -orderby $t
  done
  $S db -attach "$1" load -q -use la "$2"
  $S db -attach "$1" load -q -use lb "$4"
  $S db -attach "$1" $L -o /dev/null -c "from la | values {layer:'la', fid, geometry} | $3"
  $S db -attach "$1" $L -o /dev/null -c "from lb | values {layer:'lb', fid, geometry} | spatial.prepare_area"
  $S db -attach "$1" $L -o /dev/null -c "spatial.crossings 'la', 'lb' | load geo_across"
}
prepare "$T/p" "$T/a.json" spatial.prepare_area "$T/b.json"
prepare "$T/q" "$T/l.json" spatial.prepare_lines "$T/a.json"
bad=0
for k in $(seq 1 "$N"); do
  $S db -attach "$T/p" $L -s -c "spatial.intersection_area 'la', 'lb'" > "$T/i$k"
  $S db -attach "$T/p" $L -s -c "spatial.area_shares 'la', 'lb'" > "$T/s$k"
  $S db -attach "$T/q" $L -s -c "spatial.length_in 'la', 'lb'" > "$T/l$k"
  $S $L -s -c "values {pid:fid, geometry} | spatial.areas" "$T/a.json" > "$T/g$k"
  for f in i s l g; do cmp -s "$T/${f}1" "$T/$f$k" || { echo "run $k: $f differs from run 1"; bad=1; }; done
done
[ $bad -eq 0 ] || exit 1
echo "areas of intersections, shares, lengths in polygons, spatial.areas: $N runs, the same bytes ($(wc -l < "$T/i1" | tr -d ' ') pairs)"
