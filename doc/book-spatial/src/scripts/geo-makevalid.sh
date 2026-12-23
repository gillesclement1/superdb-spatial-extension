#!/bin/sh
# usage: sh geo-makevalid.sh INPUT OUTPUT
# Repair of polygons in SuperSQL only (lib/geo-repair.spq, then geo-overlay.sh next to this script), PostGIS
# ST_MakeValid (method linework): the faces that the rings of each feature go around an odd number of times.
#   INPUT   {fid, geometry (Polygon or MultiPolygon, degrees)}, any format super reads; other types are left out
#   OUTPUT  BSUP {fid, geometry: MultiPolygon, degrees, on the 1e-7 degree grid, in the form of the input: GeoJSON or
#           typed}; a feature with no area gets no row; a geometry that is not valid, {fid, geometry: the error
#           {message, on}}
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there.
set -eu
. "$(dirname "$0")/geo-lib.sh"
[ $# -eq 2 ] || { echo "usage: geo-makevalid.sh INPUT OUTPUT" >&2; exit 2; }
A=$1 O=$2
geo_libs geo-repair
geo_work
geo_form "$A"
# a geometry that is not valid (the error of geo_typed, or an error stored in the layer): its row, the error in
# geometry, never left out
run -o "$T/bad.bsup" -c "values {fid, g0:geometry, gt:_gt_in(geometry)}
  | where is_error(g0) or (g0 is not null and is_error(gt))
  | values {fid, geometry:is_error(g0) ? g0 : gt}" "$A"
run -o "$T/a.bsup" \
  -c "where geo_kind(geometry) in ['Polygon', 'MultiPolygon'] | geo_makevalid_segments" "$A"
: > "$T/res.bsup"
n=$("$S" -f line -c "count()" "$T/a.bsup")
if [ -n "$n" ] && [ "$n" != 0 ]; then
  geo_sub GEO_SEGMENTS=1 geo-overlay.sh even-odd "$T/a.bsup" - "$T/res.bsup"
fi
geo_emit "values has(this, 'a') ? {fid:a, geometry} : this | sort fid" "$O" "$T/res.bsup" "$T/bad.bsup"
