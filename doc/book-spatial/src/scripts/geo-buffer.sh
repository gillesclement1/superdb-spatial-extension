#!/bin/sh
# shellcheck disable=SC2086  # $I is split on purpose (super -I options)
# usage: sh geo-buffer.sh D [Q] INPUT OUTPUT
# Buffers in SuperSQL only (lib/geo-buffer.spq, then geo-overlay.sh next to this script for the union), PostGIS
# ST_Buffer(geom, D, 'quad_segs=Q'):
#   D       distance in metres on the ground; < 0 shrinks polygons (points and lines then give nothing)
#   Q       segments per quarter circle, 8 by default
#   INPUT   {fid, geometry (Point, LineString, Polygon or Multi*, degrees)}, any format super reads
#   OUTPUT  BSUP {fid, geometry: MultiPolygon, degrees, on the 1e-7 degree grid, in the form of the input: GeoJSON
#           or typed}; a feature whose buffer is empty gets no row; a geometry null or absent, not valid, or a
#           GeometryCollection: {fid, geometry: the error {message, on}}, never a lost row (geo_check)
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there; GEO_TIMES=1 prints the time of each step; GEO_BUFFER=capsules builds
# the union of the capsules instead (slower: the reference of the tests).
set -eu
. "$(dirname "$0")/geo-lib.sh"
case $# in
  3) D=$1 Q=8 A=$2 O=$3 ;;
  4) D=$1 Q=$2 A=$3 O=$4 ;;
  *) echo "usage: geo-buffer.sh D [Q] INPUT OUTPUT" >&2; exit 2 ;;
esac
geo_libs geo-buffer
geo_work
geo_form "$A"
# a geometry null, absent, not valid or a GeometryCollection: its row, the error in geometry, never left out
geo_check "$A" "$T/ok.bsup" "$T/bad.bsup" fid nogc
A=$T/ok.bsup
dd=$("$S" -f line -c "values ($D)::float64")
if [ "${GEO_BUFFER:-}" = capsules ]; then
  # the reference: the union of the capsules (and of the polygons), or each polygon minus its edges' capsules
  if "$S" -f line -c "values ($D)::float64 > 0.0" | grep -q true; then
    "$S" $I -o "$T/a.bsup" -c "values {fid, geometry} | spatial.buffer_pieces $dd, $Q" "$A"
    geo_sub geo-overlay.sh difference "$T/a.bsup" - "$T/res.bsup"
  else
    "$S" $I -o "$T/a.bsup" -c "where spatial.kindof(geometry) in ['Polygon', 'MultiPolygon'] | values {fid, geometry}" "$A"
    "$S" $I -o "$T/b.bsup" -c "spatial.buffer_capsules $dd, $Q" "$T/a.bsup"
    geo_sub geo-overlay.sh difference-by-fid "$T/a.bsup" "$T/b.bsup" "$T/res.bsup"
  fi
else
  # the cycles of the convolution, then the points of positive winding of each feature
  "$S" $I -o "$T/a.bsup" -c "values {fid, geometry} | spatial.buffer_segments $dd, $Q" "$A"
  n=$("$S" -f line -c "count()" "$T/a.bsup")
  : > "$T/res.bsup"
  if [ -n "$n" ] && [ "$n" != 0 ]; then
    geo_sub GEO_SEGMENTS=1 geo-overlay.sh difference "$T/a.bsup" - "$T/res.bsup"
  fi
fi
geo_emit "values has(this, 'a') ? {fid:a, geometry} : this | sort fid" "$O" "$T/res.bsup" "$T/bad.bsup"
