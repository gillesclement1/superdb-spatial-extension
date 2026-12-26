# st_* constructors

*Functions*

build geometries, and the SRID functions

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`st_area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

These functions build geometries from numbers or from other geometries.  Since 2.0 the constructors that take
numbers or text (`st_geomfromgeojson`, `st_point`, `st_makepoint`, `st_makeenvelope`) return the typed form; those
that take a geometry (`st_makeline`, `st_makepolygon`, `st_multi`, `st_setsrid`) return the form of their argument
(see [What the constructors return](../../migration-2.0.md#what-the-constructors-return)).  No SRID is carried with a
geometry: coordinates are longitude and latitude in degrees, `st_setsrid` returns its input, and `st_srid` returns
4326 by convention, even for coordinates that [st_transform](st_transform.md) put in another system.

| Function | Returns |
|---|---|
| [`st_geomfromgeojson`](#st_geomfromgeojson) | geometry |
| [`st_point`](#st_point) | Point |
| [`st_makepoint`](#st_makepoint) | Point |
| [`st_makeenvelope`](#st_makeenvelope) | Polygon |
| [`st_makeline`](#st_makeline) | LineString |
| [`st_makepolygon`](#st_makepolygon) | Polygon |
| [`st_multi`](#st_multi) | geometry |
| [`st_setsrid`](#st_setsrid) | geometry |
| [`st_srid`](#st_srid) | int64 |

## st_geomfromgeojson

```
st_geomfromgeojson(json string) -> geometry
```

PostGIS: `ST_GeomFromGeoJSON(text)`.

Parses a GeoJSON geometry object given as text: one of the seven geometry types, `Point` to `GeometryCollection`.
A Feature or a FeatureCollection is not a geometry and gives an error; take its `geometry` member first.  A GeoJSON
file read by `super` needs no parsing: its geometries are already values.  The text is checked as `geo_typed` checks a geometry: an unknown `type`, coordinates of the wrong depth, or text that is not a value give an error, `{message, on}`; the result is typed, its coordinates `float64` (`[-71,46]` gives `[-71.,46.]`).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_geomfromgeojson('{\"type\":\"Point\",\"coordinates\":[-71.2,46.8]}')"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8]}::Point
```

## st_point

```
st_point(x number, y number) -> Point
```

PostGIS: `ST_Point(x, y)`.

A point at longitude `x` and latitude `y`, as `float64`: longitude first, as in GeoJSON.  Swapped arguments make a
valid point elsewhere on Earth, without an error (see
[Key assumption: coordinate order](../../geospatial/coordinates.md)); for data read in the other order, see
[st_flipcoordinates](st_editors.md#st_flipcoordinates).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_point(-71.2, 46.8)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8]}::Point
```

## st_makepoint

```
st_makepoint(x number, y number) -> Point
```

PostGIS: `ST_MakePoint(x, y)`.

The same as `st_point`.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makepoint(-71, 46)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.,46.]}::Point
```

## st_makeenvelope

```
st_makeenvelope(xmin, ymin, xmax, ymax number) -> Polygon
```

PostGIS: `ST_MakeEnvelope(xmin, ymin, xmax, ymax)`.

The rectangle with these bounds, its ring in the order of PostGIS: (xmin ymin), (xmin ymax), (xmax ymax), (xmax ymin), (xmin ymin).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makeenvelope(-71.3, 46.8, -71.2, 46.9)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
{coordinates:[[[-71.3,46.8],[-71.3,46.9],[-71.2,46.9],[-71.2,46.8],[-71.3,46.8]]]}::Polygon
```

## st_makeline

```
st_makeline(a Point, b Point) -> LineString
```

PostGIS: `ST_MakeLine(geom1, geom2)`.

The segment from point `a` to point `b`.

Difference from PostGIS: two points only (PostGIS also takes lines, and an aggregate form).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makeline(st_point(-71.3, 46.8), st_point(-71.2, 46.9))"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.3,46.8],[-71.2,46.9]]}::LineString
```

## st_makepolygon

```
st_makepolygon(ring LineString) -> Polygon
```

PostGIS: `ST_MakePolygon(linestring)`.

The polygon whose outer ring is the closed line `ring`, without holes.  A ring is closed when its last position
repeats the first, which takes at least four positions for a triangle.  A line that is not closed, or that has
fewer than four positions, is an error, as in PostGIS and [st_polygon](st_collections.md#st_polygon): its polygon
would have a wrong area.  The ring is not checked further: a ring that crosses itself still gives a polygon (see
[What Makes a Polygon Valid](../../geospatial/adm-values.md#what-makes-a-polygon-valid)).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makepolygon({type:'LineString',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]})"
```
```mdtest-output
{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}
```

The same triangle without its last position is an error:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_makepolygon({type:'LineString',coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9]]})"
```
```mdtest-output
error({message:"st_makepolygon: the line must be closed and have 4 positions or more",on:{type:"LineString",coordinates:[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9]]}})
```

## st_multi

```
st_multi(g geometry) -> geometry
```

PostGIS: `ST_Multi(geom)`.

The geometry as a collection: a `Point` becomes a `MultiPoint`, a `LineString` a `MultiLineString`, a `Polygon` a `MultiPolygon`; a collection is returned as is.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_multi(st_point(-71.2, 46.8))"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPoint={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.2,46.8]]}::MultiPoint
```

## st_setsrid

```
st_setsrid(g geometry, srid int) -> geometry
```

PostGIS: `ST_SetSRID(geom, srid)`.

Returns `g` unchanged: geometries carry no SRID here.

Difference from PostGIS: the SRID is ignored.  `st_setsrid` neither declares a system nor converts coordinates:
`st_setsrid(g, 32198)` does not make `g` projected, and a geometry in Québec Lambert stays in metres after
`st_setsrid(g, 4326)`.  How the functions read a geometry depends on its numbers alone (see
[Which System Is a Geometry In?](../../geospatial/coordinates.md#which-system-is-a-geometry-in)); to change
coordinates, use [st_transform](st_transform.md).  Other projections will be added progressively, in order of priority: see [Supported Projections](st_transform.md#supported-projections).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_setsrid(st_point(-71.2, 46.8), 4326)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.2,46.8]}::Point
```

## st_srid

```
st_srid(g geometry) -> int64
```

PostGIS: `ST_SRID(geom)`.

Always 4326: the geometry does not carry its system (after `st_transform` too).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_srid(st_point(-71.2, 46.8))"
```
```mdtest-output
4326
```

## In SQL

The same functions in a SQL query, on this file:

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, st_srid(g) AS srid, st_multi(g).type AS multi FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,srid:4326,multi:"MultiPolygon"}
{id:2,srid:4326,multi:"MultiLineString"}
{id:3,srid:4326,multi:"MultiPoint"}
```

## See also

- [accessors](st_accessors.md), [output as text](st_output.md); the figure of the four kinds and their typed values: [Geometries as ADM Values](../../geospatial/adm-values.md); [The Kinds of Geometry, Typed](st_accessors.md#the-kinds-of-geometry-typed)
- PostGIS [Geometry Constructors](https://postgis.net/docs/reference.html#Geometry_Constructors)
