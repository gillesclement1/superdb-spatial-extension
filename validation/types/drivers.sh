#!/bin/sh
# The table operators and their drivers (scripts/*.sh) on a layer given in four forms (GeoJSON, GeoJSON fused,
# typed, typed fused, each stored in BSUP), compared with the drivers of the base (ffb1b89) on the GeoJSON layer: the same rows,
# geometries compared in the GeoJSON form.  usage: sh validation/types/drivers.sh [BASE_TREE]
#   BASE_TREE  lib/ and scripts/ of the base (ffb1b89) (git archive ffb1b89 lib scripts | tar -x -C DIR); without it, made in
#                 a temporary directory
set -eu
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
X=$(mktemp -d); trap 'rm -rf "$X"' EXIT
OLD=${1:-}
if [ -z "$OLD" ]; then OLD=$X/old; mkdir -p "$OLD"; git archive ffb1b89 lib scripts | tar -x -C "$OLD"; fi
NEW=${NEW_TREE:-$PWD}  # NEW_TREE: another tree of lib/ and scripts/ (the drivers with a patch of the atlas)
# the layers: polygons (overlay a and b, buffer's), lines and points (buffer's), points for voronoi and hex
$S -j -c 'values {fid, geometry}' validation/overlay/sample/a.json > "$X/a.json"
$S -j -c 'values {fid, geometry}' validation/overlay/sample/b.json > "$X/b.json"
# (a few of each kind of the buffer's sample: the drivers take about a second a layer)
$S -j -c 'values {fid, geometry} | head 12' validation/buffer/sample.jsonl > "$X/m.json"
$S -j -c 'where geometry.type == "Polygon" | values {fid, geometry} | head 6' validation/buffer/sample.jsonl > "$X/p.json"
$S -j -c 'values {g:fid, geometry}' "$X/p.json" > "$X/q.json"
# the GeoJSON layer through the drivers of a tree (ROOT LAYER_A LAYER_B LAYER_M LAYER_P OUT)
run() {
  R=$1; A=$2; B=$3; M=$4; P=$5; O=$6
  sh "$R/scripts/geo-overlay.sh" intersection "$A" "$B" "$O.inter.bsup"
  sh "$R/scripts/geo-overlay.sh" union "$A" - "$O.union.bsup"
  sh "$R/scripts/geo-buffer.sh" 100 4 "$M" "$O.buffer.bsup"
  sh "$R/scripts/geo-buffer.sh" -50 4 "$P" "$O.shrink.bsup"
  GEO_BUFFER=capsules sh "$R/scripts/geo-buffer.sh" 30 4 "$P" "$O.capsules.bsup"
  sh "$R/scripts/geo-makevalid.sh" "$P" "$O.valid.bsup"
  sh "$R/scripts/geo-subdivide.sh" 12 "$M" "$O.subdivide.bsup"
  sh "$R/scripts/geo-build.sh" -polygons "${P%.*}q.${P##*.}" "$O.build.bsup"
}
geojson() {  # FILE -> the rows, geometries in GeoJSON, as JSON lines, sorted
  $S -I lib/geo-types.spq -j -c 'values {...this, geometry:geometry is null ? null : geo_untyped(geo_typed(geometry))} | sort this' "$1"
}
cp "$X/q.json" "$X/pq.json"
run "$OLD" "$X/a.json" "$X/b.json" "$X/m.json" "$X/p.json" "$X/old" 2> "$X/old.err" || { cat "$X/old.err"; exit 1; }
for v in 'values this' 'fuse' 'values {...this, geometry:geo_typed(geometry)}' 'values {...this, geometry:geo_typed(geometry)} | fuse'; do
  for l in a b m p; do $S -I lib/geo-types.spq -o "$X/$l.bsup" -c "$v" "$X/$l.json"; done
  $S -I lib/geo-types.spq -o "$X/pq.bsup" -c "$v" "$X/q.json"
  run "$NEW" "$X/a.bsup" "$X/b.bsup" "$X/m.bsup" "$X/p.bsup" "$X/new" 2> "$X/new.err" || { echo "drivers: $v failed"; cat "$X/new.err"; exit 1; }
  for o in inter union buffer shrink capsules valid subdivide build; do
    geojson "$X/old.$o.bsup" > "$X/o.json"; geojson "$X/new.$o.bsup" > "$X/n.json"
    [ -s "$X/o.json" ] || { echo "drivers: $o gives no row before"; exit 1; }
    cmp -s "$X/o.json" "$X/n.json" || { echo "drivers: $o differs ($v)"; diff "$X/o.json" "$X/n.json" | cut -c1-200 | head -6; exit 1; }
  done
done
echo "drivers: overlay, buffer, makevalid, subdivide, build give the rows of the base (ffb1b89) in 4 forms"
# the operators in one process: area, point on surface, inscribed circle, simplification's vertices, hex, square grid,
# contiguity weights, standard deviational ellipse (voronoi: the book)
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-hull.spq -I lib/geo-simplify.spq -I lib/geo-voronoi.spq -I lib/geo-hex.spq -I lib/geo-knn.spq -I lib/geo-stats.spq -I lib/geo-points.spq"
LO=""; for f in geo geo-rel st st-extra geo-hull geo-simplify geo-voronoi geo-hex geo-knn geo-stats geo-points; do LO="$LO -I $OLD/lib/$f.spq"; done
Q='fork
  ( values {pid:fid, geometry} | geo_area | values {op:"area", pid, a} )
  ( values {pid:fid, geometry} | geo_point_on_surface | values {op:"surface", r:this} )
  ( values {fid, geometry} | geo_maximum_inscribed_circle | values {op:"mic", fid, c:geo_untyped(geo_typed(center)), r:radius} )
  ( values {geometry} | geo_polygons | geo_dp_vertices | values {op:"dp", r:this} )
  ( values {lon:st_x(st_centroid(geometry)), lat:st_y(st_centroid(geometry))} | geo_hex_bin 2000.0 | values {op:"hex", id, n, geometry} )
  ( values {geometry} | geo_square_grid 0.005 | values {op:"grid", i, j, c:geo_untyped(geo_typed(cell))} )
  ( values {g:0, lon:st_x(st_centroid(geometry)), lat:st_y(st_centroid(geometry)), w:1.0} | geo_std_ellipse 32198
    | values {op:"sde", a:area, e:geo_untyped(geo_typed(geometry))} )
| sort this'
$S $LO -j -c "$(echo "$Q" | sed 's/geo_untyped(geo_typed(\([a-z]*\)))/\1/g')" "$X/p.json" > "$X/o.json"
for op in area surface mic dp hex grid sde; do grep -q "\"op\":\"$op\"" "$X/o.json" || { echo "operators: no row of $op before"; exit 1; }; done
for v in 'values this' 'fuse' 'values {...this, geometry:geo_typed(geometry)}' 'values {...this, geometry:geo_typed(geometry)} | fuse'; do
  $S -I lib/geo-types.spq -o "$X/p.bsup" -c "$v" "$X/p.json"
  $S $L -j -c "$Q" "$X/p.bsup" | $S -I lib/geo-types.spq -j -c 'values op == "hex" ? {...this, geometry:geo_untyped(geo_typed(geometry))} : this | sort this' - > "$X/n.json"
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
    { echo "operators differ ($v)"; diff "$X/o2.json" "$X/n.json" | cut -c1-200 | head -6; exit 1; }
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
echo "operators: area, point on surface, inscribed circle, simplification, hex, square grid, contiguity, ellipse give the rows of the base (ffb1b89) in 4 forms"
