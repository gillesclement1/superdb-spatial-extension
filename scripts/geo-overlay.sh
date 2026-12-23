#!/bin/sh
# shellcheck disable=SC2086  # $I is split on purpose (super -I options)
# usage: sh geo-overlay.sh OP A B OUTPUT
# Polygon overlay in SuperSQL only (lib/geo-overlay.spq, then geo-build.sh next to this script for the rings),
# no native function, no GDAL:
#   OP      intersection     a ∩ b for every pair of polygons that meet          -> {a, b, geometry}
#           difference       a − (union of B) for every polygon a of A           -> {a, geometry}
#           union            union of all the polygons of A and B, dissolved     -> {geometry}
#           symdifference    (union of A) xor (union of B)                       -> {geometry}
#           difference-by-fid  a − (the polygons of B with the same fid), every a   -> {a, geometry}
#           (polygons of A that share a fid are united: difference A - is the union of A by fid)
#           even-odd           the faces each a goes around an odd number of times    -> {a, geometry}
#                              (with GEO_SEGMENTS=1: ST_MakeValid, scripts/geo-makevalid.sh)
#   A, B    {fid, geometry (Polygon or MultiPolygon, degrees)}, any format super reads; B may be - (no B: union of A
#           alone, a dissolve; A − nothing)
#   OUTPUT  BSUP; geometry a MultiPolygon in degrees, on the 1e-7 degree grid, in the form of the input (GeoJSON when
#           a geometry of A or B is GeoJSON, else typed); results that come out empty get no row.  A geometry of A or B
#           that is not a valid Polygon or MultiPolygon (null, another kind, not a geometry, an error stored in a typed
#           layer) is left out of the overlay and gives, after the results, the row {a: its fid, geometry: the error}
#           ({b: its fid, …} for B)
# Snap rounding then classification by sides: see geo-overlay.spq.  The steps are queries on a throwaway database.
# SuperDB binary: $SUPER, else super on the PATH (any build).  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there; GEO_TIMES=1 prints the time of each step.  GEO_SEGMENTS=1: A is directed
# segments {l, f, x1, y1, x2, y2} on the grid (cycles whose positive winding is the polygon, as geo-buffer.sh makes), B -.
set -eu
. "$(dirname "$0")/geo-lib.sh"
geo_libs geo-overlay geo-area
[ $# -eq 4 ] || { echo "usage: geo-overlay.sh intersection|difference|difference-by-fid|even-odd|union|symdifference A B OUTPUT" >&2; exit 2; }
OP=$1 A=$2 B=$3 O=$4
case $OP in intersection|difference|difference-by-fid|even-odd|union|symdifference) ;; *) echo "geo-overlay: unknown operation $OP" >&2; exit 2 ;; esac
geo_work
# the output in the form of the input (GEO_SEGMENTS: none, typed)
if [ -n "${GEO_SEGMENTS:-}" ]; then GF=typed; elif [ "$B" = - ]; then geo_form "$A"; else geo_form "$A" "$B"; fi
# the rows that are not valid polygons: left out, given at the end (geo_bad)
: > "$T/obad.bsup"
if [ -z "${GEO_SEGMENTS:-}" ]; then
  geo_bad "$A" "$T/obad.bsup" a area
  if [ "$B" != - ]; then
    # those of A, then those of B
    mv "$T/obad.bsup" "$T/obad.a.bsup"; geo_bad "$B" "$T/obad.b.bsup" b area
    run -o "$T/obad.bsup" -c "fork ( from '$T/obad.a.bsup' | values {g:0, r:this} ) ( from '$T/obad.b.bsup' | values {g:1, r:this} )
                                | sort g, r | values r"
  fi
  run -o "$T/A.bsup" -c "values {fid, geometry} | where not is_error(geometry) and geometry is not null
                           and not is_error(_gt_in(geometry)) and _gt_is_area(_gt_in(geometry))" "$A"
  A=$T/A.bsup
  if [ "$B" != - ]; then
    run -o "$T/B.bsup" -c "values {fid, geometry} | where not is_error(geometry) and geometry is not null
                             and not is_error(_gt_in(geometry)) and _gt_is_area(_gt_in(geometry))" "$B"
    B=$T/B.bsup
  fi
fi
nb=$(run -f line -c "count()" "$T/obad.bsup")
L=$T/lake; rm -rf "$L"
"$S" db init -q "$L"
for t in "sid geo_oseg" "key geo_ocell" "hx geo_ohot" "pid geo_opiece" "did geo_odseg" "did geo_onet" "did geo_oside" \
         "did geo_oclass" "key geo_bands" "fid geo_boxes"; do
  "$S" db -attach "$L" create -q -orderby $t
