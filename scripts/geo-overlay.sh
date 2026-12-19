#!/bin/sh
# shellcheck disable=SC2086  # $I is split on purpose (super -I options)
# usage: sh geo-overlay.sh OP A B OUTPUT
# Polygon overlay in SuperSQL only (lib/geo-overlay.spq, then geo-build.sh next to this script for the rings),
# no native function, no GDAL:
#   OP      intersection     a ∩ b for every pair of polygons that meet          -> {a, b, geometry}
#           difference       a − (union of B) for every polygon a of A           -> {a, geometry}
#           union            union of all the polygons of A and B, dissolved     -> {geometry}
#           symdifference    (union of A) xor (union of B)                       -> {geometry}
#   A, B    {fid, geometry (Polygon or MultiPolygon, degrees)}, any format super reads; B may be - (no B: union of A
#           alone, a dissolve; A − nothing)
#   OUTPUT  BSUP; geometry a MultiPolygon in degrees, on the 1e-7 degree grid; results that come out empty get no row
# Snap rounding then classification by sides: see geo-overlay.spq.  The steps are queries on a throwaway lake.
# SuperDB binary: $SUPER, else super on the PATH (any build).  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there; GEO_TIMES=1 prints the time of each step.
set -eu
H=$(cd "$(dirname "$0")" && pwd)
S=${SUPER:-super}
P=${GEO_LIB:-$(cd "$H/../lib" && pwd)}
I="-I $P/geo.spq -I $P/geo-rel.spq -I $P/geo-aire.spq -I $P/geo-build.spq -I $P/geo-overlay.spq"
[ $# -eq 4 ] || { echo "usage: geo-overlay.sh intersection|difference|union|symdifference A B OUTPUT" >&2; exit 2; }
OP=$1 A=$2 B=$3 O=$4
case $OP in intersection|difference|union|symdifference) ;; *) echo "geo-overlay: unknown operation $OP" >&2; exit 2 ;; esac
T=${GEO_WORK:-$(mktemp -d)}; [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
mkdir -p "$T"; L=$T/lake; rm -rf "$L"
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
if [ "$B" = - ]; then
  "$S" $I -o "$T/seg.bsup" -c "values {layer:'a', fid, geometry} | geo_overlay_segments" "$A"
else
  "$S" -o "$T/ab.bsup" -c "fork (from '$A' | values {layer:'a', fid, geometry}) (from '$B' | values {layer:'b', fid, geometry})"
  "$S" $I -o "$T/seg.bsup" -c "geo_overlay_segments" "$T/ab.bsup"
fi
n=$("$S" -f line -c "count()" "$T/seg.bsup")
[ -n "$n" ] && [ "$n" != 0 ] || { echo "geo-overlay: no segment" >&2; exit 1; }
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
"$S" db -attach "$L" $I -o "$T/res.bsup" -c "geo_overlay_$OP" < /dev/null
m=$("$S" -f line -c "count()" "$T/res.bsup")
if [ -z "$m" ] || [ "$m" = 0 ]; then
  : > "$O"
else
  [ -z "${GEO_TIMES:-}" ] || { t=$(date +%s); echo "geo-overlay: $((t - t0)) s  geo_overlay_$OP" >&2; t0=$t; }
  SUPER=$S GEO_LIB=$P GEO_WORK=$T/rings sh "$H/geo-build.sh" -dissolve "$T/res.bsup" "$T/poly.bsup"
  [ -z "${GEO_TIMES:-}" ] || { t=$(date +%s); echo "geo-overlay: $((t - t0)) s  rings (geo-build.sh)" >&2; t0=$t; }
  case $OP in
    intersection) f="values {a:g.a, b:g.b, geometry} | sort a, b" ;;
    difference) f="values {a:g, geometry} | sort a" ;;
    *) f="values {geometry}" ;;
  esac
  "$S" -o "$O" -c "$f" "$T/poly.bsup"
fi
h=$("$S" db -attach "$L" -f line -c "from geo_ohot | count()")
echo "geo-overlay: $OP, $n segments, $h hot pixels, ${m:-0} boundary segments" >&2
