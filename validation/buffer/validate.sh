#!/bin/sh
# shellcheck disable=SC2086  # $I is split on purpose (super -I options)
# Checks scripts/geo-buffer.sh: its construction (curves offset by d, positive winding) against the reference
# (GEO_BUFFER=capsules: the union of the capsules of the segments, exact by construction) and against GEOS
# (SpatiaLite's ST_Buffer in Québec Lambert, through GDAL, d times the scale of the projection at the centroid).
# usage: sh validate.sh INPUT DIR D [Q]     INPUT: {fid, geometry} (JSON lines); Q: segments per quarter circle (8)
#   sh validate.sh validation/buffer/sample.jsonl /tmp/buffer-check 50
#   python3 validation/buffer/formes.py 2 > /tmp/f.jsonl; sh validation/buffer/validate.sh /tmp/f.jsonl /tmp/b -80
# Needs: super on the PATH or $SUPER; GDAL (ogr2ogr, ogrinfo) built with SpatiaLite; /usr/bin/time -l (macOS or BSD).
# Output: time and peak memory of both, then for the reference and for GEOS: n (features with a buffer on each
# side), worst and mean of area(symmetric difference) / area(input feature, or its reference buffer for lines and
# points), and the number of invalid polygons in ours.
set -eu
A=$1 D=$2 DIST=$3 Q=${4:-8}
R=$(cd "$(dirname "$0")/../.." && pwd) S=${SUPER:-super} P=$R/lib
mkdir -p "$D"
for m in construction capsules; do
  if [ $m = capsules ]; then G=capsules; else G=; fi
  /usr/bin/time -l env SUPER="$S" GEO_BUFFER=$G sh "$R/scripts/geo-buffer.sh" "$DIST" "$Q" "$A" "$D/$m.bsup" 2> "$D/$m.log" \
    || { tail -5 "$D/$m.log"; exit 1; }
  printf '%-13s %6s s %5d MB\n' $m "$(awk '/real/ {print $1}' "$D/$m.log")" "$(awk '/maximum resident set size/ {printf "%d", $1 / 1048576}' "$D/$m.log")"
done
I="-I $P/geo-types.spq -I $P/geo.spq -I $P/geo-rel.spq -I $P/st.spq -I $P/st-extra.spq -I $P/geo-buffer.spq"
"$S" $I -j -c "values {type:'Feature', properties:{k:'in', num:fid, s:geo_lambert_scale(st_y(st_centroid(geometry)))}, geometry}" "$A" > "$D/cmp.geojsonl"
"$S" -j -c "values {type:'Feature', properties:{k:'ours', num:fid, s:0.0}, geometry}" "$D/construction.bsup" >> "$D/cmp.geojsonl"
"$S" -j -c "values {type:'Feature', properties:{k:'ref', num:fid, s:0.0}, geometry}" "$D/capsules.bsup" >> "$D/cmp.geojsonl"
rm -f "$D/cmp.sqlite"
ogr2ogr -q -f SQLite -dsco SPATIALITE=YES "$D/cmp.sqlite" "$D/cmp.geojsonl" -nln c -a_srs EPSG:4326
q() {
  ogrinfo -q -ro "$D/cmp.sqlite" -dialect sqlite -sql "SELECT count(*) AS n, max(e) AS worst, avg(e) AS mean, sum(v = 0) AS invalid FROM (
    SELECT ST_Area(ST_SymDifference(o, r)) / max(ST_Area(i), ST_Area(r)) AS e, ST_IsValid(o) AS v FROM (
      SELECT ST_Transform(x.geometry, 32198) AS i, ST_Transform(o.geometry, 32198) AS o, $1 AS r
      FROM c x JOIN c o ON o.k = 'ours' AND o.num = x.num JOIN c y ON y.k = 'ref' AND y.num = x.num WHERE x.k = 'in'))" 2>/dev/null \
    | grep " = " | sed 's/^ *//; s/ (Real)//; s/ (Integer)//; s/ (Integer64)//' | paste -sd ' ' -
}
printf 'vs capsules   %s\n' "$(q "ST_Transform(y.geometry, 32198)")"
printf 'vs GEOS       %s\n' "$(q "ST_Buffer(ST_Transform(x.geometry, 32198), $DIST * x.s, $Q)")"
printf 'missing       ours %s, capsules %s\n' \
  "$(ogrinfo -q -ro "$D/cmp.sqlite" -dialect sqlite -sql "SELECT (SELECT count(*) FROM c WHERE k = 'ref') - (SELECT count(*) FROM c WHERE k = 'ours') AS d" | awk '/ = / {print $NF}')" \
  "$(ogrinfo -q -ro "$D/cmp.sqlite" -dialect sqlite -sql "SELECT (SELECT count(*) FROM c WHERE k = 'ours') - (SELECT count(*) FROM c WHERE k = 'ref') AS d" | awk '/ = / {print $NF}')"
