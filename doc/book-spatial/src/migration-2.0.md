# Migrating to 2.0

Version 2.0 of the extension gives the kinds of geometry their own named
types (`Point`, `MultiPoint`, `LineString`, `MultiLineString`, `Polygon`,
`MultiPolygon`, `GeometryCollection`, in `geo-types.spq`).  A geometry has
two forms: the GeoJSON form, as before, and the typed form, where the kind
is in the value's type (see
[Queries on Typed Geometries](super-sql/typed-geometries.md)).

Every function and operator takes either form.  A geometry computed from an
argument has the form of that argument, so a query on GeoJSON layers gives
the same JSON as before.  GeoJSON stays accepted on input.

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
no such type name: "Polygon" in st.spq at line 240, column 87:
...
no such function in st.spq at line 433, column 42:
fn st_area(garea2): ( _st_area_t(garea2, _gt_in(garea2)) )
                                         ~~~~~~~~~~~~~~
```

`scripts/geo-lib.sh`, which the drivers use, reads `lib/DEPENDS` and needs
no change.

## The Round Trip

`geo_typed` turns a GeoJSON geometry into its typed form, and `geo_untyped`
turns it back.  The round trip gives the input back, foreign members
(`crs`, …) and the bbox included:

```mdtest-command dir=lib
super -I geo-types.spq -j -c "values geo_untyped(geo_typed({type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]],bbox:[0,0,1,1],crs:'EPSG:4326'}))"
```
```mdtest-output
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
  strings, booleans or nulls give "geo_typed: not a valid Polygon" (and the
  like) in every function, where 1.x computed something or failed further
  on.  A script that tests an error message tests the new one.
* **A malformed bbox makes the geometry refused**, more strictly than
  PostGIS, which ignores the bbox.  A `null` bbox is read as none.
* **`coordinates` in a GeometryCollection, or `geometries` in another
  kind**, is refused, with a message that names the member (RFC 7946,
  section 7.1).
* **Null gives null** in the writers (`st_asbinary(null)` and the like), as
  PostGIS.
* **Queries on typed layers**: `geometry.type` does not exist in the typed
  form.  Use `geo_kind(geometry)`, which works on both forms, or
  `nameof(geometry)` on the typed form.  The type checker refuses a field
  that only some kinds have (`coordinates`, `geometries`) outside a
  conditional: `geo_coords` and `geo_parts` read them on either form:

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed({type:'LineString',coordinates:[[0,0],[1,1]]}), {type:'Point',coordinates:[2,3]} | values {kind:geo_kind(this), n:len(geo_coords(this))}"
```
```mdtest-output
{kind:"LineString",n:2}
{kind:"Point",n:2}
```

The constructors and the readers (`st_point`, `st_makeenvelope`,
`st_geomfromtext`, `st_geomfromwkb`, …) still return the GeoJSON form in
2.0.  The book's other pages are unchanged: their examples run on GeoJSON.