done
# GEO_TIMES=1: the time of each step on stderr
t0=$(date +%s)
q() {
  "$S" db -attach "$L" $I -o /dev/null -c "$1" < /dev/null
  [ -z "${GEO_TIMES:-}" ] || { t=$(date +%s); echo "geo-overlay: $((t - t0)) s  $1" >&2; t0=$t; }
}
# 1. segments of both layers, interior on the left
if [ -n "${GEO_SEGMENTS:-}" ]; then
  # A: the segments themselves {l, f, x1, y1, x2, y2} (1e-7 degree grid, directed: the buffer's cycles)
  "$S" -o "$T/seg.bsup" -c "values {l, f, x1, y1, x2, y2} | count {...this, sid}" "$A"
elif [ "$B" = - ]; then
  "$S" $I -o "$T/seg.bsup" -c "values {layer:'a', fid, geometry} | geo_overlay_segments" "$A"
else
  "$S" -o "$T/ab.bsup" -c "fork (from '$A' | values {layer:'a', fid, geometry}) (from '$B' | values {layer:'b', fid, geometry})"
  "$S" $I -o "$T/seg.bsup" -c "geo_overlay_segments" "$T/ab.bsup"
fi
n=$("$S" -f line -c "count()" "$T/seg.bsup")
if [ -z "$n" ] || [ "$n" = 0 ]; then
  # nothing to overlay: the invalid rows alone, else an error
  [ -n "$nb" ] && [ "$nb" != 0 ] || { echo "geo-overlay: no segment" >&2; exit 1; }
  run -o "$O" -c "pass" "$T/obad.bsup"
  echo "geo-overlay: $OP, no segment, $nb invalid rows" >&2
  exit 0
fi
"$S" db -attach "$L" load -q -use geo_oseg "$T/seg.bsup"
q "geo_overlay_cells | load geo_ocell"
# 2-3. hot pixels, then the snapped pieces
q "geo_overlay_hot | load geo_ohot"
q "geo_overlay_pieces | load geo_opiece"
# 4. distinct segments, net counts, and on which side of each one every nearby polygon lies
q "geo_overlay_distinct | load geo_odseg"
q "geo_overlay_net | load geo_onet"
q "geo_overlay_edges | _geo_bands | load geo_bands"
q "geo_overlay_edges | _geo_edge_boxes | load geo_boxes"
q "geo_overlay_sides 'a' | load geo_oside"
[ "$B" = - ] || q "geo_overlay_sides 'b' | load geo_oside"
q "geo_overlay_classify | load geo_oclass"
# 5. the result's boundary, then the rings
F=$(echo "$OP" | tr - _)
"$S" db -attach "$L" $I -o "$T/res.bsup" -c "geo_overlay_$F" < /dev/null
m=$("$S" -f line -c "count()" "$T/res.bsup")
if [ -z "$m" ] || [ "$m" = 0 ]; then
  run -o "$O" -c "pass" "$T/obad.bsup"
else
  [ -z "${GEO_TIMES:-}" ] || { t=$(date +%s); echo "geo-overlay: $((t - t0)) s  geo_overlay_$F" >&2; t0=$t; }
  geo_sub geo-build.sh -dissolve "$T/res.bsup" "$T/poly.bsup"
  [ -z "${GEO_TIMES:-}" ] || { t=$(date +%s); echo "geo-overlay: $((t - t0)) s  rings (geo-build.sh)" >&2; t0=$t; }
  case $OP in
    intersection) f="values {a:g.a, b:g.b, geometry} | sort a, b" ;;
    difference|difference-by-fid|even-odd) f="values {a:g, geometry} | sort a" ;;
    *) f="values {geometry}" ;;
  esac
  geo_emit "$f" "$T/ores.bsup" "$T/poly.bsup"
  # the results in their order, then the invalid rows
  run -o "$O" -c "fork ( from '$T/ores.bsup' | count {r:this, k} | values {g:0, k, r} )
                       ( from '$T/obad.bsup' | count {r:this, k} | values {g:1, k, r} )
                  | sort g, k | values r"
fi
h=$("$S" db -attach "$L" -f line -c "from geo_ohot | count()")
echo "geo-overlay: $OP, $n segments, $h hot pixels, ${m:-0} boundary segments" >&2
