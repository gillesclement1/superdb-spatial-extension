#!/bin/sh
# Checks geo-overlay.spq (through scripts/geo-overlay.sh) against GEOS (SpatiaLite, through GDAL):
# for each operation, the total area (geodesic, m²), validity, the area of the symmetric difference with GEOS's
# result, and per result (pair a, b for intersection; a for difference) the largest area gap.  GDAL takes a property
# named fid or id for the feature id (unique): the polygons' fid goes in num.  GEOS gives the intersection of two
# polygons that only touch as lines, to which SpatiaLite's geodesic ST_Area gives an area: only the polygonal parts
# (ST_CollectionExtract 3) are measured.
# usage: sh validate.sh A B DIR [OP ...]     A, B: {fid, geometry} (JSON lines); default: the four operations
# Needs: super on the PATH or $SUPER; GDAL (ogr2ogr, ogrinfo) built with SpatiaLite; /usr/bin/time -l (macOS or BSD).
# Output, one line per operation: time, peak memory, then n (result rows), ours (area of the union of our result),
# geos (area of GEOS's result), valid (1 when every result polygon is valid), gap (area of the symmetric difference
# of ours and GEOS's), worst (largest area gap of one result; 0 for union and symdifference), areas in m².
set -eu
A=$1 B=$2 D=$3; shift 3
OPS=${*:-intersection difference union symdifference}
R=$(cd "$(dirname "$0")/../.." && pwd) S=${SUPER:-super}
mkdir -p "$D"
ms() { perl -MTime::HiRes=time -e 'printf "%d\n", time * 1000'; }
"$S" -j -c "values {type:'Feature', properties:{k:'a', num:fid, b:0}, geometry}" "$A" > "$D/in.geojsonl"
"$S" -j -c "values {type:'Feature', properties:{k:'b', num:fid, b:0}, geometry}" "$B" >> "$D/in.geojsonl"
for op in $OPS; do
  t0=$(ms)
  /usr/bin/time -l env SUPER="$S" sh "$R/scripts/geo-overlay.sh" "$op" "$A" "$B" "$D/$op.bsup" 2> "$D/$op.log" || { tail -5 "$D/$op.log"; exit 1; }
  t=$(( ($(ms) - t0) / 100 ))
  mem=$(awk '/maximum resident set size/ {printf "%d", $1 / 1048576}' "$D/$op.log")
  cp "$D/in.geojsonl" "$D/cmp.geojsonl"
  case $op in
    # (2.0: geo-overlay.sh gives typed geometries; GDAL reads GeoJSON: geo_untyped at this boundary)
    intersection) "$S" -I "$R/lib/geo-types.spq" -j -c "values {type:'Feature', properties:{k:'c', num:a, b}, geometry:geo_untyped(geometry)}" "$D/$op.bsup" >> "$D/cmp.geojsonl" ;;
    difference) "$S" -I "$R/lib/geo-types.spq" -j -c "values {type:'Feature', properties:{k:'c', num:a, b:0}, geometry:geo_untyped(geometry)}" "$D/$op.bsup" >> "$D/cmp.geojsonl" ;;
    *) "$S" -I "$R/lib/geo-types.spq" -j -c "values {type:'Feature', properties:{k:'c', num:0, b:0}, geometry:geo_untyped(geometry)}" "$D/$op.bsup" >> "$D/cmp.geojsonl" ;;
  esac
  UA="(SELECT ST_Union(geometry) FROM c WHERE k='a')" UB="(SELECT ST_Union(geometry) FROM c WHERE k='b')"
  case $op in
    intersection) G="ST_Intersection($UA, $UB)"
      P="SELECT max(abs(coalesce((SELECT ST_Area(geometry, 1) FROM c r WHERE r.k='c' AND r.num=x.num AND r.b=y.num), 0)
                    - coalesce(ST_Area(ST_CollectionExtract(ST_Intersection(x.geometry, y.geometry), 3), 1), 0)))
         FROM c x, c y WHERE x.k='a' AND y.k='b' AND ST_Intersects(x.geometry, y.geometry)" ;;
    difference) G="ST_Difference($UA, $UB)"
      P="SELECT max(abs(coalesce((SELECT ST_Area(geometry, 1) FROM c r WHERE r.k='c' AND r.num=x.num), 0)
                    - coalesce(ST_Area(ST_CollectionExtract(ST_Difference(x.geometry, $UB), 3), 1), 0))) FROM c x WHERE x.k='a'" ;;
    union) G="ST_Union($UA, $UB)" P="SELECT 0" ;;
    symdifference) G="ST_SymDifference($UA, $UB)" P="SELECT 0" ;;
  esac
  rm -f "$D/cmp.sqlite"
  ogr2ogr -q -f SQLite -dsco SPATIALITE=YES "$D/cmp.sqlite" "$D/cmp.geojsonl" -nln c
  res=$(ogrinfo -q -ro "$D/cmp.sqlite" -dialect sqlite -sql "SELECT
      (SELECT count(*) FROM c WHERE k='c') AS n,
      (SELECT ST_Area(ST_Union(geometry), 1) FROM c WHERE k='c') AS ours,
      ST_Area($G, 1) AS geos,
      (SELECT min(ST_IsValid(geometry)) FROM c WHERE k='c') AS valid,
      ST_Area(ST_SymDifference((SELECT ST_Union(geometry) FROM c WHERE k='c'), $G), 1) AS gap,
      ($P) AS worst" 2>&1 | grep " = " | sed 's/^ *//; s/ (Real)//; s/ (Integer)//; s/ (Integer64)//' | paste -sd ' ' -)
  printf '%-14s %3d.%d s %5d MB  %s\n' "$op" $((t / 10)) $((t % 10)) "${mem:-0}" "$res"
done
