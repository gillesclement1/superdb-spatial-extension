#!/bin/sh
# usage: sh validation/types/validate.sh   (exit 1 on a difference; a few seconds)
# Needs: super on the PATH or $SUPER.
# 1. validation/types-cas.json: GeoJSON values (geometries, features, a collection) through geo_typed,
#    geo_typed_feature and geo_typed_collection, with the expected name of the type (or the error) and the GeoJSON
#    written back (geo_untyped...): exactly the input, foreign members included, its numbers aside (1 becomes 1.0).
#    Public and synthetic, no data of the atlas.
# 2. The migrated functions (validation/types/pilot.spq) give the same results on a geometry in the GeoJSON form,
#    the GeoJSON form fused (members such as bbox present on some rows only), typed, typed then fused (fuse),
#    superfused (superfuse), fused then defused, superfused then superdefused; and the results of the functions that
#    existed before the named types equal those of the base (ffb1b89) (validation/types/base.json), floats to 1e-9 relative,
#    but for the changes listed in validation/types/compare.py.  Geometries: the layers of validation/, the synthetic
#    corpus validation/types/corpus.jsonl (every kind, 3D, bbox, empty, nested collections, foreign members, invalid
#    values) and the geometries of types-cas.json.
# 3. The round trip GeoJSON -> typed -> GeoJSON on the layers of validation/ gives the input back (numbers compared as
#    numbers).
set -eu
export LC_ALL=C
cd "$(dirname "$0")/../.."
S=${SUPER:-super}
X=$(mktemp -d); trap 'rm -rf "$X"' EXIT
L="-I lib/geo-types.spq -I lib/geo.spq -I lib/geo-rel.spq -I lib/st.spq -I lib/st-extra.spq -I lib/geo-formats.spq -I lib/geo-compare.spq -I lib/geo-hull.spq -I lib/geo-lines.spq -I lib/geo-stats.spq -I lib/geo-points.spq"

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
    want = c["in"]
    if c["f"] == "feature" and "properties" not in want: want["properties"] = None
    if "bbox" in want and want["bbox"] is None: del want["bbox"]  # a null bbox is read as none, everywhere
    # a null member coordinates or geometries is read as none (Parquet writes the members a row lacks as null)
    for m in ("coordinates", "geometries"):
        if c["f"] == "geometry" and m in want and want[m] is None: del want[m]
    if c["f"] == "collection":
        for f in want["features"]: f.setdefault("properties", None)
    if want != c["geojson"]: print("round trip differs:", c["k"]); sys.exit(1)
    n += 1
print("types-cas.json:", n, "round trips equal to the input")' validation/types-cas.json
# a layer that mixes kinds comes back from Parquet (kinds whose coordinates have the same depth: Parquet has no union): Parquet writes the members a row lacks as null (coordinates:null in
# a GeometryCollection, geometries:null in a Point), which geo_typed reads as none (RFC 7946, section 7.1 refuses only
# a member that is there)
printf '%s\n' '{"fid":1,"geometry":{"type":"Point","coordinates":[1,2]}}' \
  '{"fid":2,"geometry":{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[3,4]},{"type":"Point","coordinates":[5,6]}]}}' \
  '{"fid":3,"geometry":{"type":"Point","coordinates":[7,8]}}' > "$X/mix.json"
$S -f parquet -o "$X/mix.parquet" -c 'fuse' "$X/mix.json"
$S -I lib/geo-types.spq -j -c 'values {fid, geometry:geo_untyped(geo_typed(geometry))}' "$X/mix.parquet" > "$X/mix-back.json"
cmp -s "$X/mix.json" "$X/mix-back.json" || { echo "Parquet: a mixed layer does not come back:"; diff "$X/mix.json" "$X/mix-back.json"; exit 1; }
echo "Parquet: a layer of Point and GeometryCollection comes back as it went in"

