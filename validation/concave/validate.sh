#!/bin/sh
# Checks scripts/geo-concavehull.sh against GEOS (geosop concaveHull, the algorithm of PostGIS ST_ConcaveHull).
# usage: sh validate.sh INPUT DIR R      INPUT: {fid, geometry: MultiPoint} (JSON lines, fid 1, 2, … in order)
#   python3 validation/concave/clouds.py 7 > /tmp/c.jsonl; sh validation/concave/validate.sh /tmp/c.jsonl /tmp/cc 0.2
# Needs: super on the PATH or $SUPER; geosop (GEOS 3.11 or later); GDAL (ogrinfo) built with SpatiaLite.
# Output: the time, then the number of hulls equal to GEOS's (ST_Equals) and the relative area of the symmetric
# difference for the others.
set -eu
A=$1 D=$2 R=$3
H=$(cd "$(dirname "$0")/../.." && pwd) S=${SUPER:-super} P=$H/lib
mkdir -p "$D"
/usr/bin/time env SUPER="$S" sh "$H/scripts/geo-concavehull.sh" "$R" "$A" "$D/ours.bsup" 2> "$D/log" || { tail -5 "$D/log"; exit 1; }
awk '/real/ {print "time", $1, "s"}' "$D/log"
"$S" -f line -c "sort fid | values {s:join([unnest geometry.coordinates | values f'{this[0]} {this[1]}'], ',')} | values f'MULTIPOINT({s})'" "$A" > "$D/in.wkt"
geosop -a "$D/in.wkt" -f wkt concaveHull "$R" > "$D/geos.wkt"
"$S" -I "$P/geo-types.spq" -I "$P/geo.spq" -I "$P/geo-rel.spq" -I "$P/st.spq" -I "$P/st-extra.spq" -f line -c "sort fid | values st_astext(geometry)" "$D/ours.bsup" > "$D/ours.wkt"
{ echo "fid,a,b"; paste -d '|' "$D/geos.wkt" "$D/ours.wkt" | awk -F'|' '{printf "%d,\"%s\",\"%s\"\n", NR, $1, $2}'; } > "$D/cmp.csv"
ogrinfo "$D/cmp.csv" -q -dialect sqlite -sql "SELECT fid, ST_Equals(GeomFromText(a), GeomFromText(b)) AS eq,
  ST_Area(ST_SymDifference(GeomFromText(a), GeomFromText(b))) / ST_Area(GeomFromText(a)) AS d FROM cmp" \
  | awk '/^  fid \(/ {f = $NF} /^  eq \(/ {e = $NF} /^  d \(/ {n++; if (e == 1) k++; else printf "  fid %s: %s\n", f, $NF}
         END {print "equal to GEOS:", k + 0, "/", n}'
