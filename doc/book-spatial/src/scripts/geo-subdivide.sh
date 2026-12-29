#!/bin/sh
# usage: sh geo-subdivide.sh M INPUT OUTPUT
# PostGIS ST_Subdivide(geom, M) in SuperSQL only (lib/geo-lines.spq, then geo-overlay.sh next to this script for
# polygons): every geometry cut in halves of its box, across the longer side, until each piece has at most M
# positions (M >= 5).
#   INPUT   {fid, geometry (any type, degrees)}, any format super reads
#   OUTPUT  BSUP {fid, geometry}: one row per piece, in the form of the input (GeoJSON or typed); polygon pieces are
#           valid Polygons on the 1e-7 degree grid; a geometry null or absent, or not valid: {fid, geometry: the
#           error {message, on}}, never a lost row (geo_check)
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there.
set -eu
. "$(dirname "$0")/geo-lib.sh"
[ $# -eq 3 ] || { echo "usage: geo-subdivide.sh M INPUT OUTPUT" >&2; exit 2; }
M=$1
case $M in ''|*[!0-9]*) echo "geo-subdivide: M must be an integer" >&2; exit 2;; esac
[ "$M" -ge 5 ] || { echo "geo-subdivide: M must be at least 5" >&2; exit 2; }
geo_work
geo_libs geo-lines
geo_form "$2"
# a geometry null, absent or not valid: its row, the error in geometry, never left out (and not cut)
geo_check "$2" "$T/ok.bsup" "$T/bad.bsup"
# the parts, numbered: {fid, pid, geometry, done}; the pieces keep their feature's fid in the map pid -> fid
run -o "$T/cur.bsup" -c "values {fid, geometry} | unnest g:=spatial._sd_parts(geometry) with fid | values {fid, geometry:g}
  | count {fid, geometry, pid} | spatial.subdivide_mark $M" "$T/ok.bsup"
run -o "$T/out.bsup" -c "where done | values {fid, geometry}" "$T/cur.bsup"
i=0
while :; do
  n=$(geo_count "not done" "$T/cur.bsup") || { echo "geo-subdivide: a query of the loop failed" >&2; exit 1; }
  [ -n "$n" ] && [ "$n" != 0 ] || break
  i=$((i + 1)); [ "$i" -le 30 ] || { echo "geo-subdivide: still too many positions after 30 cuts" >&2; exit 1; }
  run -o "$T/todo.bsup" -c "where not done" "$T/cur.bsup"
  # lines: clipped by the half boxes
  run -o "$T/lines.bsup" -c "where spatial.kindof(geometry) == 'LineString' | values {pid, geometry} | spatial.subdivide_lines" "$T/todo.bsup"
  # polygons: intersected with the half boxes by the overlay; only a piece's own halves count
  run -o "$T/a.bsup" -c "where spatial.kindof(geometry) == 'Polygon' | values {fid:pid, geometry}" "$T/todo.bsup"
  : > "$T/poly.bsup"
  if [ "$(run -f line -c "count()" "$T/a.bsup")" != 0 ]; then
    run -o "$T/b.bsup" -c "values {pid:fid, geometry} | spatial.subdivide_boxes" "$T/a.bsup"
    geo_sub geo-overlay.sh intersection "$T/a.bsup" "$T/b.bsup" "$T/x.bsup"
    run -o "$T/poly.bsup" -c "where b / 2 == a | unnest g:=spatial._sd_parts(geometry) with a | values {pid:a, geometry:g}" "$T/x.bsup"
  fi
  # the new pieces take their feature's fid and new numbers
  run -o "$T/cur.bsup" -c "fork ( from '$T/lines.bsup' | values {pid, geometry, fid:null} ) ( from '$T/poly.bsup' | values {pid, geometry, fid:null} )
                             ( from '$T/todo.bsup' | values {pid, geometry:null, fid} )
    | aggregate pieces:=collect(geometry) filter (geometry is not null), fid:=any(fid) filter (fid is not null) by pid
    | unnest g:=pieces with fid | values {fid, geometry:g}
    | count {fid, geometry, pid} | spatial.subdivide_mark $M"
  run -o "$T/new.bsup" -c "where done | values {fid, geometry}" "$T/cur.bsup"
  "$S" -o "$T/o2.bsup" "$T/out.bsup" "$T/new.bsup"; mv "$T/o2.bsup" "$T/out.bsup"
done
geo_emit "sort fid" "$3" "$T/out.bsup" "$T/bad.bsup"
