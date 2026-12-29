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
#           that is not a valid Polygon or MultiPolygon (null or absent, another kind, not a geometry, an error stored in a typed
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
# the rows that are not valid polygons: left out, given at the end (geo_check)
: > "$T/obad.bsup"
if [ -z "${GEO_SEGMENTS:-}" ]; then
  geo_check "$A" "$T/A.bsup" "$T/obad.a.bsup" a area
  A=$T/A.bsup
  # (sorted by fid: the same order in both forms)
  run -o "$T/obad.bsup" -c "sort a" "$T/obad.a.bsup"
  if [ "$B" != - ]; then
    # those of A, then those of B
    geo_check "$B" "$T/B.bsup" "$T/obad.b.bsup" b area
    B=$T/B.bsup
    run -o "$T/obad.bsup" -c "fork ( from '$T/obad.a.bsup' | values {g:0, k:a, r:this} ) ( from '$T/obad.b.bsup' | values {g:1, k:b, r:this} )
                                | sort g, k | values r"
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
  "$S" $I -o "$T/seg.bsup" -c "values {layer:'a', fid, geometry} | spatial.overlay_segments" "$A"
else
  "$S" -o "$T/ab.bsup" -c "fork (from '$A' | values {layer:'a', fid, geometry}) (from '$B' | values {layer:'b', fid, geometry})"
  "$S" $I -o "$T/seg.bsup" -c "spatial.overlay_segments" "$T/ab.bsup"
fi
# a side without a segment (only invalid or empty geometries, or none): the overlay with the other side alone, so that
# no step runs on an empty side; intersection, and A minus B without A, give nothing
if [ -z "${GEO_SEGMENTS:-}" ] && [ "$B" != - ]; then
  sa=$(run -f line -c "where l == 'a' | count()" "$T/seg.bsup")
  sb=$(run -f line -c "where l == 'b' | count()" "$T/seg.bsup")
  if [ "${sb:-0}" = 0 ] || [ "${sa:-0}" = 0 ]; then
    case $OP in
      intersection) : > "$T/seg.bsup" ;;
      difference|difference-by-fid|even-odd) [ "${sa:-0}" = 0 ] && : > "$T/seg.bsup" ;;
      *) [ "${sa:-0}" = 0 ] && run -o "$T/seg.b.bsup" -c "values {...this, l:'a'}" "$T/seg.bsup" && mv "$T/seg.b.bsup" "$T/seg.bsup" ;;
    esac
    B=-
  fi
fi
n=$("$S" -f line -c "count()" "$T/seg.bsup")
if [ -z "$n" ] || [ "$n" = 0 ]; then
  # nothing to overlay: an empty result, then the invalid rows
  run -o "$O" -c "pass" "$T/obad.bsup"
  echo "geo-overlay: $OP, no segment, ${nb:-0} invalid rows" >&2
  exit 0
fi
"$S" db -attach "$L" load -q -use geo_oseg "$T/seg.bsup"
q "spatial.overlay_cells | load geo_ocell"
# 2-3. hot pixels, then the snapped pieces
q "spatial.overlay_hot | load geo_ohot"
q "spatial.overlay_pieces | load geo_opiece"
# 4. distinct segments, net counts, and on which side of each one every nearby polygon lies
q "spatial.overlay_distinct | load geo_odseg"
q "spatial.overlay_net | load geo_onet"
q "spatial.overlay_edges | spatial._geo_bands | load geo_bands"
q "spatial.overlay_edges | spatial._geo_edge_boxes | load geo_boxes"
q "spatial.overlay_sides 'a' | load geo_oside"
[ "$B" = - ] || q "spatial.overlay_sides 'b' | load geo_oside"
q "spatial.overlay_classify | load geo_oclass"
# 5. the result's boundary, then the rings
F=$(echo "$OP" | tr - _)
"$S" db -attach "$L" $I -o "$T/res.bsup" -c "spatial.overlay_$F" < /dev/null
m=$("$S" -f line -c "count()" "$T/res.bsup")
if [ -z "$m" ] || [ "$m" = 0 ]; then
  run -o "$O" -c "pass" "$T/obad.bsup"
else
  [ -z "${GEO_TIMES:-}" ] || { t=$(date +%s); echo "geo-overlay: $((t - t0)) s  spatial.overlay_$F" >&2; t0=$t; }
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
