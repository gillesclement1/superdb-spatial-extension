#!/bin/sh
# usage: sh validation/types/validate.sh   (exit 1 on a difference; a few seconds)
# Needs: super on the PATH or $SUPER.
# 1. validation/types-cas.json: GeoJSON values (geometries, features, a collection) through geo_typed,
#    geo_typed_feature and geo_typed_collection, with the expected name of the type (or the error) and the GeoJSON
#    written back (geo_untyped...): the input, its numbers aside (1 becomes 1.0); a geometry with foreign members is
#    refused, those of a Feature or a FeatureCollection are kept.  Public and synthetic, no data of the atlas.
# 2. The functions of the pilot (validation/types/pilot.spq) give the same results on a geometry in the GeoJSON form,
#    typed, typed then fused (fuse), superfused (superfuse), fused then defused, superfused then superdefused.
# 3. The round trip GeoJSON -> typed -> GeoJSON on the layers of validation/ gives the input back (numbers compared as
#    numbers).
set -eu
export LC_ALL=C
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
X=$(mktemp -d); trap 'rm -rf "$X"' EXIT
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-formats.spq"

# 1
$S -j -I lib/geo-types.spq -c '
values {f, k, in, t:f=="geometry" ? geo_typed(in) : f=="feature" ? geo_typed_feature(in) : geo_typed_collection(in)}
| values {f, k, in,
          expect:is_error(t) ? {error:under(t).message} : t is null ? {typed:"null"} : f=="geometry" ? {name:nameof(t), typed:f"{t}"} : {typed:f"{t}"},
          geojson:is_error(t) ? null : f=="geometry" ? geo_untyped(t) : f=="feature" ? geo_untyped_feature(t) : geo_untyped_collection(t)}' \
  validation/types-cas.json > "$X/cas.json"
cmp -s "$X/cas.json" validation/types-cas.json || { diff "$X/cas.json" validation/types-cas.json | head -20; exit 1; }
python3 -I -c '
import json, sys
n = 0
for line in open(sys.argv[1]):
    c = json.loads(line)
    if c["geojson"] is None: continue
    def strip(v):
        if isinstance(v, dict) and ("coordinates" in v or "geometries" in v):
            return {k: strip(x) for k, x in v.items() if k in ("type", "coordinates", "geometries", "bbox")}
        if isinstance(v, dict):
            return {k: (x if k == "properties" else strip(x)) for k, x in v.items()}
        if isinstance(v, list): return [strip(x) for x in v]
        return v
    want = strip(c["in"])
    if c["f"] == "feature" and "properties" not in want: want["properties"] = None
    if c["f"] == "collection":
        for f in want["features"]: f.setdefault("properties", None)
    if want != c["geojson"]: print("round trip differs:", c["k"]); sys.exit(1)
    n += 1
print("types-cas.json:", n, "round trips equal to the input")' validation/types-cas.json

# 2
G="validation/buffer/sample.jsonl validation/overlay/sample/a.json validation/overlay/sample/b.json"
{ cat $G; $S -j -I lib/geo-types.spq -c 'where f == "geometry" and not is_error(geo_typed(in)) and in is not null | values {geometry:in}' validation/types-cas.json; } \
  | $S -j -c 'count {g:geometry, i}' - > "$X/g.json"
for v in "values {i, g}" \
         "values {i, g:geo_typed(g)}" \
         "values {i, g:geo_typed(g)} | fuse" \
         "values {i, g:geo_typed(g)} | superfuse" \
         "values {i, g:geo_typed(g)} | fuse | values defuse(this)" \
         "values {i, g:geo_typed(g)} | superfuse | values superdefuse(this)"; do
  $S $L -I validation/types/pilot.spq -s -c "$v | pilot_results" "$X/g.json" > "$X/r.sup"
  if [ -e "$X/r0.sup" ]; then
    cmp -s "$X/r.sup" "$X/r0.sup" || { echo "pilot: $v differs from the GeoJSON form"; diff "$X/r.sup" "$X/r0.sup" | head -6; exit 1; }
  else
    mv "$X/r.sup" "$X/r0.sup"
  fi
done
echo "pilot: $(wc -l < "$X/r0.sup" | tr -d ' ') geometries, same results in the 6 forms"
# the names survive fusion: nameof and is on fused, super and defused values
$S -I lib/geo-types.spq -f line -c '
  values {g:geo_typed(geometry)} | superfuse
  | values {a:nameof(g) == nameof(superdefuse(g)), b:is(g, <Polygon>) == is(superdefuse(g), <Polygon>),
            c:typeof(superdefuse(g)) == typeof(g)}
  | aggregate ok:=and(a and b and c) | values ok ? "names: kept by superfuse and superdefuse" : "names: LOST"' $G
$S -I lib/geo-types.spq -f line -c '
  values {g:geo_typed(geometry)} | fuse
  | values {a:nameof(g) == nameof(defuse(this).g), b:is(g, <Polygon>) == is(defuse(this).g, <Polygon>)}
  | aggregate ok:=and(a and b) | values ok ? "names: kept by fuse and defuse" : "names: LOST"' $G | tee "$X/n"
grep -q LOST "$X/n" && exit 1

# 3
for f in $G validation/fixes/holes.jsonl validation/geostat/polys.jsonl validation/geostat/pts.jsonl; do
  $S -j -c 'values geometry' "$f" > "$X/a.json"
  $S -j -I lib/geo-types.spq -c 'values geo_untyped(geo_typed(geometry))' "$f" > "$X/b.json"
  python3 -I -c '
import json, sys
a = open(sys.argv[1]).read().splitlines(); b = open(sys.argv[2]).read().splitlines()
assert len(a) == len(b) and all(json.loads(x) == json.loads(y) for x, y in zip(a, b)), sys.argv[3]' "$X/a.json" "$X/b.json" "$f"
done
echo "round trip: the layers of validation/ come back as they went in"
