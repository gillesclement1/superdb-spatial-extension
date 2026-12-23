#!/bin/sh
# usage: sh geo-concavehull.sh R INPUT OUTPUT
# Concave hulls in SuperSQL only (lib/geo-concave.spq, then geo-build.sh next to this script), PostGIS
# ST_ConcaveHull(geom, R) (GEOS's algorithm, no holes): the Delaunay triangles of each feature's positions, eroded from
# the border while the border edges are longer than R (max - min) + min.  R = 1: the convex hull.
#   INPUT   {fid, geometry (any type, degrees)}, any format super reads
#   OUTPUT  BSUP {fid, geometry}: a MultiPolygon on the 1e-7 degree grid; a LineString or Point when the positions
#           are aligned or fewer than 3; in the form of the input (GeoJSON or typed); a geometry that is not valid (not
#           a geometry, an error stored in a typed layer): the row {fid, geometry: the error}
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there; GEO_CONCAVE_K neighbours per position (default 24).
set -eu
. "$(dirname "$0")/geo-lib.sh"
[ $# -eq 3 ] || { echo "usage: geo-concavehull.sh R INPUT OUTPUT" >&2; exit 2; }
R=$1 A=$2 O=$3
K=${GEO_CONCAVE_K:-24}
geo_work
geo_libs geo-concave
geo_form "$A"
# the invalid geometries (not geometries, errors stored in a typed layer): their row with the error, at the end
geo_bad "$A" "$T/inv.bsup"
run -o "$T/in.bsup" -c "values {fid, geometry} | where not is_error(geometry) and not is_error(_gt_in(geometry))" "$A"
# the triangulations; the gaps of those not proven filled
# (either form: the geometry typed, _gt_in; null, invalid or a GeometryCollection: no triangulation, the error below)
run -o "$T/t0.bsup" -c "values {fid, geometry:_gt_in(geometry)}
  | where not is_error(_st_tbad(geometry, geometry, false)) | geo_concave_start $K, ($R)::float64" "$T/in.bsup"
run -o "$T/t.bsup" -c "fork ( where ok or n < 3 ) ( where not ok and n >= 3 | geo_concave_fill ($R)::float64 )" "$T/t0.bsup"
# erosion, eight rounds a pass, until nothing changes
geo_repeat geo-concavehull 1000 "not done" "$T/t.bsup" "geo_concave_rounds"
# the border -> polygons; the features without a triangulation: their convex hull, or an error
run -o "$T/seg.bsup" -c "geo_concave_segments" "$T/t.bsup"
: > "$T/poly.bsup"
n=$(run -f line -c "count()" "$T/seg.bsup")
if [ -n "$n" ] && [ "$n" != 0 ]; then
  geo_sub geo-build.sh "$T/seg.bsup" "$T/poly.bsup"
fi
run -o "$T/res.bsup" -c "values {fid:g, p:geometry}" "$T/poly.bsup"
run -o "$T/bad.bsup" -c "where not ok | values {fid, bad:true}" "$T/t.bsup"
geo_emit "aggregate p:=any(p) filter (p is not null), bad:=count() filter (bad is not null),
                          g:=any(geometry) filter (geometry is not null) by fid
  | values {fid, geometry:p is not null ? p
                        : (bad > 0 and st_geometrytype(st_convexhull(g)) == 'ST_Polygon')
                          ? error({message:'geo-concavehull: triangulation not proven', on:fid})
                        : st_convexhull(g)}
  | sort fid" "$T/out.bsup" "$T/res.bsup" "$T/bad.bsup" "$T/in.bsup"
run -o "$O" -c "sort fid" "$T/out.bsup" "$T/inv.bsup"
