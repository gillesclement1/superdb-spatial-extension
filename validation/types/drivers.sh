#!/bin/sh
# The table operators and their drivers (scripts/*.sh) on a layer given in four forms (GeoJSON, GeoJSON fused,
# typed, typed fused, each stored in BSUP), compared with the drivers of the base (c2586ef) on the GeoJSON layer: the same rows,
# geometries compared in the GeoJSON form.  usage: sh validation/types/drivers.sh [BASE_TREE]
#   BASE_TREE  lib/ and scripts/ of the base (c2586ef) (git archive c2586ef lib scripts | tar -x -C DIR); without it, made in
#                 a temporary directory
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
X=$(mktemp -d); trap 'rm -rf "$X"' EXIT
OLD=${1:-}
if [ -z "$OLD" ]; then OLD=$X/old; mkdir -p "$OLD"; git archive c2586ef lib scripts | tar -x -C "$OLD"; fi
NEW=${NEW_TREE:-$PWD}  # NEW_TREE: another tree of lib/ and scripts/ (the drivers with a patch of the atlas)
# the layers: polygons (overlay a and b, buffer's), lines and points (buffer's), points for voronoi and hex
$S -j -c 'values {fid, geometry}' validation/overlay/sample/a.json > "$X/a.json"
$S -j -c 'values {fid, geometry}' validation/overlay/sample/b.json > "$X/b.json"
# (a few of each kind of the buffer's sample: the drivers take about a second a layer)
$S -j -c 'values {fid, geometry} | head 12' validation/buffer/sample.jsonl > "$X/m.json"
$S -j -c 'where geometry.type == "Polygon" | values {fid, geometry} | head 6' validation/buffer/sample.jsonl > "$X/p.json"
$S -j -c 'values {g:fid, geometry}' "$X/p.json" > "$X/q.json"
# point clouds for the concave hulls (two of 20 points), and a line (no triangulation: its convex hull)
python3 -I validation/concave/clouds.py 7 > "$X/clouds.json"; head -2 "$X/clouds.json" > "$X/c.json"
$S -j -c 'where geometry.type == "LineString" | values {fid:100, geometry} | head 1' validation/buffer/sample.jsonl >> "$X/c.json"
# the GeoJSON layer through the drivers of a tree (ROOT LAYER_A LAYER_B LAYER_M LAYER_P OUT LAYER_C)
run() {
  R=$1; A=$2; B=$3; M=$4; P=$5; O=$6; C=$7
  sh "$R/scripts/geo-overlay.sh" intersection "$A" "$B" "$O.inter.bsup"
  sh "$R/scripts/geo-overlay.sh" union "$A" - "$O.union.bsup"
  sh "$R/scripts/geo-buffer.sh" 100 4 "$M" "$O.buffer.bsup"
  sh "$R/scripts/geo-buffer.sh" -50 4 "$P" "$O.shrink.bsup"
  GEO_BUFFER=capsules sh "$R/scripts/geo-buffer.sh" 30 4 "$P" "$O.capsules.bsup"
  sh "$R/scripts/geo-makevalid.sh" "$P" "$O.valid.bsup"
  sh "$R/scripts/geo-subdivide.sh" 12 "$M" "$O.subdivide.bsup"
  sh "$R/scripts/geo-build.sh" -polygons "${P%.*}q.${P##*.}" "$O.build.bsup"
  sh "$R/scripts/geo-concavehull.sh" 0.3 "$C" "$O.concave.bsup"
}
geojson() {  # FILE -> the rows, geometries in GeoJSON, as JSON lines, sorted
  $S -I lib/geo-types.spq -j -c 'values {...this, geometry:geometry is null ? null : geo_untyped(geo_typed(geometry))} | sort this' "$1"
}
cp "$X/q.json" "$X/pq.json"
run "$OLD" "$X/a.json" "$X/b.json" "$X/m.json" "$X/p.json" "$X/old" "$X/c.json" 2> "$X/old.err" || { cat "$X/old.err"; exit 1; }
for v in 'values this' 'fuse' 'values {...this, geometry:geo_typed(geometry)}' 'values {...this, geometry:geo_typed(geometry)} | fuse'; do
  for l in a b m p c; do $S -I lib/geo-types.spq -o "$X/$l.bsup" -c "$v" "$X/$l.json"; done
  $S -I lib/geo-types.spq -o "$X/pq.bsup" -c "$v" "$X/q.json"
  run "$NEW" "$X/a.bsup" "$X/b.bsup" "$X/m.bsup" "$X/p.bsup" "$X/new" "$X/c.bsup" 2> "$X/new.err" || { echo "drivers: $v failed"; cat "$X/new.err"; exit 1; }
  # the form of the input, never a mix: GeoJSON in, GeoJSON out (the bytes of 1.x); typed in, typed out
  case $v in *geo_typed*) want=typed ;; *) want=geojson ;; esac
  for o in inter union buffer shrink capsules valid subdivide build concave; do
    geojson "$X/old.$o.bsup" > "$X/o.json"; geojson "$X/new.$o.bsup" > "$X/n.json"
    [ -s "$X/o.json" ] || { echo "drivers: $o gives no row before"; exit 1; }
    cmp -s "$X/o.json" "$X/n.json" || { echo "drivers: $o differs ($v)"; diff "$X/o.json" "$X/n.json" | cut -c1-200 | head -6; exit 1; }
    f=$($S -I lib/geo-types.spq -f line -c 'where geometry is not null and not is_error(geometry)
      | aggregate t:=count() filter (is(geometry, <Geometry>)), j:=count() filter (not is(geometry, <Geometry>))
      | values t > 0 and j > 0 ? "mixed" : t > 0 ? "typed" : "geojson"' "$X/new.$o.bsup")
    [ "$f" = "$want" ] || { echo "drivers: $o gives $f geometries, not $want ($v)"; exit 1; }
    [ "$want" = typed ] || { $S -j -c 'values this' "$X/old.$o.bsup" | sort > "$X/o.json"; $S -j -c 'values this' "$X/new.$o.bsup" | sort > "$X/n.json"
      cmp -s "$X/o.json" "$X/n.json" || { echo "drivers: $o, GeoJSON in, not the rows of the base, byte for byte ($v)"; diff "$X/o.json" "$X/n.json" | cut -c1-200 | head -4; exit 1; }; }
  done
done
echo "drivers: overlay, buffer, makevalid, subdivide, build, concavehull give the rows of the base (c2586ef) in 4 forms, in the form of their input"
asis() {  # FILE [FILTER] -> the rows in their order, geometries in GeoJSON (errors: their message), as JSON lines
  $S -I lib/geo-types.spq -j -c "${2:-pass} | values {...this, geometry:is_error(geometry) ? (kind(under(geometry)) == 'string' ? under(geometry) : under(geometry).message) : geometry is null ? null : geo_untyped(geo_typed(geometry))}" "$1"
}
# the drivers with an invalid geometry (a bbox "x", fid 99), a null one (fid 98) and an absent one (fid 97): their
# rows, the error in geometry, in the 4 forms (a typed layer stores the error of geo_typed itself), in the order of
# the driver (errors by fid, those of the overlay after its results); the other rows are those of the layer without
# them, in the same order (compared as they come, not sorted)
$S -j -c 'head 1 | values {fid:99, geometry:{...geometry, bbox:"x"}}, {fid:98, geometry:null}, {fid:97}' "$X/p.json" | cat "$X/p.json" - > "$X/pb.json"
# NAME|KEY|DRIVER AND ITS ARGUMENTS|ARGUMENT AFTER THE INPUT (the key of a row: fid, a for the overlay)
DRV="valid|fid|geo-makevalid.sh|;shrink|fid|geo-buffer.sh -50 4|;subdivide|fid|geo-subdivide.sh 12|;concave|fid|geo-concavehull.sh 0.3|;overlay|a|geo-overlay.sh difference|-"
for v in 'values this' 'fuse' 'values {...this, geometry:geo_typed(geometry)}' 'values {...this, geometry:geo_typed(geometry)} | fuse'; do
  $S -I lib/geo-types.spq -o "$X/pb.bsup" -c "$v" "$X/pb.json"
  # (the drivers read from /dev/null: the loop's own input is the list)
  echo "$DRV" | tr ';' '\n' | while IFS='|' read -r dn dk dc da; do
    # shellcheck disable=SC2086
    sh "$NEW/scripts/"$dc "$X/pb.bsup" $da "$X/db.bsup" 2> /dev/null < /dev/null || { echo "drivers: $dn failed on an invalid geometry ($v)"; exit 1; }
    # shellcheck disable=SC2086
    sh "$NEW/scripts/"$dc "$X/p.json" $da "$X/dp.bsup" 2> /dev/null < /dev/null
    e=$($S -f line -c "where $dk >= 97 and is_error(geometry) | values $dk | aggregate r:=collect(this) | values f'{r}'" "$X/db.bsup")
    [ "$e" = "[97,98,99]" ] || { echo "drivers: $dn gives the error rows $e, not [97,98,99] ($v)"; exit 1; }
    asis "$X/db.bsup" "where $dk is null or $dk < 97" > "$X/n.json"
    asis "$X/dp.bsup" | cmp -s - "$X/n.json" || { echo "drivers: $dn, the other rows differ, or their order ($v)"; exit 1; }
  done
done
echo "drivers: makevalid, buffer, subdivide, concavehull and overlay give an error row for an invalid, a null or an absent geometry, in 4 forms, in their order"
# the overlay with a side left without a polygon, on disjoint layers, and on a layer of invalid rows only; frechet with
# a null geometry; in the 4 forms, each output the same as in GeoJSON, in its order
$S -j -c 'values {fid:fid + 1000, geometry:null}, {fid:fid + 2000, geometry:{type:"Point", coordinates:[1, 2]}}' "$X/p.json" > "$X/bad.json"
$S -j -c 'values {fid, geometry:{...geometry, coordinates:[[...[unnest geometry.coordinates[0] | values [this[0] + 10.0, this[1]]]]]}}' "$X/p.json" > "$X/far.json"
$S -j -c 'head 2 | values {id:fid, a:geometry, b:geometry}, {id:fid + 100, a:null, b:geometry}' "$X/p.json" > "$X/fr.json"
for v in 'values this' 'fuse' 'values {...this, geometry:geometry is null ? null : geo_typed(geometry)}' 'values {...this, geometry:geometry is null ? null : geo_typed(geometry)} | fuse'; do
  for f in p bad far; do $S -I lib/geo-types.spq -o "$X/$f.v.bsup" -c "$v" "$X/$f.json"; done
  vf=$(echo "$v" | sed 's/geometry/a/g'); vf2=$(echo "$v" | sed 's/geometry/b/g')
  $S -I lib/geo-types.spq -o "$X/fr.v.bsup" -c "$vf | $vf2" "$X/fr.json"
  for c in "intersection p bad" "difference p bad" "union p bad" "intersection p far" "difference p far" "union bad bad" "difference bad -"; do
    set -- $c
    bv=$X/$3.v.bsup; bj=$X/$3.json; [ "$3" = - ] && { bv=-; bj=-; }
    sh "$NEW/scripts/geo-overlay.sh" "$1" "$X/$2.v.bsup" "$bv" "$X/o.v.bsup" 2> /dev/null || { echo "drivers: overlay $c failed ($v)"; exit 1; }
    sh "$NEW/scripts/geo-overlay.sh" "$1" "$X/$2.json" "$bj" "$X/o.j.bsup" 2> /dev/null || { echo "drivers: overlay $c failed (GeoJSON)"; exit 1; }
    asis "$X/o.v.bsup" > "$X/o.v.json"
    asis "$X/o.j.bsup" > "$X/o.j.json"
    cmp -s "$X/o.v.json" "$X/o.j.json" || { echo "drivers: overlay $c differs from GeoJSON, or its order ($v)"; exit 1; }
  done
  sh "$NEW/scripts/geo-frechet.sh" "$X/fr.v.bsup" "$X/f.v.bsup" 2> /dev/null || { echo "drivers: frechet with a null geometry failed ($v)"; exit 1; }
  e=$($S -f line -c "values is_error(d) ? under(d).message : f'{d}' | aggregate r:=collect(this) | values f'{r}'" "$X/f.v.bsup")
  [ "$e" = '["0","0","st: null geometry","st: null geometry"]' ] || [ "$e" = '["0","st: null geometry","0","st: null geometry"]' ] \
    || { echo "drivers: frechet with a null geometry gives $e ($v)"; exit 1; }
done
echo "drivers: overlay with a side of invalid rows, disjoint layers, invalid rows only, frechet with a null geometry: the same rows in 4 forms, in their order"
# the operators in one process: area, point on surface, inscribed circle, simplification's vertices, hex, square grid,
# contiguity weights, standard deviational ellipse (voronoi: the book)
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-hull.spq -I lib/geo-simplify.spq -I lib/geo-voronoi.spq -I lib/geo-hex.spq -I lib/geo-knn.spq -I lib/geo-stats.spq -I lib/geo-points.spq"
LO=""; for f in geo geo-rel st st-extra geo-hull geo-simplify geo-voronoi geo-hex geo-knn geo-stats geo-points; do LO="$LO -I $OLD/lib/$f.spq"; done
Q='fork
  ( values {pid:fid, geometry} | geo_area | values {op:"area", pid, a} )
  ( values {pid:fid, geometry} | geo_point_on_surface | values {op:"surface", r:this} )
  ( values {fid, geometry} | geo_maximum_inscribed_circle | values {op:"mic", fid, c:geo_untyped(geo_typed(center)), r:radius} )
  ( values {geometry} | geo_polygons | geo_dp_vertices | values {op:"dp", r:this} )
  ( values {lon:st_x(st_centroid(geometry)), lat:st_y(st_centroid(geometry))} | geo_hex_bin 2000.0 | values {op:"hex", id, n, geometry:geo_untyped(geo_typed(geometry))} )
  ( values {geometry} | geo_square_grid 0.005 | values {op:"grid", i, j, c:geo_untyped(geo_typed(cell))} )
  ( values {g:0, lon:st_x(st_centroid(geometry)), lat:st_y(st_centroid(geometry)), w:1.0} | geo_std_ellipse 32198
    | values {op:"sde", a:area, e:geo_untyped(geo_typed(geometry))} )
| sort this'
$S $LO -j -c "$(echo "$Q" | sed 's/geo_untyped(geo_typed(\([a-z]*\)))/\1/g')" "$X/p.json" > "$X/o.json"
for op in area surface mic dp hex grid sde; do grep -q "\"op\":\"$op\"" "$X/o.json" || { echo "operators: no row of $op before"; exit 1; }; done
for v in 'values this' 'fuse' 'values {...this, geometry:geo_typed(geometry)}' 'values {...this, geometry:geo_typed(geometry)} | fuse'; do
  $S -I lib/geo-types.spq -o "$X/p.bsup" -c "$v" "$X/p.json"
  $S $L -j -c "$Q" "$X/p.bsup" | $S -j -c 'sort this' - > "$X/n.json"
  $S -j -c 'sort this' "$X/o.json" > "$X/o2.json"
  # geo_area sums its edges pairwise in a fixed order (the same bytes on every run): to 1e-9 relative of the base's sum
  python3 -I -c '
import json, sys
o = [json.loads(x) for x in open(sys.argv[1])]; n = [json.loads(x) for x in open(sys.argv[2])]
def same(a, b):
    if a.get("op") == "area" and b.get("op") == "area" and a["pid"] == b["pid"]:
        return abs(a["a"] - b["a"]) <= 1e-9 * abs(a["a"])
    return a == b
sys.exit(0 if len(o) == len(n) and all(same(a, b) for a, b in zip(o, n)) else 1)' "$X/o2.json" "$X/n.json" ||
    { echo "operators differ ($v)"; diff "$X/o2.json" "$X/n.json" | grep -v '"op":"area"' | cut -c1-200 | head -8; exit 1; }
done
# the contiguity weights, on the overlay's polygons (they touch)
Qc='values {id:fid, geometry} | geo_weights_contig "reine", true | sort this'
$S $LO -s -c "$Qc" "$X/a.json" > "$X/o.sup"
[ -s "$X/o.sup" ] || { echo "operators: no contiguity before"; exit 1; }
for v in 'values this' 'fuse' 'values {...this, geometry:geo_typed(geometry)}' 'values {...this, geometry:geo_typed(geometry)} | fuse'; do
  $S -I lib/geo-types.spq -o "$X/a.bsup" -c "$v" "$X/a.json"
  $S $L -s -c "$Qc" "$X/a.bsup" > "$X/n.sup"
  cmp -s "$X/o.sup" "$X/n.sup" || { echo "geo_weights_contig differs ($v)"; diff "$X/o.sup" "$X/n.sup" | head -6; exit 1; }
done
echo "operators: area, point on surface, inscribed circle, simplification, hex, square grid, contiguity, ellipse give the rows of the base (c2586ef) in 4 forms"
