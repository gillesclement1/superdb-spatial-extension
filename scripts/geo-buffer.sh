#!/bin/sh
# shellcheck disable=SC2086  # $I is split on purpose (super -I options)
# usage: sh geo-buffer.sh D [Q] INPUT OUTPUT
# Buffers in SuperSQL only (lib/geo-buffer.spq, then geo-overlay.sh next to this script for the union), PostGIS
# ST_Buffer(geom, D, 'quad_segs=Q'):
#   D       distance in metres on the ground; < 0 shrinks polygons (points and lines then give nothing)
#   Q       segments per quarter circle, 8 by default
#   INPUT   {fid, geometry (Point, LineString, Polygon or Multi*, degrees)}, any format super reads
#   OUTPUT  BSUP {fid, geometry: MultiPolygon, degrees, on the 1e-7 degree grid}; a feature whose buffer is empty
#           gets no row
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there; GEO_TIMES=1 prints the time of each step; GEO_BUFFER=capsules builds
# the union of the capsules instead (slower: the reference of the tests).
set -eu
H=$(cd "$(dirname "$0")" && pwd)
S=${SUPER:-super}
P=${GEO_LIB:-$(cd "$H/../lib" && pwd)}
case $# in
  3) D=$1 Q=8 A=$2 O=$3 ;;
  4) D=$1 Q=$2 A=$3 O=$4 ;;
  *) echo "usage: geo-buffer.sh D [Q] INPUT OUTPUT" >&2; exit 2 ;;
esac
I="-I $P/geo.spq -I $P/geo-rel.spq -I $P/st.spq -I $P/st-extra.spq -I $P/geo-buffer.spq"
T=${GEO_WORK:-$(mktemp -d)}; [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
mkdir -p "$T"
dd=$("$S" -f line -c "values ($D)::float64")
if [ "${GEO_BUFFER:-}" = capsules ]; then
  # the reference: the union of the capsules (and of the polygons), or each polygon minus its edges' capsules
  if "$S" -f line -c "values ($D)::float64 > 0.0" | grep -q true; then
    "$S" $I -o "$T/a.bsup" -c "values {fid, geometry} | geo_buffer_pieces $dd, $Q" "$A"
    SUPER=$S GEO_LIB=$P GEO_WORK=$T/overlay sh "$H/geo-overlay.sh" difference "$T/a.bsup" - "$T/res.bsup"
  else
    "$S" -o "$T/a.bsup" -c "where geometry.type == 'Polygon' or geometry.type == 'MultiPolygon' | values {fid, geometry}" "$A"
    "$S" $I -o "$T/b.bsup" -c "geo_buffer_capsules $dd, $Q" "$T/a.bsup"
    SUPER=$S GEO_LIB=$P GEO_WORK=$T/overlay sh "$H/geo-overlay.sh" difference-by-fid "$T/a.bsup" "$T/b.bsup" "$T/res.bsup"
  fi
else
  # the cycles of the convolution, then the points of positive winding of each feature
  "$S" $I -o "$T/a.bsup" -c "values {fid, geometry} | geo_buffer_segments $dd, $Q" "$A"
  n=$("$S" -f line -c "count()" "$T/a.bsup")
  if [ -z "$n" ] || [ "$n" = 0 ]; then : > "$O"; exit 0; fi
  SUPER=$S GEO_LIB=$P GEO_WORK=$T/overlay GEO_SEGMENTS=1 sh "$H/geo-overlay.sh" difference "$T/a.bsup" - "$T/res.bsup"
fi
"$S" -o "$O" -c "values {fid:a, geometry} | sort fid" "$T/res.bsup"
