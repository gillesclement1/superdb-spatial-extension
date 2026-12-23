# Plan: named types for the kinds of geometry

Status: pilot done on branch `types-geo` (local), 2026-12-22.  This page is the plan for the rest of the work, written
from what the pilot measured.

## The idea

Today a geometry is a GeoJSON record and its kind is a string: `{type:"Polygon",coordinates:[...]}`, and every
function asks `g.type == "Polygon"`.  The SuperDB team proposed a sum of named types instead (`lib/geo-types.spq`):

```
type Position = [float64]
type Point = {coordinates:Position, bbox?:BBox}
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

Field order written back: `type`, then `coordinates` (or `geometries`), then `bbox`; a Feature: `type`, `id`,
`geometry`, `properties`, `bbox`; a FeatureCollection: `type`, `features`, `bbox`.  Foreign members (RFC 7946 §6.1,
e.g. `crs`) are dropped; a number comes back as a float64 (`1` is written `1` in JSON, `1.` in SUP).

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

Tests (`validation/types/validate.sh`, a step of `validation/run-all.sh`):
1. `validation/types-cas.json`: 36 public, synthetic cases with the expected result (the name of the type or the
   error message, the typed value, the GeoJSON written back): kinds mixed in one file, int and float coordinates, 3D,
   bbox, empty geometries, collections nested two and three deep, null, not a record, unknown type, wrong depth,
   strings and booleans as coordinates, null coordinates, a Feature without geometry, a Feature without properties, a
   FeatureCollection.  No data of the atlas: usable by the SuperDB team as it is;
2. the pilot's functions give the same results on 55 real-world geometries of `validation/` in six forms: GeoJSON,
   typed, typed then `fuse`, `superfuse`, `fuse` then `defuse`, `superfuse` then `superdefuse`;
3. GeoJSON to typed to GeoJSON gives the input back on every layer of `validation/`, and on four layers outside the
   repository (1 334 MultiPolygons of the municipalities, 304 274 address points, 3 857 Polygons and MultiPolygons of
   a population layer, 88 census subdivisions): 0 differences.

`validation/errors/validate.sh` (the exact errors of the `st_*` functions on unsupported values) gives the same
results, unchanged: the migrated functions keep every error message of the GeoJSON form.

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

Reading:
- on polygons the typed form is faster (−20 to −40 %) and uses less memory (−35 to −40 %): float64 coordinates
  instead of `int64|float64` unions, no `type` string;
- on points the typing costs about 0.15 µs a point when the layer is GeoJSON (`geo_typed` alone: 0.23 s against 0.19 s to read and write the layer); on a typed layer it is back to the time
  before, provided the other argument is typed too (`st_point` still builds a GeoJSON point, typed again on every row:
  hence 0.11 s instead of 0.06 s);
- `st_asbinary` is 7 to 13 % slower: `nameof` and the part writer, to be looked at when the formats migrate.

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
reads of it, 115 GeoJSON records built with a `type`, and 193 calls of the GeoJSON helpers of `st.spq` that dispatch
on it (`_st_chk`, `_st_pts`, `_st_lines`, `_st_polys`, `_st_is_*`, `_st_locate`): 545 places in 15 files, in 180
definitions.  After the pilot: 176 tests, 44 reads, 103 builds, 144 helper calls.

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

About 12 sessions in all.  This is an estimate from one pilot: the delicate files are slower than the pilot's
functions, the mechanical ones faster.  Each step keeps both forms, so the work can stop after any of them.

## Risks, and what changes for a user

During the transition (both forms accepted) nothing changes in JSON output.  What changes:
- **one more file**: `-I geo-types.spq`, needed by `geo.spq` and `st.spq` (and so by almost everything); a script that
  lists its `-I` by hand stops with "no such function".  `scripts/geo-lib.sh` reads `lib/DEPENDS` and has nothing to
  change;
- **SUP output**: a geometry computed from a GeoJSON argument comes back with float64 coordinates (`[0.,0.]`, was
  `[0,0]`); JSON output is the same;
- **invalid input is refused earlier**: coordinates of the wrong depth, strings, booleans or nulls give
  "geo_typed: not a valid Polygon" (and the like) where the GeoJSON form computed something or failed further on;
  `st_asbinary(null)` gives null (it did not compile before: the type checker rejected `null.type`);
- **foreign members** of a geometry are dropped by the functions that return geometries (as before for most of them);
- **user queries on typed layers**: `geometry.type` no longer exists (use `nameof(geometry)`), and the type checker
  rejects a field that only some kinds have outside a conditional (see above);
- **the atlas's patches** (`scripts/spatial/correctifs/*.diff`) are made against `geo.spq` and `st.spq`: the first one
  will not apply after the migration and must be made again.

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
  (and in `lecture`, the subset of the search); the patch `01-vincenty-arret-au-point-fixe.diff` made again on the new
  `geo.spq` and `st.spq`; `verifier` and the release tests on the image, as for every pin;
- the package compiles 0.01 s slower (0.03 s to 0.04 s).
