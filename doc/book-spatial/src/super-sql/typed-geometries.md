# Queries on Typed Geometries

A geometry has two forms in the extension (`geo-types.spq`):

- the GeoJSON form, a record whose kind is the string in its `type` field;
- the typed form, a value of a named type per kind (`Point`,
  `MultiPoint`, `LineString`, `MultiLineString`, `Polygon`, `MultiPolygon`,
  `GeometryCollection`), with no `type` field: the kind is in the value's
  type, and every coordinate is a `float64`.

Every function of `st.spq` takes either form, and a geometry it computes
from its argument has the form of that argument.  `geo_typed` turns the
GeoJSON form into the typed form, `geo_untyped` turns it back, for GeoJSON
output.

## From GeoJSON and Back

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed({type:'Point',coordinates:[-71.2,46.8],crs:'EPSG:4326'})"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8],foreign?:{crs:"EPSG:4326"}::any}::Point
```

The members of a GeoJSON geometry other than `type`, `coordinates`,
`geometries` and `bbox` (the "foreign members" of RFC 7946, such as `crs`)
are kept in the optional field `foreign`, a record of those members as they
are, of type `any` (SuperDB's top type, `super(all)`): each geometry keeps
its own members and their types.  The field is absent when there is none.
`geo_untyped` puts them back in their place:

```mdtest-command dir=lib
super -I geo-types.spq -j -c "values geo_untyped(geo_typed({type:'Point',coordinates:[-71.2,46.8],crs:'EPSG:4326'}))"
```
```mdtest-output
{"type":"Point","coordinates":[-71.2,46.8],"crs":"EPSG:4326"}
```

and `geo_foreign` reads them in place, in either form (`{}` when there is
none; on a value of type `any`, a field is reached through `under`, which
`geo_foreign` does):

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_foreign(geo_typed({type:'Point',coordinates:[-71.2,46.8],crs:'EPSG:4326'})).crs"
```
```mdtest-output
"EPSG:4326"
```

`geo_typed_feature` and `geo_typed_collection` type the geometries of a
Feature or a FeatureCollection, and keep their other members as they are;
`geo_untyped_feature` and `geo_untyped_collection` write the `type` field
back.  A value that is not a valid geometry gives an error, `{message, on}`,
the same for `geo_typed` and for every function that reads a geometry.

## The Type Checker and the Union of Kinds

On a layer whose geometries are typed, SuperDB knows the type of the column:
the union of the kinds it holds.  Its type checker then refuses a field that
only some kinds have, such as `coordinates`, which a `GeometryCollection`
does not have:

```mdtest-input layer.json
{"fid":1,"geometry":{"type":"Point","coordinates":[-71.2,46.8]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]],"bbox":[-71.3,46.8,-71.2,46.9]}}
{"fid":3,"geometry":{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[-71.25,46.85]},{"type":"Point","coordinates":[-71.1,46.7]}]}}
```

Once the layer is typed and stored (`super -I geo-types.spq -o ~/typed.bsup
-c "values {fid, geometry:geo_typed(geometry)}" ~/layer.json`), the query
`super -s -c "values {fid, n:len(geometry.coordinates)}" ~/typed.bsup`
stops before it reads a row:

```text
no such field "coordinates": . applied to GeometryCollection in GeometryCollection|LineString|Point at line 1, column 29:
values {fid, n:len(geometry.coordinates)}
                            ~~~~~~~~~~~
```

Three ways around it.  Ask the kind first, in a filter or in a conditional
(the checker accepts the field in the branch where it exists):

```mdtest-command dir=lib
super -I geo-types.spq -o ~/typed.bsup -c "values {fid, geometry:geo_typed(geometry)}" ~/layer.json
super -I geo-types.spq -s -c "where is(geometry, <Point>) | values {fid, x:geometry.coordinates[0]}" ~/typed.bsup
```
```mdtest-output
{fid:1,x:-71.2}
```

Or use the accessors, which take either form and never raise the checker's
error:

| Function | Gives |
|---|---|
| `geo_kind(g)` | the kind, `"Point"` to `"GeometryCollection"` (null for null) |
| `geo_coords(g)` | the coordinates of a geometry that is not a collection; an error for a collection |
| `geo_parts(g)` | the parts, each in the form of `g`: the members of a collection, the points, lines or polygons of a Multi kind, a single geometry as itself |

