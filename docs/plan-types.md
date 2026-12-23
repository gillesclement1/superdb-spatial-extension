# Plan: named types for the kinds of geometry

Status: pilot done on branch `types-geo` (local), 2026-12-22; plan approved the same day: GeoJSON accepted on input
for good, the constructors' outputs typed in version 2.0 of the extension, with the next release of the atlas, the
whole migration before it.  Steps 1 to 4 done (`st.spq`, `st-extra.spq`, `geo-compare`, `geo-hull`, `geo-lines`, the
formats; `geo-points` waits for lot 2); the copilot's review of the pilot
applied (below, "Review of the pilot"); the foreign members are a record (`foreign?:any`).  This page is the plan for the rest of the work, written from what the pilot measured.

## The idea

Today a geometry is a GeoJSON record and its kind is a string: `{type:"Polygon",coordinates:[...]}`, and every
function asks `g.type == "Polygon"`.  The SuperDB team proposed a sum of named types instead (`lib/geo-types.spq`):

```
type Position = [float64]
type Point = {coordinates:Position, bbox?:BBox, foreign?:any}
...
type Geometry = Point | MultiPoint | LineString | MultiLineString | Polygon | MultiPolygon | GeometryCollection
```

The kind is then part of the value's type (`nameof`, `is`, `match`), the coordinates are float64 everywhere (no more
`int64|float64` mixes), and the structure is checked once, on input.  This is the algebraic data model's way: a nominal
sum type instead of a tag in a string, and a fusion that can be inverted (book: [The Tag and the
Type](../doc/book-spatial/src/adm.md#the-tag-and-the-type)).

## What the pilot did

`lib/geo-types.spq`:
- the types above (Feature and FeatureCollection are not named types, see "What does not work");
- `geo_typed(g)`: GeoJSON to typed; idempotent; null gives null; anything that is not a valid geometry gives an error
  value `{message, on}` (not a record, missing or unknown `type`, coordinates of the wrong depth, not numbers, a null
  coordinate, a null or invalid member of a collection).  It is the only function of the extension that reads the
  `type` field to choose a type;
- `geo_untyped(g)`: typed to GeoJSON, `type` from `nameof`, then a cast to the base type (no named type left inside),
  recursive for GeometryCollection; a GeoJSON geometry passes unchanged;
- `geo_typed_feature`, `geo_typed_collection` and their inverses `geo_untyped_feature`, `geo_untyped_collection`;
- the typed vocabulary the migrated functions use: `_gt_is_area`, `_gt_is_line`, `_gt_pts`, `_gt_lines`,
  `_gt_polys`, `_gt_point`, and `_gt_out` (a result goes out in the form of the argument during the transition).

Field order written back: `type`, then `coordinates` (or `geometries`), then `bbox`, then the foreign members; a
Feature or a FeatureCollection: `type`, then its members in the order of the input.  A number comes back as a float64
(`1` is written `1` in JSON, `1.` in SUP).

**Foreign members** (RFC 7946 §6.1: `crs`, `name`, `title`…): decision of 2026-12-22, they are kept, never dropped (no
loss of data, a fusion that can be inverted).  A typed geometry holds them as a record in its optional field
`foreign?:any`: `any` is the top type in super Rust (`super(all)`), each value keeps its own record and its types
(`{crs:"EPSG:4326"}`, `{name:"g"}` in one layer, one named type), and `geo_untyped` spreads it back in place: the round
trip is exact, typed nulls included (`crs:null::string` stays a string null; `defuse`, which the typing uses to read a
fused value, would make it a plain null, so the members are taken from the argument as given unless fuse left some
missing).  The field is absent when there is no member: never an empty record, never a null (the any/null defect
reported to the SuperDB team does not arise).  Queried in place with `geo_foreign(g).crs` (a field of an `any` value
is reached through `under`: `under(g.foreign ?? {}).crs`).  The first version of the review held them as SUP text in a
string: a frankentype, replaced the same day.  Since `any` works here, Feature and FeatureCollection could become
named types too (`properties:any`): to try in step 4.  A Feature or a FeatureCollection
is a plain record and keeps them in place (`name` and `crs` of ogr2ogr, `exceededTransferLimit`…).  In the atlas's
layers they appear only at the collection level.  The functions that compute a new geometry (`st_force2d`,
`st_reverse`…) do not carry them, as before; those that return their argument (`st_envelope` of a point) do.

**Fused GeoJSON** (`fuse` over rows of which some have a `bbox`, an `id` or a foreign member): the absent member is a
`missing` value; `has()` stays true and `.bbox` is an error.  `geo_typed` and the Feature functions read their
argument through `defuse` first (a single place), so a missing member is absent, never an error or a value
(copilot's corpus: 1 448 differences before the fix, an `"id":{"error":…}` written into GeoJSON output).

Migrated (each takes both forms and dispatches on the type, never on the string):

| Family | Functions | File |
|---|---|---|
| measure | `st_area`, `st_length` | `st.spq` |
| accessor | `st_isempty` (used by 19 other functions, still in the GeoJSON form: they keep working) | `st.spq` |
| construction | `st_centroid` (a typed Point inside, the argument's form outside) | `st.spq` |
| points | `st_distance` | `st.spq` |
| predicates | `st_intersects`, `st_contains`, `st_covers` and, through them, `st_disjoint`, `st_within`, `st_coveredby`, `st_containsproperly` | `st.spq` |
| format out | `st_asgeojson` (`type` written from `nameof`), `st_asbinary`, `st_asewkb`, `st_ashexewkb` (the WKB code from the type's name) | `st.spq`, `geo-formats.spq` |
| format in | `st_geomfromwkb`, `st_geomfromewkb` (build typed values, give GeoJSON during the transition) | `geo-formats.spq` |
| polygons | `geo_bbox`, `geo_to_multipolygon` (both used by the atlas's loaders) | `geo.spq` |

Twenty public functions through eleven entry points; about 25 definitions changed; 78 of the 545 places counted below.

Tests (`validation/types/validate.sh`, a step of `validation/run-all.sh`), as of step 1:
1. `validation/types-cas.json`: 45 public, synthetic cases with the expected result (the name of the type or the
   error message, the typed value, the GeoJSON written back): kinds mixed in one file, int and float coordinates, 3D,
   bbox, empty geometries, collections nested two and three deep, null, not a record, unknown type, wrong depth,
   strings and booleans as coordinates, null coordinates, a Feature without geometry, a Feature without properties, a
   FeatureCollection, foreign members at every level, the bbox of a Feature and of a FeatureCollection.  The GeoJSON
   written back must equal the input exactly, foreign members included.  No data of the atlas: usable by the SuperDB
   team as it is;
2. every migrated function gives the same results on 124 geometries (the 59 of `validation/`, the copilot's synthetic
   corpus `validation/types/corpus.jsonl`: every kind, 3D, bbox, empty, nested collections, foreign members, invalid
   values; the geometries of `types-cas.json`) in seven forms: GeoJSON, GeoJSON then `fuse` (members on some rows
   only, a collection in a mixed layer), typed, typed then `fuse`, `superfuse`, `fuse` then `defuse`, `superfuse` then
   `superdefuse` (the typed forms on the 101 valid geometries);
2b. the functions that existed before give the results of `bacd0c3` (`validation/types/bacd0c3.json`), floats to
   1e-9 relative, in the GeoJSON and fused GeoJSON forms; the differences wanted are listed with their reason in
   `validation/types/compare.py` (an invalid geometry gives the error of `geo_typed`; null gives null; `st_makeline`
   and `st_makepolygon` refuse what they cannot build; `st_geometryn` out of range gives null…);
4. Features whose `id`, `bbox` and foreign members are on some rows only, fused, come back as they went in;
3. GeoJSON to typed to GeoJSON gives the input back on every layer of `validation/`, and on four layers outside the
   repository (1 334 MultiPolygons of the municipalities, 304 274 address points, 3 857 Polygons and MultiPolygons of
   a population layer, 88 census subdivisions): 0 differences.

`validation/errors/validate.sh` (the exact errors of the `st_*` functions on unsupported values; 9 cases and 8
functions added by the review: predicates, WKB writers, `geo_bbox`, `geo_to_multipolygon`): a value that is not a
valid geometry gives the error of `geo_typed`, `{message, on}`, the same for every function (it was "st: unsupported
geometry type", "geo_bbox: a Polygon or a MultiPolygon is expected", "st: only point x point…" or "hex: error value
encountered" depending on the function); null gives "st: null geometry" (or null where PostGIS gives null); a
collection where a function takes none, "st: unsupported geometry type".

## Measures (super Rust 4d8853bce+13, Apple M-series, 5 runs, the same each time to 0.01 s)

Time and maximum resident memory (`/usr/bin/time -l`), columnar BSUP input.  "Before": the library at `bacd0c3`;
"GeoJSON": the pilot on the GeoJSON layer (each call types its argument); "typed": the pilot on the layer stored typed.

| Query | Layer | Before | GeoJSON | Typed |
|---|---|---|---|---|
| `st_area` | 1 334 MultiPolygons, 308 628 positions | 0.41 s, 84 MB | 0.37 s, 89 MB | 0.32 s, 54 MB |
| `geo_bbox` | same | 0.10 s, 95 MB | 0.10 s, 92 MB | 0.06 s, 62 MB |
| `st_centroid` | same | 0.18 s, 101 MB | 0.15 s, 97 MB | 0.11 s, 70 MB |
| `geo_to_multipolygon` | same | 0.20 s, 90 MB | 0.21 s, 100 MB | 0.16 s, 58 MB |
| `st_asbinary` | same | 0.60 s, 109 MB | 0.68 s, 117 MB | 0.64 s, 122–132 MB |
| `st_distance` to a point | 304 274 Points | 0.31 s, 39 MB | 0.41 s, 40 MB | 0.36 s, 40 MB |
| `st_intersects` with a point | same | 0.05 s, 32 MB | 0.17 s, 33 MB | 0.11 s, 33 MB |
| same, the point a typed constant | same | | | 0.06 s, 32 MB |
| `st_isempty` | same | 0.05 s, 32 MB | 0.10 s, 32 MB | 0.05 s, 31 MB |
| `geo_typed` alone (`values geometry`: 0.19 s) | same | | 0.23 s, 32 MB | |
| compiling the library, no data | | 0.03 s, 26 MB | 0.04 s, 27 MB | |

Reading (the copilot's measures, `bench.sh`, median of 5 interleaved runs, agree in direction but not in size: −11 to
−58 % of time and −17 to −46 % of memory depending on the function, not −35 to −45 % throughout):
- on polygons the typed form is faster and uses less memory: float64 coordinates instead of `int64|float64` unions,
  no `type` string;
- on points the typing costs about 0.15 µs a point when the layer is GeoJSON (`geo_typed` alone: 0.23 s against 0.19 s to read and write the layer); on a typed layer it is back to the time
  before, provided the other argument is typed too (`st_point` still builds a GeoJSON point, typed again on every row:
  hence 0.11 s instead of 0.06 s);
- `st_asbinary` is 7 to 13 % slower: `nameof` and the part writer, to be looked at when the formats migrate;
- **points in GeoJSON are slower** (the copilot's regression): `st_distance` to a point on 304 274 GeoJSON points,
  0.33 s before, 0.43 s now (0.36 s on a typed layer).  The cost is the typing of both arguments on every row.  A
  constant typed once removes half of it: `const P = geo_typed(st_point(-71.2, 46.8)) values st_distance(geometry, P)`
  takes 0.29 s on a typed layer, less than before.  The book gives that form; `st_point` writes its GeoJSON point
  directly (the typed point then `geo_untyped` cost 0.2 s on these rows).  Remeasured after step 1 (same machine,
  median of 7): `st_area` 0.39 → 0.35 (GeoJSON) → 0.30 s (typed), 75 → 85 → 49 MB; `geo_bbox` 0.07 → 0.08 → 0.04 s;
  `st_centroid` 0.15 → 0.13 → 0.09 s; `st_isempty` on points 0.06 → 0.15 → 0.04 s; `geo_typed` alone on the points,
  0.07 s (0.06 s at the pilot: the foreign members and `defuse` cost 0.01 s).

**Float64 changes the last digits.**  A GeoJSON integer coordinate (`[0,0]`, `[-71,47]`) is an `int64` before the
typing and a `float64` after; the measures computed from it change in the last digits, about 2e-12 relative (an area
of 185 127.899230396 m² becomes 185 127.899230747 m² for one of the corpus's polygons with integer and float
positions mixed).  The comparison with `bacd0c3` allows 1e-9.  An integer beyond 2^53 is no longer exact
(`9007199254740993` is written `9.007199254740992e+15` in WKT).  In the atlas, no release test compares an area, a
length or a centroid to the digit: `tests/spatial/geo-knn.sh` allows 1e-6 on distances, `tests/regression/liste.json`
checks areas with margins (`+ 0.01`, `* 1.01`), `tests/lac/comparer-exact.py` is used for the REQ (no measure).

## Storage and fusion

A mixed layer, 3 857 Polygons and MultiPolygons (122 MB of GeoJSON):

| Stored as | Size | `count()` | `st_area`, pilot |
|---|---|---|---|
| BSUP (columnar), GeoJSON form | 64.73 MB | 0.00 s | 1.06 s, 406 MB (before: 1.06 s, 410 MB) |
| BSUP (columnar), typed | 64.52 MB | 0.00 s | 0.91 s, 229 MB |
| BSUP, typed then `fuse` | 64.52 MB | 0.00 s | 0.92 s, 229 MB |
| BSUP, typed then `superfuse` | 64.52 MB | 0.00 s | 0.88 s, 228 MB |
| BSUP, GeoJSON then `fuse` | 64.53 MB | 0.00 s | 0.91 s, 320 MB (before: 1.00 s, 265 MB) |
| BSUP rows (`-rows`), GeoJSON form | 105.44 MB | 0.66 s, 579 MB | 1.64 s, 610 MB |
| BSUP rows (`-rows`), typed | 75.37 MB | 0.15 s, 208 MB | 0.99 s, 285 MB |
| Parquet, GeoJSON or typed, mixed kinds | refused: `DENSE_UNION` not implemented | | |
| Parquet, one kind (`geo_to_multipolygon`) | 66.37 MB | | |

What follows from it:
- **the lake (columnar BSUP)**: store the layer typed.  Same size, the columnar format fuses by itself; the queries are
  faster and take half the memory.  No explicit `fuse` is needed;
- **row BSUP** (exchanges, small files): typed is 29 % smaller and reads four times faster;
- **Parquet and Arrow**: no union and no named type.  A mixed layer cannot be written; one kind per column
  (`geo_to_multipolygon`) can, but the name is lost (`<{coordinates:[[[[float64]]]],bbox:null|[float64]}>` comes
  back): re-type on reading with a cast to the known kind (`cast(geometry, <MultiPolygon>)`), since there is no `type`
  field left for `geo_typed`.  A helper `geo_typed_as(g, kind)` belongs to the next step;
- **fuse and defuse**: `fuse` turns each geometry into a value of the union (`kind` is "union"), `superfuse` into a
  super value (`typeof` is the subtype); `is`, `nameof` and the migrated functions see through both, and `defuse`
  and `superdefuse` give the named types back intact (tested).  On raw GeoJSON, `fuse` gives `[int64|float64]` unions
  and no names: the cast does not replace fusion, it comes first;
- **geo_untyped stays necessary**: the kind lives in the type's name, and neither `defuse` nor `superdefuse` writes a
  `type` field.  Every GeoJSON output (files for the map, `-j` output, `st_asgeojson`) goes through it;
- **for the SuperDB team**: the cast guided by a discriminator field that Steve is prototyping is `geo_typed`'s body.
  Its inverse (write the type's name into a field, recursively) is what `geo_untyped` does by hand; it would belong in
  the same proposal, so that the round trip is one pair of built-ins.

## What works well, what does not

Works well:
- `is(v, <Polygon>)` is nominal (a MultiLineString with the same structure is not a Polygon) and sees through unions,
  super values and fused values; `is(v, <Geometry>)` is true for every kind: one test for "already typed";
- `cast` to a named type is a structural check for free: a value that does not fit comes back without the name;
- recursion (GeometryCollection in GeometryCollection) works in Rust, three levels deep in the tests;
- `match v when Point ... when Polygon ...` exists in both engines (union dispatch), and `when Point|MultiPoint`
  matches either.

Does not work, or needs care:
- **`cast` is lenient**: `"1.5"` and `true` become float64.  `geo_typed` checks the type of the coordinates before
  the cast (a regular expression on `typeof`), or a string coordinate would pass;
- **a failed cast is not an error**: it returns the record with errors inside and without the name; check with `is`;
- **`any` is not a top type**: in `properties: any`, `any` is read as the name of a new type bound to the first
  value's type, and a null is refused (Rust and Go alike).  So Feature and FeatureCollection are plain records whose
  geometry is typed; worth telling the SuperDB team;
- **the type checker of super Rust**: when the type of the input is known (a BSUP file, a typed literal), a field that
  only some members of a union have is an error at compile time, and the query does not run:
  `unnest geometries | values this.coordinates` fails on a collection that holds a collection.  A branch of a
  conditional (`?:`) is accepted when one branch type-checks; `case`, `coalesce` and function arguments are not.  The
  migrated code reads `coordinates` only in a branch; user queries on typed layers will meet the same error;
- **match hides the function's parameters**: inside a `when` branch `this` is the value and a parameter is a missing
  field; `with` brings them in.  The pilot uses `is` in conditionals instead, which also passes the parameters;
- **`has(v, "bbox")` is true** on an optional field that is absent (`none`); `v.bbox ?? null` gives null there, but on
  a GeoJSON record without the field `??` does not catch the "no such field" error: `has` first;
- **super Go (`e887166fd`, not the production engine)**: `geo_untyped` of a collection nested in a collection panics
  (`index out of range` in `recordExpr`); one level works.  Rust has no such issue.  To check on a recent Go build
  before reporting.

Seen on the way (not caused by the pilot, same before): `st_geomfromwkb(st_asbinary(g))` fails for a
GeometryCollection whose members have different dimensions (2D and 3D).

## Inventory

Counted on `bacd0c3`, comments excluded: 190 tests of the `type` field (`.type ==`, `!=`, `in`, `.type[0:5]`), 47 other
reads of it, 128 GeoJSON records built with a `type`, and 193 calls of the GeoJSON helpers of `st.spq` that dispatch
on it (`_st_chk`, `_st_pts`, `_st_lines`, `_st_polys`, `_st_is_*`, `_st_locate`): 558 places in 16 files (with
`geoarrow.spq`), in 180 definitions (the builds and the files as the copilot counted them: 115 and 15 here before).
After the pilot: 176 tests, 44 reads, 103 builds, 144 helper calls.

Outside `lib/`: 5 places in the extension's `scripts/*.sh`, and two in the atlas, `scripts/geo-aire.sh:49` (a
LineString made a MultiLineString by its `type`) and `scripts/lac/requetes/mcc.spq:65`; to migrate with step 5 and
step 8.

Classes: **mechanical** (replace the test by `is`, the helper by its `_gt_` twin, wrap the result in `_gt_out`),
**delicate** (the result's kind depends on the data, a collection of mixed kinds is built, or a parser builds the
geometry), **to rethink** (table operators and drivers that store geometries in tables or pass them between processes).

| File | Tests / reads / builds / helper calls (before the pilot) | Public functions | Class |
|---|---|---|---|
| `st.spq` | 57 / 22 / 29 / 72 | 53; 20 migrated.  Left: accessors (`st_geometrytype`, `st_dimension`, `st_numgeometries`, `st_geometryn`, rings, `st_pointn`, `st_isclosed`), editors (`st_force2d`, `st_flipcoordinates`, `st_reverse`: `cast(r, typeof(g))` keeps the kind), box (`st_xmin`…, `st_envelope`, `st_expand`), `st_perimeter`, `st_azimuth`, `st_project`, `st_astext`, constructors | mechanical; constructors and `st_multi`, `st_geometryn` delicate (output form) |
| `st-extra.spq` | 56 / 17 / 26 / 58 | 33: `st_transform`, WKT/EWKT input, EWKT/SVG/KML/GML output, geohash, `st_collect`, `st_extent`, sphere distance, closest point, linear referencing, affine, snap to grid, clip by box | output formats and transforms mechanical; WKT parser, `st_collect`, snap and clip delicate |
| `geo-formats.spq` | 26 / 6 / 22 / 0 | 14; 5 migrated.  Left: encoded polylines (mechanical), MVT, FlatGeobuf writer and reader | delicate |
| `geo-lines.spq` | 18 / 2 / 12 / 9 | `st_linelocatepoint`, `st_segmentize`, `st_node`, `st_split`, `st_linemerge`, subdivide | delicate (mixed results) |
| `geo-buffer.spq` | 14 / 0 / 1 / 0 | table operators `geo_buffer_*` (dispatch in pipelines) | to rethink |
| `geo-hull.spq` | 2 / 0 / 11 / 7 | `st_convexhull` (Point, LineString or Polygon by degeneracy), bounding circle, oriented envelope, inscribed circle | delicate |
| `geo-compare.spq` | 2 / 0 / 1 / 16 | Hausdorff, max distance, longest line, Fréchet | mechanical |
| `geo-points.spq` | 2 / 0 / 7 / 9 | geometric median, `st_generatepoints`, centrography | mechanical |
| `geo.spq` | 8 / 0 / 2 / 0 | 2 migrated; `geo_area`, `geo_point_on_surface`, `geo_polygons` (`geometry.type == "Polygon" ? [...]` inside pipelines) | to rethink (table operators) |
| `geo-stats.spq` | 3 / 0 / 0 / 0 | `geo_weights_contig` | mechanical, after lot 2 of the spatial statistics |
| `geo-repair.spq`, `geo-build.spq`, `geo-simplify.spq`, `geo-voronoi.spq`, `geo-hex.spq` | 2 / 0 / 5 / 0 | table operators that write polygons; the drivers `scripts/*.sh` | to rethink |
| `geoarrow.spq` | builds from arrays | `geo_from_geoarrow` | mechanical (build typed directly) |
| `geo-rel`, `geo-area`, `geo-de9im`, `geo-valid`, `geo-knn`, `geo-cluster`, `geo-scan`, `geo-concave`, `geo-overlay`, `geo-geocode` | none directly | read prepared tables or `geometry.coordinates` of a MultiPolygon, which a typed MultiPolygon has too | no change; a test on typed input each |

## Effort and order

The pilot changed about 25 definitions; most of its time went into the shared part (types, `geo_typed`, the typed
vocabulary, the error mapping, the tests, the `-I geo-types.spq` in 225 examples of the book and 7 validation
scripts), which is done.  What is left, measured in sessions like the pilot's (about 25 to 30 definitions, with their
tests, the suite green at the end of each):

1. `st.spq`, the rest (about 45 definitions): 2 sessions.  Mechanical; the constructors' output form is the only
   choice (GeoJSON until the switch);
2. `st-extra.spq` (about 40): 2 sessions, the WKT parser and the clip being the delicate part;
3. `geo-compare`, `geo-points`, `geo-hull`, `geo-lines` (about 45): 2 sessions; then the GeoJSON helpers of
   `st.spq` (`_st_chk`, `_st_pts`…) have no caller left and are removed;
4. the formats left (`geo-formats`, `geoarrow`) and `geo_typed_as` for Parquet: 1 session;
5. the table operators and their drivers (`geo.spq`'s operators, buffer, repair, build, overlay, simplify, voronoi,
   hex, `scripts/*.sh`): 2 sessions, with the decision on what a table holds (below);
6. `geo-stats.spq`, once lot 2 is merged: part of a session;
7. the book (below): 1 to 2 sessions;
8. the atlas (below): 1 session, in a release.

**Real times** (2026-12-22): step 1, `st.spq`, 13 minutes (20:21 to 20:34, 45 places); the copilot's review, 26
minutes (to 21:01), then the four older defects it uncovered, about 10 minutes; the foreign members as a record, 15
minutes (to 21:16); step 2, `st-extra.spq`, 9 minutes (21:16 to 21:25, 33 functions, 56 places: 30
public functions and their typed helpers), the suite green.  The sessions estimated above are far too long for the
mechanical files: a step takes 15 to 30 minutes once the typed vocabulary exists; the time goes to the differences
with bacd0c3, each to be classed as a correction or a defect.

**Step 2 decisions.**  The output formats (`st_asewkt`, `st_assvg`, `st_askml`, `st_asgml`) take any geometry,
nested collections included, as before (`st_asewkt` of a nested collection is now written; `join` refused it); the
other functions refuse a nested collection as `st.spq` does.  A null geometry gives `st: null geometry`, as
`st_astext`, where `st_asewkt` wrote `SRID=4326; EMPTY`; `st_transform(null)`, `st_geomfromtext(null)` and
`st_pointfromgeohash(null)` give null, as PostGIS.  An empty geometry comes back empty from `st_transform`, the affine
functions, the snap and the clip (`st_transform` built errors inside the coordinates).  The pilot of the 7 forms now
also runs on the layer stored typed (BSUP), which is how a user reads a typed layer: the type checker then knows the
union of the kinds at compile time.

**A panic of super Rust found on the way** (for the SuperDB team): the released extension (bacd0c3), `st_transform`
on a fused layer of two points, one 3D and one empty, stops super with `bad union types` (`context.rs:767`), errors of
two depths in one union:

    {"g":{"type":"Point","coordinates":[-71.2,46.8,12]},"i":96}
    {"g":{"type":"Point","coordinates":[]},"i":97}
    super -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-formats.spq -c 'fuse | values st_transform(g, 4326, 32198)' min.json

The migrated `st_transform` returns the empty point before any arithmetic, so the branch no longer meets it; the
defect of super remains, to report with a smaller query.

| 100 000 points, best of 3 | before | GeoJSON | typed (BSUP) |
|---|---|---|---|
| `st_transform` to 32198 | 0.06 s, 41 MB | 0.09 s, 45 MB | 0.06 s, 35 MB |
| `st_asewkt` | 0.08 s, 45 MB | 0.11 s, 48 MB | 0.08 s, 39 MB |
| `st_geohash` | 0.63 s, 59 MB | 0.50 s, 63 MB | 0.48 s, 47 MB |
| `st_translate` | 0.05 s, 42 MB | 0.08 s, 42 MB | 0.05 s, 34 MB |

On GeoJSON points, the reading by `geo_typed` costs 0.03 s per 100 000 (the points regression noted above); the
typed form is as fast as before and lighter.

**Step 3** (2026-12-22, 21:26 to 21:36, 10 minutes): `geo-compare`, `geo-hull`, `geo-lines`, 13 public functions
and `geo_frechet_start`.  `st_node` and `st_split` on a geometry that is not linear now give the error their code
meant (it was lost inside an unnest: an empty collection, or the members that were not lines dropped); a null gives
`st: null geometry`; hulls and circles refuse a coordinate beyond the 1e-7 degree grid (1e300 built a geometry of
errors).  No atlas query uses these functions (searched, read only).  The operators of `st_subdivide` and
`geo_maximum_inscribed_circle` are step 5.

**Step 4** (21:37 to 21:53, 16 minutes, the Feature trial included): the encoded polylines, `st_asmvtgeom` and `geo_asmvt`, `geo_asflatgeobuf` and
`geo_fromflatgeobuf` take both forms.  Their bytes are those of bacd0c3 in four forms (GeoJSON, fused, typed, typed
and fused; 99 geometries, `validation/types/ops.spq`).  `st_asmvtgeom` of a typed geometry gives a typed tile geometry
(its integer coordinates are float64, as every `Position`; `geo_asmvt` writes them back as integers); of a
collection, the refusal of `st_transform`; of an empty geometry, null, as PostGIS.  The constructors of these formats
build through `_gt_build(kind, coordinates)`: GeoJSON until 2.0, at no cost; `_gt_build_t` is the typed form it will
give, tested equal to `geo_typed` of the GeoJSON one.  `geo_typed_as(g, kind)` types a geometry whose kind is known
but not written (a Parquet column).  `geoarrow.spq` is left as it is: it is loaded alone (`-I geoarrow.spq`, no
geo-types), and its GeoJSON output is accepted for good; at 2.0 it takes the dependency and `_gt_build`.

**Parquet refuses a typed geometry**, since the field `foreign?:any` (`parquetio: unsupported type: super(all)`), even
when the field is absent.  With `foreign?:string` a column of one kind could be written (its name lost).  Write
`geo_untyped(g)` to Parquet and type it again on reading (decision of 2026-12-22: `any` is kept, the ADM first; the book shows the round trip; `geo_typed`, or `geo_typed_as` for a column without
`type`).  The atlas writes no geometry to Parquet (searched: it reads Parquet only, Overture and the soils).  For the
SuperDB team: Parquet could write a field of type `any` as its SUP text, or leave an absent optional field out.

**Feature and FeatureCollection as named types** (tried): `type Feature = {id?:any, geometry:Geometry|null,
properties:any, bbox?:BBox, foreign?:any}` works, `properties.name` is read directly (no `under`), but only while
`properties` is required: optional, every read needs `under(properties ?? {})`, which the type checker otherwise
refuses.  A null `properties` (RFC 7946 allows it) fails the cast, the any/null defect; `any|null` does not get around
it.  Measured on 50 000 features of mixed kinds and properties: 1.41 MB stored against 1.23 MB for the plain records
(+15 %), the same times (`where properties.i % 7 == 0`: 0.03 s against 0.02 s; `st_area`: 1.42 s against 1.43 s),
memory +4 MB.  The geometry, already typed, carries the gain; the name of the feature adds only `is(f, <Feature>)`.
Not adopted (decision of 2026-12-22): to try again once the any/null defect is fixed upstream, if a query needs to tell a feature from another record.

About 12 sessions in all.  This is an estimate from one pilot: the delicate files are slower than the pilot's
functions, the mechanical ones faster.  Each step keeps both forms, so the work can stop after any of them.

## Step 5: how the table operators hold geometries (written before the migration, 2026-12-22)

**Where a geometry lives.**  The table operators (overlay, build, buffer, repair, simplify, subdivide, voronoi, hex,
the polygon operators of `geo.spq`, `geo_maximum_inscribed_circle`) and their drivers (`scripts/*.sh`) hold a
geometry in three places only:
1. **at the entry**, the user's rows `{fid, geometry}`, read from a file by the driver and passed on untouched to the
   first operator (`geo_overlay_segments`, `geo_buffer_*`, `geo_makevalid_segments`, `geo_dp_*`, `geo_polygons`,
   `_sd_parts`).  That operator takes the geometry apart into rows of scalars;
2. **between processes and tables**, never a geometry: segments `{l, f, x1, y1, x2, y2}` (int64 on the 1e-7 degree
   grid), cells, nodes, labels, rings as arrays of int64 pairs.  The BSUP files and the tables of the throwaway
   database (`geo_oseg`, `geo_bnode`, `geo_brings`…) hold these, and they do not change with the types.  Two
   exceptions: `geo-subdivide.sh` passes the pieces (geometries) from one round to the next, and `geo-build.sh` makes
   GeoJSON shells for `geo_prepare_locate` (internal, GeoJSON accepted for good: left as it is);
3. **at the exit**, the operator that builds the result (`geo_build_polygons`, `geo_dp_rebuild`, the capsules,
   `geo_voronoi`, `geo_hex_bin`, the boxes of subdivide, the centre of the inscribed circle).

**What changes with the types.**
- entry: each first operator reads its geometry through `_gt_in` (either form, fused or not), with the typed
  vocabulary (`_gt_polys`, `_gt_lines`, `_gt_pts`, `geo_kind`) instead of `geometry.type` and
  `geometry.coordinates`; the filters of the drivers (`where geometry.type == 'Polygon'`) become `geo_kind(...)`,
  which needs the library on those commands (`$I`);
- between processes: nothing;
- exit: a result built from scalars is a constructor's: it goes out through `_gt_build` (GeoJSON until 2.0, typed
  after, all the drivers at once).  A result that is a piece of the input (subdivide's lines) keeps the input's form;
- a typed layer stored in BSUP is passed as it is: the drivers copy `geometry` without looking into it.

**The atlas's patch 02** (`geo-overlay.sh`, `geo-build.sh`, fewer processes): neither script needs a change for the
types (the overlay passes `geometry` to `geo_overlay_segments`; the build reads segments and writes through
`geo_build_polygons`), so both are left as they are and the patch is checked to apply unchanged (`patch --dry-run`
on the migrated scripts, below).  The earlier note that it would break at step 5 assumed edits that turn out to be
unnecessary.

**Done** (21:54 to 22:10, design note included).  Entries: `geo_area`, `geo_point_on_surface`, the buffer
(`_buf_lines`, `_buf_paths`, the pieces' filter), `geo_makevalid_segments`, `geo_dp_vertices`,
`geo_maximum_inscribed_circle`, the subdivide operators (`_sd_box`, `_sd_parts`, the mark, the lines: a piece keeps
the form of its geometry) read through `_gt_in`.  Exits through `_gt_build`: `geo_build_polygons`, `geo_dp_rebuild`,
the capsules, `geo_voronoi`, `geo_hex_polygon`, the boxes of subdivide, the centre and nearest point of the inscribed
circle.  Drivers: `geo-buffer.sh`, `geo-makevalid.sh`, `geo-subdivide.sh` filter with `geo_kind` (and
`geo-buffer.sh` passes `$I` there); `geo-overlay.sh` and `geo-build.sh` unchanged.  The operators that read
`geometry.coordinates` of a MultiPolygon made by `geo_polygons` or `geo_to_multipolygon` (`geo-area`, `geo-rel`,
`geo-valid`, `geo-scan`, the build's segments) need no change: the field is there in both forms.

Tested by `validation/types/drivers.sh` (in run-all.sh): the overlay (intersection, union), the buffer (d > 0 on
points, lines and polygons; d < 0; the capsules), makevalid, subdivide and the build, then `geo_area`,
`geo_point_on_surface`, `geo_maximum_inscribed_circle`, `geo_dp_vertices` and `geo_hex_bin`, on layers stored in BSUP
in four forms (GeoJSON, fused, typed, typed and fused): the rows of the base's drivers on the GeoJSON layer, exactly.
The same with the drivers patched by the atlas's patch 02 (`NEW_TREE`): identical, and `patch --dry-run` applies it
to the migrated scripts unchanged; no new version of the patch is needed.  `geo_area` on 20 000 polygons: 0.28 s,
243 MB before, 0.29 s and 256 MB in either form now.  Found: `count {...this, fid}` on rows that have a `fid` (as
`geo_polygons` does) panics super Rust (`duplicate field`) on a BSUP input, where JSON passes; for the SuperDB list.

## After lot 2 (2026-12-22, 22:10 to 22:36)

**Rebase** of `types-geo` on ffb1b89 (main with lot 2 of the geostatistics): only `lib/DEPENDS` and its copy in the
book conflicted (generated: made again at each commit).  The comparisons take ffb1b89 as their base
(`validation/types/base.json`, `ops-base.sup`, the drivers of `drivers.sh`); its results for the functions compared
are those of bacd0c3, identical.

**geo-points and `geo_weights_contig`** take both forms: `st_geometricmedian` and `geo_geometric_median`,
`st_generatepoints` (the points in the form of g; the same points as before for the same seed), the bounding box of
`geo_square_grid`, built through `_gt_build` (its cells, the outline of `geo_std_ellipse`); `geo_weights_contig`
types its geometry once and refuses an invalid one as "a Polygon or a MultiPolygon is expected".  Tested in the 7
forms against the base (no difference) and, for the operators, in `drivers.sh` (square grid, contiguity on the
overlay's polygons, ellipse): the rows of ffb1b89 in 4 forms.  For a user: `geo-stats.spq` and `geo-points.spq` now need `-I geo-types.spq`, as the other
libraries already migrated (lib/DEPENDS says so); the 38 commands of the book that loaded them and the three
scripts of `validation/geostat/` take it.

## The copilot's review of steps 1 to 6 (0ad20c1), and what was done

Nothing blocking: the round trip on 20 odd cases, the table operators identical to the byte on layers of the atlas,
the break `-I geo-types.spq` an error at compile time, no regression of time or memory.  The six minor findings,
each with its test written first:
1. `coordinates` in a GeometryCollection, or `geometries` in another kind, were dropped in silence: `geo_typed` now
   refuses them, the message names the member (RFC 7946, section 7.1); four cases in `validation/types-cas.json`,
   a nested one included.
2. `bbox: null` in a geometry is read as none, as by `geo_typed_as`: written in the header and above `geo_typed`; two
   cases in `types-cas.json`; `compare.py` lists the change (the old functions carried `"bbox": null` through).
3. Parquet: a member present on some rows only comes back `null` on the others (after `fuse`, which the one schema
   of a Parquet file needs); the book says so, with an executable example (a foreign member `null` is kept as one).
4. Rule 3 of `compare.py` (st_node and st_split: the error for a geometry that is not linear) now also requires an
   input that is not made of lines only (`linear`, computed by `compat.spq` from the input itself, collections
   included): a regression on lines can no longer hide behind it.
5. Rule 10 (an invalid geometry gives the error of `geo_typed`) is meant: a malformed bbox makes the geometry
   refused, more strictly than PostGIS; the Changes page of 2.0 says so.
6. **The differences of 7.6e-13 (`st_area`) and 2.8e-13 (`geo_area`)**, explained.  They come from the input, not
   the code: in 32 of the 300 municipalities, one coordinate is written as an integer in the JSON (47, not 47.0), so
   the ring of the GeoJSON form is an array of a union, `[[float64]|[int64|float64]]`.  The edges' areas are the
   same values in the same order (checked), but SuperDB's vector runtime carries the rows that come from positions
   of different types in separate pieces, and `sum` adds the pieces' partial sums: another order of the additions,
   another last digit.  The typed form makes every coordinate a float64 (`Position`), one type, one piece.  Proof:
   the base (ffb1b89) on the same layer with every coordinate written as a float gives exactly, to the bit, the
   results of the new functions on the original layer, for `st_area` (300 rows) and `geo_area`; the rows that differ
   are exactly those whose input has an integer coordinate (32 of 32).  The new value is the better one: it no
   longer depends on how a number was written.

## Step 7: the book (2026-12-22, 23:19 to 23:35)

A page "Migrating to 2.0" (`migration-2.0.md`, under Changes): what changes, the line `-I geo-types.spq` and the
error without it, the round trip (executable), storing a layer typed, the accessors on either form (executable).
The Changes page of 2.0 (the malformed bbox refused, more strictly than PostGIS, among the rest); `types.md`,
`adm.md` ("The Tag and the Type"), `intro.md` ("Future Directions": what is left is the constructors' typed
outputs), the README.  Every executable example passes.

**Not done then: the constructors' switch (done in step 9).**  `st_point`, `st_makeenvelope`, the readers still return the GeoJSON form.
Flipping `_gt_build` and `_gt_emit` alone (tried on a copy of the book) breaks 12 examples in 10 pages, not the 239
outputs counted: most constructors build their GeoJSON directly (`st_point` writes `{type:"Point", ...}`), so the
switch is a step of its own (every constructor through `_gt_emit` or `_gt_build`, then the outputs of the book,
then the atlas, whose map takes GeoJSON).  For the architect: in 2.0, or in a 2.1.

## Step 8: the atlas, prepared (2026-12-22, 23:32 to 23:55)

Branch `types-2.0` of the atlas, from main (4.4.2), in the worktree `~/atlas-quebec-types`, commit 78a5016, not
pushed, not released.  `scripts/spatial.sh`: `geo-types` first in `ORDRE` and in `lecture`; the spatial statistics
(lots 1 and 2) copied and checked, not in the package; pinned to e552914 (step 7), copied, the patches 01 and 02
applied unchanged, `verifier` identical.  `-I scripts/spatial/geo-types.spq` wherever `geo.spq` is included (12
scripts and the test `geo-knn.sh`).  `scripts/geo-aire.sh:49` reads the kind and the coordinates with `geo_kind` and
`geo_coords`, on either form.  `scripts/lac/requetes/mcc.spq:65` unchanged: it reads the `type` of the raw GeoJSON
files of the raw lake, which the extension neither writes nor types; `geo_kind` there would add the library to a
query of the raw lake for nothing.

Checked: `tests/spatial/` (the loaders of the boundaries, `geo-knn`, `geo-simplifier`), `tests/lac/overture-limites.sh`,
and main's spatial scripts against these on the MRNF boundaries (regions and municipalities: `geo_polygons`, the
scalar functions of the loaders, `geo_point_on_surface`, `geo-aire.sh` in both modes, `geo-localiser.sh`, the
search's read-only subset and the package): the same bytes, except `geo-aire.sh` (areas of intersections), whose
output alternates between two results (19 of 1,726 rows, 9e-13 relative) from one run to the next on main too: the
sums of `geo_intersection_area` follow a join, as the statistics did before lot 2; the new library gives the same two
outputs.  For a later fix of the extension (sort, then sum pairwise, as `_gs_sum`).  Not run: `publier.sh`, the
loaders (they write to the lake), `tests/lac/elections.sh` (the raw lake).

## Determinism of the areas (2026-12-22 23:55 to 2026-12-23 00:02)

`geo_intersection_area`, `geo_area_shares`, `geo_length_in`, `geo_area` and the ranking of the pieces in
`_geo_measure` summed floats after joins and forks with the aggregate's `sum`: the last digits changed from one run to
the next.  Sorting before `collect` is not enough under `super db`: its parallel plan
(`lift_into_par_paths`, Rust engine) splits a `collect` that follows `fork ... | sort` into partial collects, one per
branch, put end to end in the order of the branches (`super -c` is not affected; `collect` itself keeps its input
order across batches; the copilot's correction of the first diagnosis, which blamed the batches): the values are collected, then `_gs_fsum` sorts the array and sums it pairwise
(`_gs_sum`, moved from `geo-stats.spq` to `geo.spq`).  The ranking of the pieces breaks its ties by the whole row.
`geo_build_rings` does the same for `a2` (which orders the holes) with a private copy, `_gb_fsum`, because the
atlas's `geo-build.sh` compiles `geo-build.spq` alone.  Left as they are, on purpose: the fork of `geo_area_shares`
whose sum only gives a sign, the sums of one value and zeros (exact), the integer sums.  Test first:
`validation/determinism/area.sh` (synthetic grids, 10 runs, raw bytes) failed before, passes after (45 runs).
Commit 120d90c.  The spatial statistics of lot 2 sort, then collect, then `_gs_sum`: not proven wrong, but the same
weakness; for a later check.

## Step 9: the constructors' switch (2026-12-23, from 00:02)

Test first: `validate.sh`, part 7, calls the twelve constructors and readers that have no geometry argument
(`st_point`, `st_makepoint`, `st_makeenvelope`, `st_geomfromtext` with a collection, `st_geomfromewkt`,
`st_geomfromwkb`, `st_geomfromewkb`, `st_geomfromgeojson`, `st_linefromencodedpolyline`, `st_pointfromgeohash`,
`geo_from_geoarrow`) and two operators that build from numbers (`geo_hex_bin`, `geo_square_grid`); each must be typed
and its `geo_untyped` must be the GeoJSON of 1.x.  It failed on all of them before.

The change: every constructor goes through `_gt_build` or `_gt_emit` (`st_point`, `_wr_out` of the WKB readers,
the collections of `geo_fromflatgeobuf`, `_ga_fix` of GeoArrow, `st_geomfromgeojson` which now types its input), then
`_gt_build` is `_gt_build_t` and `_gt_emit` returns its argument.  The GeoJSON versions stay, as `_gt_build_j` and
`_gt_emit_j`: an application that must keep the 1.x outputs replaces the two definitions (the atlas does it for
what goes out, see below).  `geoarrow.spq` now needs `geo-types.spq` (the book's commands, `install.md`, the README).

The book: 35 outputs in 21 pages changed.  Checked, not rewritten blindly: (1) the whole book passes with the two
GeoJSON definitions swapped in, unchanged from 1.x, so the only difference is the form; (2) the 35 new outputs were
regenerated by running each page's commands in order, as mdtest does, and read: the `type` field becomes the named
type, coordinates identical, except the integer coordinates of an MVT geometry, now float64 (`[1948.,1.]` for
`[1948,1]`: `Position` is `[float64]`), and, in SUP, the type annotations of the rings and centers (`::Position`).
`migration-2.0.md` gains "What the constructors return" (with the swap), `changes.md` the two entries, `intro.md`
loses the direction now done.

The comparison with ffb1b89: no new difference in value.  `compat.spq` writes every geometry through `geo_untyped`
(`_cu`); `compare.py` says why the form is not compared there and where it is (part 7).  `validate.sh` (formats):
the FlatGeobuf read back is compared as GeoJSON, as JSON (the typed reader's empty arrays print with their type in
SUP).  `drivers.sh`: the hex cells no longer go through `geo_typed` on the way out.  Three cases of other suites read
a constructor's result and compare its value with an expected 1.x output: `validation/fixes` L13 and L16 (WKB read
back) and the geostat edge case of `geo_square_grid` on a grid line; they now compare its `geo_untyped`, each with a
comment (the form is checked by part 7).  `validation/overlay/validate.sh` hands our results to GDAL, which reads
GeoJSON: `geo_untyped` at that boundary (the same areas and gaps as before).  Nothing else in the suite changed.

The atlas (branch `types-2.0`, commit 2f8817e, pinned to 42cd7a1).  Its boundaries, each found and checked:
- **the map** (static maps and the Leaflet map): `scripts/contours.sh` simplifies with `geo-simplifier.sh`, whose
  `geo_dp_rebuild` now gives typed geometries, but its exporter writes its own GeoJSON from the coordinates: the three
  files are the same bytes as main's (`CONTOURS_SORTIE`, 981,270, 4,002,852 and 42,790 bytes);
- **the layers served**: `scripts/couches.sh` does not use the extension; the loaders call `geo_polygons` and scalar
  functions on GeoJSON, which follow their argument: their outputs, `geo_bands` and `geo_boxes` (`geo_prepare_locate`
  in a throwaway lake) and the table `geographie` are the same bytes as main's;
- **the exports**: the contours above are the only GeoJSON files the atlas writes with the extension; `sols-prep.sh`
  reads GeoArrow (now typed) into `geo_scan`, which takes either form, and writes CSV (not run: the IRDA file);
- **the search and SuperLens**: their packages (`spatial.sh lecture` and `paquet`) go out as JSON to the browser and
  to the model, so there the constructors give GeoJSON: `spatial.sh` swaps `_gt_build` and `_gt_emit` for
  `_gt_build_j` and `_gt_emit_j` (and fails if they are not found).  Test first, `tests/spatial/frontiere.sh` (16
  geometries built, JSON and SUP, against 4.4.2): failed without the swap, passes with it; one SUP line differs on
  purpose (`st_geomfromgeojson` reads its text through `geo_typed`: `[1.,2.]` for `[1,2]`; the JSON is the same).
  In `publier.sh`, with `geo-aire-determinisme.sh`.

`geo-aire.sh` (regions x municipalities) differs from main, as expected after the sorted sums: 1,260 of 1,726 rows in
the last digits (at most 5e-5 m2), and one pair that is wrong in both: Côte-Nord x 98904 gives 968,179 km2 on main
and 1,016,395 km2 now, where the municipality has 57,537 km2 and the region 380,560 km2.  A defect of
`geo_intersection_area` already there before 2.0 (the sums of region 09 exceed its area by 910,000 km2), to look
into separately; `cptaq.sh` and `elections-prep.sh` use the same operator.



During the transition (both forms accepted) nothing changes in JSON output.  What changes:
- **one more file**: `-I geo-types.spq`, needed by `geo.spq` and `st.spq` (and so by almost everything); a script that
  lists its `-I` by hand stops with "no such function".  `scripts/geo-lib.sh` reads `lib/DEPENDS` and has nothing to
  change;
- **SUP output**: a geometry computed from a GeoJSON argument comes back with float64 coordinates (`[0.,0.]`, was
  `[0,0]`); JSON output is the same;
- **invalid input is refused earlier**: coordinates of the wrong depth, strings, booleans or nulls give
  "geo_typed: not a valid Polygon" (and the like) where the GeoJSON form computed something or failed further on;
  `st_asbinary(null)` gives null (it did not compile before: the type checker rejected `null.type`);
- **foreign members** are kept by `geo_typed` (field `foreign`) and written back by `geo_untyped`; a function that
  computes a new geometry does not carry them (as before);
- **error messages**: a value that is not a valid geometry gives the error of `geo_typed` in every function; a script
  that tests a message ("st: unsupported geometry type" on an unknown type) must test the new one (none in the atlas);
- **user queries on typed layers**: `geometry.type` no longer exists (use `nameof(geometry)`), and the type checker
  rejects a field that only some kinds have outside a conditional (see above);
- **the atlas's patches** (`scripts/spatial/correctifs/*.diff`): both apply unchanged to 0ad20c1 (`patch -p1
  --dry-run`, no offset, no fuzz): `01-vincenty-arret-au-point-fixe.diff` (`geo.spq`, `st.spq`: `geo_geodesic` and
  its users, which the migration did not touch) and `02-pilotes-moins-de-processus.diff` (the drivers, same rows,
  tested after step 5).

At the switch (end of the transition):
- the constructors and readers (`st_point`, `st_makeenvelope`, `st_geomfromwkb`, `st_geomfromtext`…) return the typed
  form; a GeoJSON output then needs `geo_untyped` (or `st_asgeojson`);
- the decision for the architect: keep accepting GeoJSON on input forever (the cost is the typing, about 0.15 µs a point,
  nothing on typed input) and switch only the outputs, or accept only the typed form.  Recommendation: keep both on
  input, switch the outputs in a version 2.0 of the extension, with the atlas in the same release.

## The book

- `super-sql/types.md`: the types table becomes the named types; the GeometryCollection table (nested collections
  become possible);
- `adm.md`, "The Tag and the Type": the extension now uses the named types; the section's examples can use
  `lib/geo-types.spq` itself; a section on storage and fusion (the table above);
- `intro.md`, "Future Directions": the first item is done;
- `getting-started/install.md`: done in the pilot (the file and its needs);
- a reference page for `geo_typed`, `geo_untyped` and the Feature forms;
- at the switch: the 239 outputs that show a `type` field, in 53 pages (the most in `st_accessors`, `st_constructors`,
  `adm`, the spatial statistics pages, `st_points`, `st_affine`, `st_collections`).

## The atlas

- **loaders**: they write GeoJSON layers to the lake and call `geo_to_multipolygon`, `geo_bbox`, `st_isempty`,
  `st_contains`, `st_distance`, `st_closestpoint`, `st_transform`…  During the transition they run unchanged once
  `geo-types` is in the package; storing the layers typed is a later, separate step (half the memory on polygons);
- **geo layers on the VM**: built by the loaders, so nothing changes until a release carries the new library; GeoJSON
  for the map always goes through `geo_untyped` (or stays GeoJSON in the lake);
- **`scripts/spatial.sh`**: pinned at `8bbf801`; nothing changes until `epingler`.  Then: `geo-types` first in `ORDRE`
  (and in `lecture`, the subset of the search); the patches 01 and 02 apply unchanged (done on the branch `types-2.0` of the atlas, step 8); `verifier` and the release tests on the image, as for every pin;
- the package compiles 0.01 s slower (0.03 s to 0.04 s).
