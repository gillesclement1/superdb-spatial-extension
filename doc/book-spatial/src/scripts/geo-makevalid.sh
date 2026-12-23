#!/bin/sh
# usage: sh geo-makevalid.sh INPUT OUTPUT
# Repair of polygons in SuperSQL only (lib/geo-repair.spq, then geo-overlay.sh next to this script), PostGIS
# ST_MakeValid (method linework): the faces that the rings of each feature go around an odd number of times.
#   INPUT   {fid, geometry (Polygon or MultiPolygon, degrees)}, any format super reads; other types are left out
#   OUTPUT  BSUP {fid, geometry: MultiPolygon, degrees, on the 1e-7 degree grid, in the form of the input: GeoJSON or
#           typed}; a feature with no area gets no row
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there.
set -eu
. "$(dirname "$0")/geo-lib.sh"
[ $# -eq 2 ] || { echo "usage: geo-makevalid.sh INPUT OUTPUT" >&2; exit 2; }
A=$1 O=$2
geo_libs geo-repair
geo_work
geo_form "$A"
run -o "$T/a.bsup" \
  -c "where geo_kind(geometry) in ['Polygon', 'MultiPolygon'] | geo_makevalid_segments" "$A"
n=$("$S" -f line -c "count()" "$T/a.bsup")
if [ -z "$n" ] || [ "$n" = 0 ]; then : > "$O"; exit 0; fi
geo_sub GEO_SEGMENTS=1 geo-overlay.sh even-odd "$T/a.bsup" - "$T/res.bsup"
geo_emit "values {fid:a, geometry} | sort fid" "$O" "$T/res.bsup"