Their reference, with `geo_typed_as` and the functions for Features, is on the page
[Typed and GeoJSON Forms](functions/geo_types.md).

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values {fid, kind:geo_kind(geometry), parts:len(geo_parts(geometry)), first:geo_coords(geo_parts(geometry)[0])}" ~/typed.bsup
```
```mdtest-output
type Position=[float64]
{fid:1,kind:"Point",parts:1,first:[-71.2,46.8]::Position}
{fid:2,kind:"LineString",parts:1,first:[[-71.3,46.8]::Position,[-71.2,46.9]::Position]}
{fid:3,kind:"GeometryCollection",parts:2,first:[-71.25,46.85]::Position}
```

Or, for a layer of one kind, keep one kind per table (`geo_to_multipolygon`
for areas): the column is then of one named type, and its fields are read
directly.

## Fused Layers

`fuse` gives the rows of a layer one type; a member present on some rows
only (a `bbox`, an `id`, a foreign member) is `missing` on the others.  The
extension reads a missing member as absent, in either form, never as an
error or a value:

```mdtest-command dir=lib
super -I geo-types.spq -j -c "fuse | values {fid, geometry:geo_untyped(geo_typed(geometry))}" ~/layer.json
```
```mdtest-output
{"fid":1,"geometry":{"type":"Point","coordinates":[-71.2,46.8]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.2,46.9]],"bbox":[-71.3,46.8,-71.2,46.9]}}
{"fid":3,"geometry":{"type":"GeometryCollection","geometries":[{"type":"Point","coordinates":[-71.25,46.85]},{"type":"Point","coordinates":[-71.1,46.7]}]}}
```

## Parquet and Arrow

Parquet and Arrow hold neither a named type nor a union, nor the type `any`
of the field `foreign`: a typed geometry cannot be written to them, even
without foreign members.

```text
$ super -I geo-types.spq -f parquet -o layer.parquet -c "values {fid:1, geometry:geo_typed({type:'Point',coordinates:[1,2]})}"
parquetio: unsupported type: super(all)
```

Write the GeoJSON form instead (`geo_untyped`), one kind per column, and
type it again on reading with `geo_typed`: the round trip keeps the
coordinates, the bbox and the foreign members of every row that has them.
Both ways in one command (Parquet on the pipe):

```mdtest-command dir=lib
super -I geo-types.spq -f parquet -c "values {fid:1, geometry:geo_untyped(geo_typed({type:'Polygon',coordinates:[[[0,0],[1,0],[1,1],[0,0]]],crs:'EPSG:4326'}))}" | super -I geo-types.spq -s -c "values {fid, geometry:geo_typed(geometry)}" -
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{fid:1,geometry:{coordinates:[[[0.,0.],[1.,0.],[1.,1.],[0.,0.]]],foreign?:{crs:"EPSG:4326"}::any}::Polygon}
```

A Parquet file has one schema: rows whose members differ must be fused
first (`fuse`), and a member present on some rows only, a foreign member
such as `crs` or a `bbox`, comes back `null` on the others.  A foreign
member `null` is kept as one (its value is read as it is); a `null` bbox is
read as none:

```mdtest-command dir=lib
super -I geo-types.spq -f parquet -c "values {fid:1, geometry:{type:'Point',coordinates:[1,2],crs:'EPSG:4326'}}, {fid:2, geometry:{type:'Point',coordinates:[3,4]}} | values {fid, geometry:geo_untyped(geo_typed(geometry))} | fuse" | super -I geo-types.spq -j -c "values {fid, geometry:geo_untyped(geo_typed(geometry))}" -
```
```mdtest-output
{"fid":1,"geometry":{"type":"Point","coordinates":[1,2],"crs":"EPSG:4326"}}
{"fid":2,"geometry":{"type":"Point","coordinates":[3,4],"crs":null}}
```

A column written without its `type` field (by another tool, or an older
version of the extension) is typed with its known kind by
`geo_typed_as(g, kind)`; a `null` bbox is taken as none:

```mdtest-command dir=lib
super -I geo-types.spq -s -c "values geo_typed_as({coordinates:[[[[0,0],[1,0],[1,1],[0,0]]]], bbox:null}, 'MultiPolygon')"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPolygon={coordinates:[[[Position]]],bbox?:BBox,foreign?:super(all)}
{coordinates:[[[[0.,0.],[1.,0.],[1.,1.],[0.,0.]]]]}::MultiPolygon
```
