#!/bin/sh
# usage: sh geo-makevalid.sh INPUT OUTPUT
# Repair of polygons in SuperSQL only (lib/geo-repair.spq, then geo-overlay.sh next to this script), PostGIS
# ST_MakeValid (method linework): the faces that the rings of each feature go around an odd number of times.
#   INPUT   {fid, geometry (Polygon or MultiPolygon, degrees)}, any format super reads; other types are left out
#   OUTPUT  BSUP {fid, geometry: MultiPolygon, degrees, on the 1e-7 degree grid}; a feature with no area gets no row
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there.
set -eu
H=$(cd "$(dirname "$0")" && pwd)
S=${SUPER:-super}
P=${GEO_LIB:-$(cd "$H/../lib" && pwd)}
[ $# -eq 2 ] || { echo "usage: geo-makevalid.sh INPUT OUTPUT" >&2; exit 2; }
A=$1 O=$2
T=${GEO_WORK:-$(mktemp -d)}; [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
mkdir -p "$T"
"$S" -I "$P/geo.spq" -I "$P/geo-rel.spq" -I "$P/st.spq" -I "$P/st-extra.spq" -I "$P/geo-repair.spq" -o "$T/a.bsup" \
  -c "where geometry.type == 'Polygon' or geometry.type == 'MultiPolygon' | geo_makevalid_segments" "$A"
n=$("$S" -f line -c "count()" "$T/a.bsup")
if [ -z "$n" ] || [ "$n" = 0 ]; then : > "$O"; exit 0; fi
SUPER=$S GEO_LIB=$P GEO_WORK=$T/overlay GEO_SEGMENTS=1 sh "$H/geo-overlay.sh" even-odd "$T/a.bsup" - "$T/res.bsup"
"$S" -o "$O" -c "values {fid:a, geometry} | sort fid" "$T/res.bsup"