# 2
G="validation/buffer/sample.jsonl validation/overlay/sample/a.json validation/overlay/sample/b.json"
{ cat $G validation/types/corpus.jsonl; $S -j -c 'where f == "geometry" and in is not null | values {geometry:in}' validation/types-cas.json; } \
  | $S -j -c 'count {g:geometry, i}' - > "$X/g.json"
# the typed forms on the valid geometries only (an invalid one is an error once typed)
$S -I lib/geo-types.spq -j -c 'where not is_error(geo_typed(g))' "$X/g.json" > "$X/gv.json"
for v in "all:values {i, g}" \
         "all:values {i, g} | fuse" \
         "valid:values {i, g}" \
         "valid:values {i, g:geo_typed(g)}" \
         "valid:values {i, g:geo_typed(g)} | fuse" \
         "valid:values {i, g:geo_typed(g)} | superfuse" \
         "valid:values {i, g:geo_typed(g)} | fuse | values defuse(this)" \
         "valid:values {i, g:geo_typed(g)} | superfuse | values superdefuse(this)"; do
  set=${v%%:*}; q=${v#*:}; in="$X/g.json"; [ "$set" = valid ] && in="$X/gv.json"
  $S $L -I validation/types/pilot.spq -s -c "$q | pilot_results" "$in" > "$X/r.sup"
  if [ -e "$X/r0-$set.sup" ]; then
    cmp -s "$X/r.sup" "$X/r0-$set.sup" || { echo "pilot: $q differs from the GeoJSON form"; diff "$X/r.sup" "$X/r0-$set.sup" | head -6; exit 1; }
  else
    mv "$X/r.sup" "$X/r0-$set.sup"
  fi
done
# and the layer stored typed (BSUP): the type checker then knows the union of the kinds at compile time
$S -I lib/geo-types.spq -o "$X/gv.bsup" -c 'values {i, g:geo_typed(g)}' "$X/gv.json"
$S $L -I validation/types/pilot.spq -s -c "pilot_results" "$X/gv.bsup" > "$X/r.sup" 2>&1
cmp -s "$X/r.sup" "$X/r0-valid.sup" || { echo "pilot: the layer stored typed differs"; diff "$X/r.sup" "$X/r0-valid.sup" | head -6; exit 1; }
echo "pilot: $(wc -l < "$X/r0-all.sup" | tr -d ' ') geometries ($(wc -l < "$X/r0-valid.sup" | tr -d ' ') valid), same results in the 7 forms and stored typed"
for v in "values {i, g}" "values {i, g} | fuse"; do
  $S $L -I validation/types/compat.spq -j -c "$v | compat" "$X/g.json" > "$X/c.json"
  python3 -I validation/types/compare.py validation/types/base.json "$X/c.json" "$v" || exit 1
done
echo "before: same results as the base (ffb1b89), but for the listed changes"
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

# 4. Features whose members (id, bbox, properties, foreign members) are on some rows only, fused, come back as they
#    went in: a field missing after fuse is not read as an error
$S -j -I lib/geo-types.spq -c 'fuse | values geo_untyped_feature(geo_typed_feature(this))' validation/types/features-partial.jsonl > "$X/f.json"
$S -j -I lib/geo-types.spq -c 'values geo_untyped_feature(geo_typed_feature(this))' validation/types/features-partial.jsonl > "$X/f0.json"
python3 -I -c '
import json, sys
a = [json.loads(x) for x in open(sys.argv[1])]
for f in sys.argv[2:]:
    b = [json.loads(x) for x in open(f)]
    if a != b: print("fused features: not the input back", f); [print(" ", json.dumps(x)[:200]) for x in b]; sys.exit(1)
print("fused features:", len(a), "come back as they went in")' validation/types/features-partial.jsonl "$X/f0.json" "$X/f.json"

# 5. Foreign members are a record (field "foreign", type any), queried in place: their types survive the round trip,
#    typed nulls included, and geo_foreign reads them from a stored typed layer, fused or not
$S -I lib/geo-types.spq -f line -c '
  values {type:"Point", coordinates:[1.,2.], crs:cast(null, <string>), n:cast(null, <int64>), k:{a:1}}
  | values typeof(geo_untyped(geo_typed(this))) == typeof(this) and geo_untyped(geo_typed(this)) == this
         ? "foreign members: types kept, typed nulls included" : "foreign members: CHANGED"' | tee "$X/n"
grep -q CHANGED "$X/n" && exit 1
printf '%s\n' '{"type":"Point","coordinates":[1,2],"crs":null}' '{"type":"Point","coordinates":[3,4]}' \
  '{"type":"Point","coordinates":[5,6],"crs":"EPSG:4326","foo":1}' \
  '{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[1,2],"title":"x"}],"name":"g"}' > "$X/fr.json"
$S -I lib/geo-types.spq -o "$X/fr.bsup" -c 'values geo_typed(this)' "$X/fr.json"
$S -I lib/geo-types.spq -o "$X/frf.bsup" -c 'fuse | values geo_typed(this)' "$X/fr.json"
for f in "$X/fr.bsup" "$X/frf.bsup"; do
  $S -I lib/geo-types.spq -f line -c 'values {k:keys(geo_foreign(this)), c:has(geo_foreign(this), "crs") ? geo_foreign(this).crs : "-"}
    | aggregate s:=collect(this) | values f"{s}"' "$f" > "$X/q"
  [ "$(cat "$X/q")" = '[{k:["crs"],c:null},{k:[]::[string],c:"-"},{k:["crs","foo"],c:"EPSG:4326"},{k:["name"],c:"-"}]' ] ||
    { echo "foreign members: not read in place from $f: $(cat "$X/q")"; exit 1; }
done
echo "foreign members: read in place with geo_foreign, fused or not"

# 6. The format operators (geo_asflatgeobuf, st_asmvtgeom with geo_asmvt, geo_fromflatgeobuf) give the bytes of
#    the base (ffb1b89) in every form, on the valid geometries that FlatGeobuf holds (no nested collection)
$S -I lib/geo-types.spq -j -c 'where g is not null
  | where geo_kind(g) != "GeometryCollection" or len([unnest geo_parts(g) | where geo_kind(this) == "GeometryCollection"]) == 0' \
  "$X/gv.json" > "$X/ops.json"
for q in 'values {i, g}' 'values {i, g} | fuse' 'values {i, g:geo_typed(g)}' 'values {i, g:geo_typed(g)} | fuse'; do
  # (2.0: geo_fromflatgeobuf gives the typed form; its GeoJSON is what 1.x read)
  $S $L -I validation/types/ops.spq -s -c "$q | sort i | ops_results
    | values has(this, 'back') ? {...this, back:[unnest back | values {...this, geometry:geo_untyped(geometry)}]} : this" "$X/ops.json" > "$X/o.sup"
  # (compared as JSON: the typed reader's empty arrays print with their type in SUP, [] ::[[float64]])
  $S -j -c 'values this' "$X/o.sup" > "$X/o.json"; $S -j -c 'values this' validation/types/ops-base.sup > "$X/ob.json"
  cmp -s "$X/o.json" "$X/ob.json" || { echo "formats: $q differs from the base (ffb1b89)"; diff "$X/o.sup" validation/types/ops-base.sup | cut -c1-200 | head -6; exit 1; }
done
echo "formats: FlatGeobuf and MVT bytes of $(wc -l < "$X/ops.json" | tr -d ' ') geometries equal to those of the base (ffb1b89), in 4 forms"
# what the constructors give at 2.0 (_gt_build_t) is what geo_typed makes of what they give now (_gt_build)
$S -I lib/geo-types.spq -f line -c '
  values {k:"Point", c:[1., 2.]}, {k:"LineString", c:[[1., 2.], [3., 4.]]}, {k:"MultiPoint", c:[[1., 2.]]},
         {k:"Polygon", c:[[[0., 0.], [1., 0.], [1., 1.], [0., 0.]]]}, {k:"MultiLineString", c:[[[1., 2.], [3., 4.]]]},
         {k:"MultiPolygon", c:[[[[0., 0.], [1., 0.], [1., 1.], [0., 0.]]]]}, {k:"Point", c:[]::[float64]}
  | values geo_typed(_gt_build(k, c)) == _gt_build_t(k, c)
  | aggregate a:=and(this) | values a ? "constructors: _gt_build_t is geo_typed of _gt_build" : "constructors: DIFFER"' | tee "$X/n"
grep -q DIFFER "$X/n" && exit 1

# 7. 2.0: the constructors and readers, which have no geometry argument to take the form of, give the typed form; its
#    GeoJSON (geo_untyped) is what 1.x gave
$S $L -I lib/geoarrow.spq -I lib/geo-hex.spq -j -c '
  values {f:"st_point", g:st_point(1, 2), j:{type:"Point",coordinates:[1,2]}},
         {f:"st_makepoint", g:st_makepoint(1, 2), j:{type:"Point",coordinates:[1,2]}},
         {f:"st_makeenvelope", g:st_makeenvelope(0, 0, 1, 1), j:{type:"Polygon",coordinates:[[[0,0],[0,1],[1,1],[1,0],[0,0]]]}},
         {f:"st_geomfromtext", g:st_geomfromtext("LINESTRING(0 0, 1 1)"), j:{type:"LineString",coordinates:[[0,0],[1,1]]}},
         {f:"st_geomfromtext collection", g:st_geomfromtext("GEOMETRYCOLLECTION(POINT(1 2))"),
          j:{type:"GeometryCollection",geometries:[{type:"Point",coordinates:[1,2]}]}},
         {f:"st_geomfromewkt", g:st_geomfromewkt("SRID=4326;POINT(1 2)"), j:{type:"Point",coordinates:[1,2]}},
         {f:"st_geomfromwkb", g:st_geomfromwkb(st_asbinary(st_point(1, 2))), j:{type:"Point",coordinates:[1,2]}},
         {f:"st_geomfromewkb", g:st_geomfromewkb(st_asewkb(st_point(1, 2))), j:{type:"Point",coordinates:[1,2]}},
         {f:"st_geomfromgeojson", g:st_geomfromgeojson("{\"type\":\"Point\",\"coordinates\":[1,2]}"), j:{type:"Point",coordinates:[1,2]}},
         {f:"st_linefromencodedpolyline", g:st_linefromencodedpolyline("_p~iF~ps|U"), j:{type:"LineString",coordinates:[[-120.2,38.5]]}},
         {f:"st_pointfromgeohash", g:st_pointfromgeohash("s"), j:null},
         {f:"geo_from_geoarrow", g:geo_from_geoarrow({x:1.,y:2.}, "Point", -1, false), j:{type:"Point",coordinates:[1,2]}}
  | values {f, typed:is(g, <Geometry>), same:j is null or geo_untyped(geo_typed(g)) == geo_untyped(geo_typed(j))}
  | where not (typed and same)' > "$X/c7"
[ -s "$X/c7" ] && { echo "constructors: not typed, or not the GeoJSON of 1.x:"; cat "$X/c7"; exit 1; }
$S $L -I lib/geo-hex.spq -I lib/geo-knn.spq -j -c '
  fork
    ( values {lon:-71.2, lat:46.8} | geo_hex_bin 2000.0 | values {f:"geo_hex_bin", t:is(geometry, <Geometry>)} )
    ( values {geometry:{type:"Point",coordinates:[0.001,0.001]}} | geo_square_grid 0.01 | values {f:"geo_square_grid", t:is(cell, <Geometry>)} )
  | where not t' > "$X/c8"
[ -s "$X/c8" ] && { echo "table operators: not typed:"; cat "$X/c8"; exit 1; }
echo "constructors, readers and the operators that build geometries: the typed form (2.0)"
exit 0
