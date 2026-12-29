#!/bin/sh
# usage: sh geo-makevalid.sh INPUT OUTPUT
# Repair of polygons in SuperSQL only (lib/geo-repair.spq, then geo-overlay.sh next to this script), PostGIS
# ST_MakeValid (method linework): the faces that the rings of each feature go around an odd number of times.
#   INPUT   {fid, geometry (Polygon or MultiPolygon, degrees)}, any format super reads
#   OUTPUT  BSUP {fid, geometry: MultiPolygon, degrees, on the 1e-7 degree grid, in the form of the input: GeoJSON or
#           typed}; a feature with no area gets no row; a geometry null or absent, not valid, or of another kind:
#           {fid, geometry: the error {message, on}}, never a lost row (geo_check)
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there.
set -eu
. "$(dirname "$0")/geo-lib.sh"
[ $# -eq 2 ] || { echo "usage: geo-makevalid.sh INPUT OUTPUT" >&2; exit 2; }
A=$1 O=$2
geo_libs geo-repair
geo_work
geo_form "$A"
# a geometry null, absent, not valid or not a polygon: its row, the error in geometry, never left out
geo_check "$A" "$T/ok.bsup" "$T/bad.bsup" fid area
A=$T/ok.bsup
run -o "$T/a.bsup" \
  -c "where spatial.kindof(geometry) in ['Polygon', 'MultiPolygon'] | spatial.makevalid_segments" "$A"
: > "$T/res.bsup"
n=$("$S" -f line -c "count()" "$T/a.bsup")
if [ -n "$n" ] && [ "$n" != 0 ]; then
  geo_sub GEO_SEGMENTS=1 geo-overlay.sh even-odd "$T/a.bsup" - "$T/res.bsup"
fi
geo_emit "values has(this, 'a') ? {fid:a, geometry} : this | sort fid" "$O" "$T/res.bsup" "$T/bad.bsup"
