#!/bin/sh
# usage: sh validation/fixes/dp-recipe.sh LIB INPUT   (SUPER or super on the PATH)
# The recipe of the book's geo_simplify page, tolerance 0.1, on INPUT {fid, geometry}: the rebuilt rows (an invalid
# geometry: the error row of geo_dp_vertices, as it is), then the repair checks.  A step that fails stops the recipe.
set -eu
S=${SUPER:-super}
LIB=$1; IN=$2; W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
I="-I $LIB/geo-types.spq -I $LIB/geo.spq -I $LIB/geo-rel.spq -I $LIB/geo-simplify.spq"
"$S" db init -q $W/lakep
for t in "fid geo_dp_v" "fid geo_dp_deg" "fid geo_dp_ch" "c geo_dp_keep" "fid geo_dp_pts" "c geo_dp_drop" \
         "c geo_dp_lp" "key geo_dp_cel" "c st0"; do
  "$S" db -attach $W/lakep create -q -orderby $t
done
"$S" $I -o $W/v.bsup -c "values {fid, geometry} | geo_dp_vertices" $IN
"$S" db -attach $W/lakep load -q -use geo_dp_v $W/v.bsup
"$S" db -attach $W/lakep $I -o /dev/null -c "from geo_dp_v | geo_dp_degrees | load geo_dp_deg"
"$S" db -attach $W/lakep $I -o /dev/null -c "
  fork (from geo_dp_v | where not is_error(this)) (from geo_dp_deg)
  | join as {V, D} on V.X = D.X and V.Y = D.Y
  | values {...V, node:D.deg != 2}
  | geo_dp_chains | count {...this, c} | values {c, fr, ch} | load geo_dp_ch"
"$S" db -attach $W/lakep $I -o /dev/null -c "from geo_dp_ch | values {c, fr, coordinates:[unnest ch | values [x, y]]} | geo_dp_start | load st0"
r=0
while :; do
  n=$((r + 1))
  "$S" db -attach $W/lakep create -q -orderby c st$n
  "$S" db -attach $W/lakep $I -o /dev/null -c "from st$r | where not keep and not drop | geo_dp_round 0.1, false | load st$n" 2>/dev/null || break
  r=$n
done
"$S" db -attach $W/lakep -o /dev/null -c "fork $(for i in $(seq 0 $r); do printf '(from st%d | where keep) ' $i; done) | values {c, k} | load geo_dp_keep"
"$S" db -attach $W/lakep -o /dev/null -c "fork $(for i in $(seq 1 $r); do printf '(from st%d | where drop) ' $i; done)
  | values {c, s, e, k, u, v, su, sv, eu, ev} | load geo_dp_drop"
"$S" db -attach $W/lakep $I -o /dev/null -c "geo_dp_kept_points | load geo_dp_pts"
"$S" db -attach $W/lakep $I -s -c "geo_dp_rebuild | values is_error(this) ? this : {fid, geometry:geo_untyped(geometry)}"
OFFS="[$(seq -s, -f %.0f 0 4095 | sed 's/,$//')]"
"$S" db -attach $W/lakep $I -o /dev/null -c "geo_dp_segments | geo_dp_cells $OFFS | load geo_dp_cel"
"$S" db -attach $W/lakep $I -o /dev/null -c "geo_dp_loops | load geo_dp_lp"
echo "crossings: $("$S" db -attach $W/lakep $I -f line -c 'geo_dp_conflicts | aggregate count()')"
echo "swallowed: $("$S" db -attach $W/lakep $I -f line -c "geo_dp_swallow $OFFS | aggregate count()")"
