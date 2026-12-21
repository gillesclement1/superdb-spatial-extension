#!/bin/sh
# usage: sh geo-subdivide.sh M INPUT OUTPUT
# PostGIS ST_Subdivide(geom, M) in SuperSQL only (lib/geo-lines.spq, then geo-overlay.sh next to this script for
# polygons): every geometry cut in halves of its box, across the longer side, until each piece has at most M
# positions (M >= 5).
#   INPUT   {fid, geometry (any type, degrees)}, any format super reads
#   OUTPUT  BSUP {fid, geometry}: one row per piece; polygon pieces are valid Polygons on the 1e-7 degree grid
# SuperDB binary: $SUPER, else super on the PATH.  Library: $GEO_LIB, else ../lib next to this script.
# GEO_WORK=DIR keeps the work files there.
set -eu
H=$(cd "$(dirname "$0")" && pwd)
S=${SUPER:-super}
P=${GEO_LIB:-$(cd "$H/../lib" && pwd)}
[ $# -eq 3 ] || { echo "usage: geo-subdivide.sh M INPUT OUTPUT" >&2; exit 2; }
M=$1
case $M in ''|*[!0-9]*) echo "geo-subdivide: M must be an integer" >&2; exit 2;; esac
[ "$M" -ge 5 ] || { echo "geo-subdivide: M must be at least 5" >&2; exit 2; }
T=${GEO_WORK:-$(mktemp -d)}; [ -n "${GEO_WORK:-}" ] || trap 'rm -rf "$T"' EXIT
mkdir -p "$T"
L="-I $P/geo.spq -I $P/geo-rel.spq -I $P/st.spq -I $P/st-extra.spq -I $P/geo-lines.spq"
# shellcheck disable=SC2086
run() { "$S" $L "$@"; }
# the parts, numbered: {fid, pid, geometry, done}; the pieces keep their feature's fid in the map pid -> fid
run -o "$T/cur.bsup" -c "values {fid, geometry} | unnest g:=_sd_parts(geometry) with fid | values {fid, geometry:g}
  | count {fid, geometry, pid} | geo_subdivide_mark $M" "$2"
run -o "$T/out.bsup" -c "where done | values {fid, geometry}" "$T/cur.bsup"
i=0
while n=$(run -f line -c "where not done | count()" "$T/cur.bsup") && [ -n "$n" ] && [ "$n" != 0 ]; do
  i=$((i + 1)); [ "$i" -le 30 ] || { echo "geo-subdivide: still too many positions after 30 cuts" >&2; exit 1; }
  run -o "$T/todo.bsup" -c "where not done" "$T/cur.bsup"
  # lines: clipped by the half boxes
  run -o "$T/lines.bsup" -c "where geometry.type == 'LineString' | values {pid, geometry} | geo_subdivide_lines" "$T/todo.bsup"
  # polygons: intersected with the half boxes by the overlay; only a piece's own halves count
  run -o "$T/a.bsup" -c "where geometry.type == 'Polygon' | values {fid:pid, geometry}" "$T/todo.bsup"
  : > "$T/poly.bsup"
  if [ "$(run -f line -c "count()" "$T/a.bsup")" != 0 ]; then
    run -o "$T/b.bsup" -c "values {pid:fid, geometry} | geo_subdivide_boxes" "$T/a.bsup"
    SUPER=$S GEO_LIB=$P GEO_WORK=$T/ov$i sh "$H/geo-overlay.sh" intersection "$T/a.bsup" "$T/b.bsup" "$T/x.bsup"
    run -o "$T/poly.bsup" -c "where b / 2 == a | unnest g:=_sd_parts(geometry) with a | values {pid:a, geometry:g}" "$T/x.bsup"
  fi
  # the new pieces take their feature's fid and new numbers
  run -o "$T/cur.bsup" -c "fork ( from '$T/lines.bsup' | values {pid, geometry, fid:null} ) ( from '$T/poly.bsup' | values {pid, geometry, fid:null} )
                             ( from '$T/todo.bsup' | values {pid, geometry:null, fid} )
    | aggregate pieces:=collect(geometry) filter (geometry is not null), fid:=any(fid) filter (fid is not null) by pid
    | unnest g:=pieces with fid | values {fid, geometry:g}
    | count {fid, geometry, pid} | geo_subdivide_mark $M"
  run -o "$T/new.bsup" -c "where done | values {fid, geometry}" "$T/cur.bsup"
  "$S" -o "$T/o2.bsup" "$T/out.bsup" "$T/new.bsup"; mv "$T/o2.bsup" "$T/out.bsup"
done
run -o "$3" -c "sort fid" "$T/out.bsup"
