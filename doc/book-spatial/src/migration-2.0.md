# Migrating to 2.0

>[!NOTE]
> This page is about version 2.0 and keeps the names of 2.x (`st_area`, `geo_typed`, `-I geo-types.spq`).  Their
> names in 3.0 are in [The Two Packages](getting-started/packages.md#from-2x-names-to-30-names).

Version 2.0.0 of the extension (2026-12-23) gives the kinds of geometry their own named
types (`Point`, `MultiPoint`, `LineString`, `MultiLineString`, `Polygon`,
`MultiPolygon`, `GeometryCollection`, in `geo-types.spq`).  A geometry has
two forms: the GeoJSON form, as before, and the typed form, where the kind
is in the value's type (see
[Queries on Typed Geometries](super-sql/typed-geometries.md)).

Every function and operator takes either form.  A geometry computed from an
argument has the form of that argument, so a query on GeoJSON layers gives
the same JSON as before.  GeoJSON stays accepted on input.

## In Short

A query on GeoJSON layers gives the same JSON as before.  What may need an intervention:

| Situation | 1.x | 2.0 | What to do |
|---|---|---|---|
| a command lists the library files by hand | `-I geo.spq -I geo-rel.spq -I st.spq` | stops: `no such type name: "Polygon"` | add `-I geo-types.spq` ([below](#one-more-file--i-geo-typesspq)) |
| a constructor or reader (`st_point`, `st_geomfromtext`, `geo_hex_bin`…) | GeoJSON form | typed form | nothing inside SuperDB; `geo_untyped` or `st_asgeojson` where GeoJSON leaves it ([below](#what-the-constructors-return)) |
| a query reads `geometry.type` | the kind | no such field on the typed form | `geo_kind(geometry)`, on either form |
| expected outputs in SUP | `[0,0]` | `[0.,0.]` for a geometry computed from GeoJSON | update the expected outputs; JSON output is unchanged |
| a geometry of the wrong depth, strings, nulls, a short position | a result, or a failure further on | the error `geo_typed: not a valid …` | a test that checks an error message checks the new one |
| a table operator or a driver meets an invalid geometry | the row left out | the row, with the error as its value | filter with `is_error`, or repair first |
| `geo-overlay.sh` with a side that has no polygon | stops: `empty transaction` | the other side alone, exit 0 | nothing |

**Scripts and tests.**  The changes that break a script are the first and the third rows; those that break a test
are the expected outputs in SUP, the error messages, and the rows that came out where 1.x left them out.  The
details follow.

## One More File: `-I geo-types.spq`

Almost every file now needs `geo-types.spq`: `geo.spq`, `st.spq` and so
almost everything that uses them, `geo-stats.spq` and `geo-points.spq`
included (see `lib/DEPENDS`).  A command that lists its files by hand adds
one option, anywhere among the others:

```text
super -I geo.spq -I geo-rel.spq -I st.spq ...                    # 1.x
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq ...   # 2.0
```

Without it, the query stops before it runs, with errors that name the
missing types and functions:

```text
$ super -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_area(st_makeenvelope(0, 0, 1, 1))"
no such type name: "Polygon" in st.spq at line …, column …:
...
no such function in st.spq at line …, column …:
fn st_area(garea2): ( _st_area_t(garea2, _gt_in(garea2)) )
                                         ~~~~~~~~~~~~~~
```

`scripts/geo-lib.sh`, which the drivers use, reads `lib/DEPENDS` and needs
no change.

## The Round Trip

`geo_typed` turns a GeoJSON geometry into its typed form, and `geo_untyped`
turns it back.  The round trip gives the input back, foreign members
(`crs`, …) and the bbox included:

```sh
super -I geo-types.spq -j -c "values geo_untyped(geo_typed({type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]],bbox:[0,0,1,1],crs:'EPSG:4326'}))"
```
```
{"type":"Polygon","coordinates":[[[0,0],[1,0],[1,1],[0,0]]],"bbox":[0,0,1,1],"crs":"EPSG:4326"}
```

A layer can be stored typed, which halves its size in memory for polygons,
and written out as GeoJSON with `geo_untyped`:

```text
super -I geo-types.spq -o layer.bsup -c "values {...this, geometry:geo_typed(geometry)}" layer.json
super -I geo-types.spq -j -c "values {...this, geometry:geo_untyped(geometry)}" layer.bsup > layer.geojson
```

`geo_typed_feature` and `geo_typed_collection` do the same for a Feature
and a FeatureCollection, and `geo_untyped_feature` and
`geo_untyped_collection` write them back.  Parquet and Arrow take the
GeoJSON form only (see [Parquet and Arrow](super-sql/typed-geometries.md#parquet-and-arrow)).

## What Changes

* **SUP output**: a geometry computed from a GeoJSON argument has float64
  coordinates, printed `[0.,0.]` where 1.x printed `[0,0]`.  JSON output is
  the same.
* **Invalid input is refused earlier**: coordinates of the wrong depth,
  strings, booleans, nulls, or a position of fewer than 2 numbers (`[]`
  or `[x]` in a line or a ring, `[x]` as a Point; `[]` stays the empty
  Point) give "geo_typed: not a valid Polygon" (and the
  like) in every function, where 1.x computed something or failed further
  on.  A script that tests an error message tests the new one.
* **A malformed bbox makes the geometry refused**, more strictly than
  PostGIS, which ignores the bbox.  A `null` bbox is read as none, on a
  geometry, a Feature or a FeatureCollection alike.
* **`coordinates` in a GeometryCollection, or `geometries` in another
  kind**, is refused, with a message that names the member (RFC 7946,
  section 7.1).  A `null` one is read as none: Parquet writes the members
  a row lacks as null, in a layer that mixes kinds.
* **Null gives null** in the writers (`st_asbinary(null)` and the like), as
  PostGIS.
* **The table operators that take polygons** (`geo_area`,
  `geo_point_on_surface`, `geo_maximum_inscribed_circle`,
  `geo_dp_vertices`, `geo_makevalid_segments`) give an error, `{message,
  on}`, for a value that is not a valid geometry (the error of `geo_typed`)
  or of another kind ("geo_area: a Polygon or a MultiPolygon is
  expected"), where 1.x dropped the row: in the value fields of the row
  for the first three (`{pid, a}`, `{pid, x, y}`, `{fid, center, nearest,
  radius}`: a SQL `JOIN` on the key still resolves the columns), as the
  row itself for the two stages.  `geo_point_on_surface` of a
  LineString is that error, and of an empty polygon no row; 1.x gave
  `{x: null, y: null}` for both.  A null or empty geometry gives no row,
  as their pages say.
* **The order of the members**: a geometry computed from a GeoJSON
  argument writes `type`, then `coordinates` (or `geometries`), then
  `bbox`, then the foreign members, whatever their order in the argument
  (`{"type":"Point","bbox":[...],"coordinates":[...]}` comes back with
  `bbox` after `coordinates`).  JSON readers do not depend on it.
* **The drivers of `scripts/`** give the form of their input: GeoJSON in,
  GeoJSON out, byte for byte as 1.x in JSON (in BSUP, `geo-subdivide.sh`
  keeps float64 coordinates); typed in, typed out; never a mix in
  one output (a layer with any GeoJSON geometry gives GeoJSON).
  One rule for every driver: never a row lost without a signal.  A
  geometry that is null or absent, not valid, or of a kind the driver
  does not handle gives its row with the error, where 1.x left it out:
  `{fid, geometry: the error}` from `geo-makevalid.sh` (Polygon and
  MultiPolygon only), `geo-buffer.sh` (not a GeometryCollection),
  `geo-subdivide.sh` (any kind), `geo-concavehull.sh` (not a
  GeometryCollection, not empty); `{g, geometry: the error}` from
  `geo-build.sh -polygons` (Polygon and MultiPolygon, not empty);
  `{a, geometry: the error}` (`{b, …}` for B) from `geo-overlay.sh`
  (Polygon and MultiPolygon only), after the results, by side and fid.
  `geo-overlay.sh` with a side left without a polygon gives the result
  of the other side alone (nothing for an intersection, A for a
  difference) and exit 0, where 1.x stopped with "empty transaction".
  `geo-frechet.sh` gives `d` as an error when a geometry of the pair is
  null or absent (1.x: an error in cascade, "sqrt: error value
  encountered"); an empty one still gives null.  `geo-build.sh` on
  segments, `geo-kmeans.sh` (numbers) and the geocoder (addresses)
  read no geometry.
* **Queries on typed layers**: `geometry.type` does not exist in the typed
  form.  Use `geo_kind(geometry)`, which works on both forms, or
  `nameof(geometry)` on the typed form.  The type checker refuses a field
  that only some kinds have (`coordinates`, `geometries`) outside a
  conditional: `geo_coords` and `geo_parts` read them on either form:

```text
where geometry.type == 'Polygon'                  # 1.x, GeoJSON form only
where geo_kind(geometry) == 'Polygon'             # 2.0, either form
values len(geometry.coordinates)                  # 1.x
values len(geo_coords(geometry))                  # 2.0, either form
```


```sh
super -I geo-types.spq -s -c "values geo_typed({type:'LineString',coordinates:[[0,0],[1,1]]}), {type:'Point',coordinates:[2,3]} | values {kind:geo_kind(this), n:len(geo_coords(this))}"
```
```
{kind:"LineString",n:2}
{kind:"Point",n:2}
```

## What the constructors return

A function that builds a geometry from numbers, text or bytes has no
geometry argument whose form it could follow.  In 2.0 the constructors
and the readers (`st_point`, `st_makepoint`, `st_makeenvelope`,
`st_geomfromtext`, `st_geomfromewkt`, `st_geomfromwkb`,
`st_geomfromewkb`, `st_geomfromgeojson`, `st_pointfromgeohash`,
`st_linefromencodedpolyline`, `geo_fromflatgeobuf`,
`geo_from_geoarrow`), and the operators that build geometries from
numbers (`geo_hex_bin`, `geo_square_grid`, `geo_build_polygons`,
`geo_dp_rebuild`, which rebuilds the simplified polygons from their kept
vertices, …),
return the typed form; 1.x returned the GeoJSON form.  The coordinates
are the same; the kind is in the type instead of the field:

```sh
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_point(-71.2, 46.8)"
```
```
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8]}::Point
```

Every function takes this result as it is.  Where GeoJSON must leave
SuperDB (a map, a web page, a `.geojson` file), call `geo_untyped` at
that boundary, or write it with `st_asgeojson`:

```sh
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -j -c "values geo_untyped(st_point(-71.2, 46.8))"
```
```
{"type":"Point","coordinates":[-71.2,46.8]}
```

An application that needs the 1.x outputs everywhere, for example a
public service whose clients read GeoJSON, can keep them by replacing two
definitions of `geo-types.spq` in its own copy of the library:

```
fn _gt_build(gbk, gbc): ( _gt_build_j(gbk, gbc) )
fn _gt_emit(gem): ( _gt_emit_j(gem) )
```

Every constructor goes through one of these two, so the replacement
gives back the GeoJSON form, byte for byte; the book's examples pass
with it, unchanged from 1.x.  Functions that take a geometry still
return the form of their argument.

## Limits kept from 1.x

* `st_srid` and `st_setsrid` do not check their argument: a value that is
  not a geometry gives a result, not an error, as in 1.x.
* `geo-subdivide.sh` fails after 30 cuts on a square with a hole, as in
  1.x.
* `geo-overlay.sh difference` leaves out an invalid polygon (a bowtie)
  whose result comes out empty, as in 1.x: run `geo-makevalid.sh` before
  the overlay.
