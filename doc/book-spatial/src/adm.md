# Spatial Data in the Algebraic Data Model

SuperDB is built on the [algebraic data model](https://superdb.org/adm.html)
(ADM): a single type system in which a relational row (a record, a product
type) and a JSON value (a sum type) are both special cases
([Enter Algebraic Data](https://superdb.org/adm.html#enter-algebraic-data)).
This chapter shows what the ADM means for spatial data, following the three
principles of the extension: geometry as data, spatial processing as
queries, and spatial indexes as tables.  It ends with a comparison with the
way most spatial databases are built.  Each section points to the matching
part of the SuperDB book; if the ADM is new to you, read
[its chapter](https://superdb.org/adm.html) first.

## Geometry as Data

A point in Québec City, written in GeoJSON:
```
{"type":"Point","coordinates":[-71.2,46.8]}
```
The extension adds no geometry type to the engine.  A geometry, as it comes
from a file, is a
[GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946) geometry, read as
an ordinary SuperDB [record](https://superdb.org/super-sql/types/record.html),
and its type is an ordinary record type that SuperDB infers, prints and
checks like any other ([typeof](https://superdb.org/super-sql/functions/types/typeof.html)
returns it as a [type value](https://superdb.org/super-sql/types/type.html)).
(Since 2.0 the library also declares a named type per kind, in SuperSQL,
for the typed form: see [The Tag and the Type](#the-tag-and-the-type).)
The point, a line, a polygon and their multi forms:

```mdtest-input geometries.json
{"type":"Point","coordinates":[-71.2,46.8]}
{"type":"MultiPoint","coordinates":[[-71.2,46.8],[-71.1,46.9]]}
{"type":"LineString","coordinates":[[-71.2,46.8],[-71.1,46.9]]}
{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}
{"type":"MultiPolygon","coordinates":[[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]]}
```
```mdtest-command
super -s -c "values typeof(this)" geometries.json
```
```mdtest-output
<{type:string,coordinates:[float64]}>
<{type:string,coordinates:[[float64]]}>
<{type:string,coordinates:[[float64]]}>
<{type:string,coordinates:[[[float64]]]}>
<{type:string,coordinates:[[[[float64]]]]}>
```

The depth of the coordinate arrays is part of the type: a point holds one
position, a line an array of positions, a polygon an array of rings, a
multipolygon an array of polygons.  The
[arrays](https://superdb.org/super-sql/types/array.html) nest like the
geometry they describe, and nothing about them is hidden from the language.

### A Layer Is a Collection of Types

In the ADM a collection need not have one type
([Types, Not Tables](https://superdb.org/adm.html#types-not-tables)).  A
layer that mixes points, lines and polygons is simply data of several
types, which SuperDB stores as such, without a common column type and
without padding:

```mdtest-command
super -s -c "aggregate count() by t:=typeof(coordinates) | sort t" geometries.json
```
```mdtest-output
{t:<[float64]>,count:1}
{t:<[[float64]]>,count:2}
{t:<[[[float64]]]>,count:1}
{t:<[[[[float64]]]]>,count:1}
```

The count of 2 is the MultiPoint and the LineString: both are arrays of
positions, so they share one type (see [The Tag and the Type](#the-tag-and-the-type)).
The count is of shapes of arrays, not of kinds of geometry.

For columnar storage and for type checking, SuperDB fuses these types into
one that describes the whole layer, as the ADM chapter does with its shapes
([Shapes in SuperDB](https://superdb.org/adm.html#shapes-in-superdb),
[Type Fusion](https://superdb.org/super-sql/type-fusion.html),
the [fuse](https://superdb.org/super-sql/operators/fuse.html) operator):

```mdtest-command
super -s -c "aggregate fuse(this)" geometries.json
```
```mdtest-output
<{type:string,coordinates:[float64|[float64|[float64|[float64]]]]}>
```

The fused type is a [union](https://superdb.org/super-sql/types/union.html)
at every level of nesting.  The fusion is invertible: each geometry keeps
its own type and comes back exactly as it went in.  Schema inference in a
relational system has no such inverse.

### Parts Are Reached With Ordinary Operators

The parts of a geometry are reached with the
ordinary operators of SuperSQL: the
[dot](https://superdb.org/super-sql/expressions/dot.html),
[index](https://superdb.org/super-sql/expressions/index.html) and
[slice](https://superdb.org/super-sql/expressions/slices.html) expressions,
and [unnest](https://superdb.org/super-sql/operators/unnest.html) where
PostGIS has `ST_Dump` or `ST_DumpRings` (in SQL, a lateral join:
[Unnest Instead of Lateral Joins](https://superdb.org/adm.html#unnest-instead-of-lateral-joins)).
A square with a square hole, then the number of points of each of its
rings, the shell first:

```mdtest-input holed.json
{"fid":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[4,0],[4,4],[0,4],[0,0]],[[1,1],[1,2],[2,2],[2,1],[1,1]]]}}
```
```mdtest-command
super -s -c "from holed.json | unnest ring:=geometry.coordinates with fid | values {fid, points:len(ring)}"
```
```mdtest-output
{fid:1,points:5}
{fid:1,points:5}
```

Each ring repeats its first position to close, so a square ring has 5
points.  The shell comes first only because `unnest` keeps the order of the
array, where GeoJSON puts it.  On a MultiPolygon, `geometry.coordinates`
holds polygons, not rings, and a second `unnest` is needed.

### Errors Are Values

A function given a value it cannot handle returns a first-class
[error](https://superdb.org/super-sql/types/error.html) that carries the
offending value, not `NULL`.  The error travels with the data, and a query
can test for it with
[is_error](https://superdb.org/super-sql/functions/errors/is_error.html) or
[has_error](https://superdb.org/super-sql/functions/errors/has_error.html)
(see [Error Functions](https://superdb.org/super-sql/functions/errors/intro.html)):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_npoints({type:'Circle',coordinates:[-71.2,46.8],radius:100})"
```
```mdtest-output
error({message:"geo_typed: unknown geometry type",on:{type:"Circle",coordinates:[-71.2,46.8],radius:100}})
```

The error says why, and its `on` field holds the circle itself.  Every
function reads its argument through `geo_typed` (see
[Queries on Typed Geometries](super-sql/typed-geometries.md)), so a value
that is not a valid geometry gives the error of `geo_typed`, the same for
every function.  A null
gives `"st: null geometry"` and, where a function has no value to give
(the bounding box or the distance of an empty geometry), an empty one gives
`"st: empty geometry"`: a wrong subtype, an empty geometry and a missing
value do not look alike.

### Exact Coordinates

Coordinates are longitude and latitude in degrees (WGS 84), as GeoJSON
requires: there is no SRID (`st_transform` converts to and from projected
systems; see [Which System Is a Geometry In?](geospatial/coordinates.md#which-system-is-a-geometry-in)).  They are ordinary database
[float64 numbers](https://superdb.org/super-sql/types/numbers.html).  For
every test of position (which side of an edge a point lies on, whether two
edges cross), the extension rounds them to a grid of 1e-7 degree (1.1 cm
north–south, less east–west away from the equator: 0.76 cm at 46.8° N)
and computes with `int64` integers.  The tests are then exact on the
rounded coordinates: a point on a boundary is on the boundary, where
binary floating point may put it on either side.  The rounding itself
moves a position by up to half a step: a point 3 mm inside a boundary can be
reported on it.  Measures (areas, lengths, distances) are computed in
`float64` on the WGS 84 ellipsoid, or in the plane for projected
coordinates (see [Measuring on a Curved Earth](geospatial/measuring.md)).

## Spatial Processing as Queries

A spatial question is a SuperSQL query: it reads layers, joins them and
writes the result, with the ordinary operators of the language.

A layer is read from JSON, CSV, Parquet or [BSUP](https://superdb.org/formats/bsup.html)
like any other data, and written back the same way
([Input](https://superdb.org/command/input.html),
[Output](https://superdb.org/command/output.html)): GeoJSON is the input
and the output format, and [GeoParquet](super-sql/operators/geo_geoarrow.md)
is converted on input.

### Missing Is Not Null

A point that falls in no region is a different thing from a region whose
name is unknown.  SQL's `LEFT JOIN` pads both with `NULL`; in SuperSQL an
unmatched row simply has no `right` field, and the query says what to do
about it ([Join Is Record Composition](https://superdb.org/adm.html#join-is-record-composition),
[No NULL Surprises](https://superdb.org/adm.html#no-null-surprises),
[None and Missing](https://superdb.org/super-sql/types/none.html),
[ok](https://superdb.org/super-sql/functions/generics/ok.html)).  Two
squares, West and East, and three points, one of them outside both:

```mdtest-input regions.json
{"fid":1,"name":"West","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"fid":2,"name":"East","geometry":{"type":"Polygon","coordinates":[[[-71.2,46.8],[-71.1,46.8],[-71.1,46.9],[-71.2,46.9],[-71.2,46.8]]]}}
```
```mdtest-input points.json
{"pid":1,"lon":-71.25,"lat":46.85}
{"pid":2,"lon":-71.15,"lat":46.95}
{"pid":3,"lon":-71.12,"lat":46.81}
```
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/points.json'
  | left join (from '$HOME/regions.json') on st_contains(right.geometry, st_point(left.lon, left.lat))
  | values {pid:left.pid, region:right.name.ok() ?? 'outside'}
  | sort pid"
```
```mdtest-output
{pid:1,region:"West"}
{pid:2,region:"outside"}
{pid:3,region:"East"}
```

Point 2 lies north of both squares (latitude 46.95, above 46.9), so its
row has no `right` field and the query names it "outside".  `st_contains`
leaves out the boundary: a point on the shared meridian -71.2 would also be
"outside", where `st_intersects` would match it to both squares, in two rows.

The join's result is a record with a `left` and a `right` field, not one
wide row: the point and the region keep their own types, and the geometry
of the region never has to be spread into the point's columns.  (A scalar
predicate in `on` is a nested loop, fine for small inputs; see
[Joining on a Spatial Predicate](joins.md) for layers.)

## Spatial Indexes as Tables

The work the extension derives from geometries is made of values too.
The tables that play the part of a spatial index (edges, bands, boxes,
see [geo_prepare](super-sql/operators/geo_prepare.md)) are ordinary database
[tables](https://superdb.org/database/intro.html) of records with integer
coordinates, which any query can read, and the predicates are joins on
their keys ([join](https://superdb.org/super-sql/operators/join.html),
[JOIN in SQL](https://superdb.org/super-sql/sql/join.html)).  There is no
access method to learn, and nothing a query cannot see.  The coarse index
that a filter by box needs is made the same way, of a box stored in each
geometry, a sort order and the storage's zone maps (see
[Spatial Indexing the ADM Way](spatial-indexing.md)).

## The Tag and the Type

The first output above shows a limit of GeoJSON: a MultiPoint and a
LineString have the same record type, and so do a MultiLineString and a
Polygon.  Their structure alone does not tell them apart, which is why
GeoJSON carries the kind in a `type` field, as a string: the same
convention as the `"type"` field of the ADM chapter's shapes, and one of
the conventions an application uses to write a sum type's tag into JSON
([The Algebraic Boomerang](https://superdb.org/adm.html#the-algebraic-boomerang)).
The extension reads that field on GeoJSON input, as GeoJSON readers do.

The ADM has a better place for that information: the type itself.  A
[named type](https://superdb.org/super-sql/types/named.html) per kind of
geometry (declared with a [type declaration](https://superdb.org/super-sql/declarations/types.html))
makes the kind part of the value's type, so that SuperDB knows it without
reading a string.  [cast](https://superdb.org/super-sql/functions/types/cast.html)
gives a value its named type, and
[nameof](https://superdb.org/super-sql/functions/types/nameof.html) reads
it back:

```mdtest-command
super -s -c "
type MultiPoint = {type:string,coordinates:[[float64]]}
type LineString = {type:string,coordinates:[[float64]]}
where type in ['MultiPoint','LineString']
| values case type when 'MultiPoint' then cast(this, <MultiPoint>) else cast(this, <LineString>) end
| values {kind: nameof(this), t: typeof(this)}" geometries.json
```
```mdtest-output
type MultiPoint={type:string,coordinates:[[float64]]}
{kind:"MultiPoint",t:<MultiPoint>}
type LineString={type:string,coordinates:[[float64]]}
{kind:"LineString",t:<LineString>}
```

`-s` prints a named type's definition before its first value.  The cast
checks the structure, not the tag: a MultiPoint cast to `<LineString>` is
accepted too, the two types being identical, so a name is only as right as
the `case` that chose it.

Once the kind is in the type, the `type` field has nothing left to say.
Each variant can be just its coordinates, and a query dispatches on the
name, not on a string inside the data:

```mdtest-command
super -s -c '
type Point = {coordinates:[float64]}
type LineString = {coordinates:[[float64]]}
type Polygon = {coordinates:[[[float64]]]}
where type in ["Point","LineString","Polygon"]
| values case type when "Point" then cast({coordinates}, <Point>)
                   when "LineString" then cast({coordinates}, <LineString>)
                   else cast({coordinates}, <Polygon>) end
| values {kind:nameof(this),
          vertices:case nameof(this) when "Point" then 1
                                     when "LineString" then len(coordinates)
                                     else len(coordinates[0]) end}' geometries.json
```
```mdtest-output
{kind:"Point",vertices:1}
{kind:"LineString",vertices:2}
{kind:"Polygon",vertices:4}
```

The polygon has 4 vertices because its ring, a triangle, repeats its first
position to close.  The `where` drops the MultiPoint and the MultiPolygon:
each kind a layer holds needs a variant of its own.

A layer typed this way on input is a sum of named variants,
`Point|LineString|Polygon|…`, the shape the ADM is built for: in the ADM
chapter's terms, the Rust `enum` of geometries, with one variant per kind
([Unions](https://superdb.org/super-sql/types/union.html),
[union dispatch](https://superdb.org/super-sql/types/union.html#union-dispatch),
[sum_type](https://superdb.org/super-sql/functions/types/sum_type.html)).
Since version 2.0 the extension uses named types, declared in
`geo-types.spq`, without a `type` field; it still reads the `type` tag of
GeoJSON input, once, to type it (see
[Queries on Typed Geometries](super-sql/typed-geometries.md) and
[Migrating to 2.0](migration-2.0.md)).

## Comparison: The Spatial Frankentype

The SuperDB book starts from an observation about JSON in relational
databases: SQL absorbed JSON by embedding it as a column type with a type
system of its own, and the two halves never fit together
([The Mismatch](https://superdb.org/adm.html#the-mismatch)).  SuperDB calls
that juxtaposition a
[_frankentype_](https://superdb.org/adm.html#the-frankentype).  Spatial data
is the oldest frankentype of all.

Almost every database that handles geometry does it the same way: one
column type, `geometry` (PostGIS, SQL Server, MySQL and others),
`SDO_GEOMETRY` (Oracle) or `GEOGRAPHY` (BigQuery, Snowflake), and inside it
a complete second type system:
* **its own subtypes**: Point, LineString, Polygon, their Multi forms and
  GeometryCollection, with or without Z and M dimensions;
* **its own metadata**: an SRID that says how to read the coordinates;
* **its own serialization**: WKB and WKT, with EWKB and EWKT for the SRID;
* **its own functions**: several hundred `ST_*` functions, often twice,
  once for `geometry` and once for `geography`;
* **its own index**: a GiST or R-tree access method built for that type
  only.

A table of regions is then
```sql
CREATE TABLE regions (code TEXT, name TEXT, geom geometry(MultiPolygon, 4326))
```
and, written as a type
([Relational Schema as a Type](https://superdb.org/adm.html#relational-schema-as-a-type)),
a row is
```
{code:string,name:string,geom:geometry}
```
The outer part belongs to SQL.  The `geometry` inside it is opaque to SQL,
and every mismatch of the JSON frankentype is found again:
* **the type checker is blind inside.**  The typmod
  `geometry(MultiPolygon, 4326)` is a constraint checked on insert, not a
  type the language reasons with: an expression's result is just `geometry`,
  and nothing checks that a function receives a polygon rather than a line;
* **the subtype is a string.**  To know what a value is, a query calls
  `ST_GeometryType(geom)` and compares the answer with `'ST_Polygon'`;
  to reach the parts it calls `ST_Dump`, `ST_GeometryN` or
  `ST_ExteriorRing`, a path language of its own;
* **two worlds need bridges.**  Moving between planar and geodesic
  measures means casting to another frankentype, `geom::geography`, with
  its own, smaller set of functions;
* **failures come back as `NULL`** or as an exception at run time: a
  function given the wrong subtype, an empty geometry and a missing value
  look alike.

Each of these has an answer in the ADM, given in the sections above:

| Spatial frankentype | ADM | SuperDB book |
|---|---|---|
| one opaque `geometry` column type | a geometry is an ordinary record, with a type SuperDB infers | [Records](https://superdb.org/super-sql/types/record.html), [Data Model](https://superdb.org/formats/model.html) |
| layers of mixed kinds forced into one column type | values of several types, fused for storage without loss | [Type Fusion](https://superdb.org/super-sql/type-fusion.html), [Shapes in SuperDB](https://superdb.org/adm.html#shapes-in-superdb) |
| `ST_Dump`, `ST_GeometryN`, a path language of its own | the ordinary operators: dot, index, `unnest` | [unnest](https://superdb.org/super-sql/operators/unnest.html), [Unnest Instead of Lateral Joins](https://superdb.org/adm.html#unnest-instead-of-lateral-joins) |
| `NULL` for every kind of failure | first-class errors, and `missing` distinct from `null` | [Errors](https://superdb.org/super-sql/types/error.html), [No NULL Surprises](https://superdb.org/adm.html#no-null-surprises) |
| the subtype as a string, `ST_GeometryType` | named types and sum types | [Named Types](https://superdb.org/super-sql/types/named.html), [Unions](https://superdb.org/super-sql/types/union.html) |
| a spatial index, a special access method | ordinary tables of keys, joined on equality | [join](https://superdb.org/super-sql/operators/join.html), [Join Is Record Composition](https://superdb.org/adm.html#join-is-record-composition) |

## Further Reading in the SuperDB Book

* [The Algebraic Data Model](https://superdb.org/adm.html), the whole chapter
* [Data Model](https://superdb.org/formats/model.html): the formal
  definition of records, arrays, unions, errors and named types
* [Types](https://superdb.org/super-sql/types/intro.html) in SuperSQL
* [Type Fusion](https://superdb.org/super-sql/type-fusion.html)
* [Declarations](https://superdb.org/super-sql/declarations/intro.html):
  [functions](https://superdb.org/super-sql/declarations/functions.html) and
  [operators](https://superdb.org/super-sql/declarations/operators.html),
  which is all the extension is made of
* [Operators](https://superdb.org/super-sql/operators/intro.html) and
  [Functions](https://superdb.org/super-sql/functions/intro.html) of SuperSQL
