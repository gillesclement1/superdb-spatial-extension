#!/bin/sh
# usage: sh geo-concavehull.sh R INPUT OUTPUT
# Concave hulls in SuperSQL only (lib/geo-concave.spq, then geo-build.sh next to this script), PostGIS
# ST_ConcaveHull(geom, R) (GEOS's algorithm, no holes): the Delaunay triangles of each feature's positions, eroded from
# the border while the border edges are longer than R (max - min) + min.  R = 1: the convex hull.
#   INPUT   {fid, geometry (any type, degrees)}, any format super reads
#   OUTPUT  BSUP {fid, geometry}: a MultiPolygon on the 1e-7 degree grid; a LineString or Point when the positions
#           are aligned or fewer than 3
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there; GEO_CONCAVE_K neighbours per position (default 24).
set -eu
H=$(cd "$(dirname "$0")" && pwd)
S=${SUPER:-super}
P=${GEO_LIB:-$(cd "$H/../lib" && pwd)}
[ $# -eq 3 ] || { echo "usage: geo-concavehull.sh R INPUT OUTPUT" >&2; exit 2; }
R=$1 A=$2 O=$3
K=${GEO_CONCAVE_K:-24}
T=${GEO_WORK:-$(mktemp -d)}; [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
mkdir -p "$T"
L="-I $P/geo.spq -I $P/geo-rel.spq -I $P/st.spq -I $P/st-extra.spq -I $P/geo-hull.spq -I $P/geo-concave.spq"
# shellcheck disable=SC2086
run() { "$S" $L "$@"; }
run -o "$T/in.bsup" -c "values {fid, geometry}" "$A"
# the triangulations; the gaps of those not proven filled
run -o "$T/t0.bsup" -c "geo_concave_start $K, ($R)::float64" "$T/in.bsup"
run -o "$T/t.bsup" -c "fork ( where ok or n < 3 ) ( where not ok and n >= 3 | geo_concave_fill ($R)::float64 )" "$T/t0.bsup"
# erosion, eight rounds a pass, until nothing changes
i=0
while n=$(run -f line -c "where not done | count()" "$T/t.bsup") && [ -n "$n" ] && [ "$n" != 0 ]; do
  run -o "$T/t2.bsup" -c "geo_concave_rounds" "$T/t.bsup"; mv "$T/t2.bsup" "$T/t.bsup"
  i=$((i + 1)); [ "$i" -lt 1000 ] || { echo "geo-concavehull: no end to the erosion" >&2; exit 1; }
done
# the border -> polygons; the features without a triangulation: their convex hull, or an error
run -o "$T/seg.bsup" -c "geo_concave_segments" "$T/t.bsup"
: > "$T/poly.bsup"
n=$(run -f line -c "count()" "$T/seg.bsup")
if [ -n "$n" ] && [ "$n" != 0 ]; then
  SUPER=$S GEO_LIB=$P GEO_WORK=$T/build sh "$H/geo-build.sh" "$T/seg.bsup" "$T/poly.bsup"
fi
run -o "$T/res.bsup" -c "values {fid:g, p:geometry}" "$T/poly.bsup"
run -o "$T/bad.bsup" -c "where not ok | values {fid, bad:true}" "$T/t.bsup"
run -o "$O" -c "aggregate p:=any(p) filter (p is not null), bad:=count() filter (bad is not null),
                          g:=any(geometry) filter (geometry is not null) by fid
  | values {fid, geometry:p is not null ? p
                        : (bad > 0 and st_geometrytype(st_convexhull(g)) == 'ST_Polygon')
                          ? error({message:'geo-concavehull: triangulation not proven', on:fid})
                        : st_convexhull(g)}
  | sort fid" "$T/res.bsup" "$T/bad.bsup" "$T/in.bsup"
