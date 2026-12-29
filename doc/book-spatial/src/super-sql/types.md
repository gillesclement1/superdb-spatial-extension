# Types

Everything the extension reads and writes is an ordinary SuperDB value,
whose type SuperDB infers and checks (see
[Spatial Data in the Algebraic Data Model](../adm.md)); its only declared
types are the named types of the geometries (see [Named Types](#named-types)).  This page gives the
types that the synopses of the operator and function pages refer to.

## Geometries

A geometry has two forms, and every function and operator takes either.

**The typed form**, recommended inside SuperDB: a value of a named type
declared by `geo-types.spq`, whose kind is in the type itself, not in a
field.  The constructors and the readers return it; a layer stored this way
takes half the memory for polygons:

| Named type | Definition |
|---|---|
| `Position`, `BBox` | `[float64]` |
| `Point` | `{coordinates:Position, bbox?:BBox, foreign?:any}` |
| `MultiPoint`, `LineString` | `{coordinates:[Position], bbox?:BBox, foreign?:any}` |
| `MultiLineString`, `Polygon` | `{coordinates:[[Position]], bbox?:BBox, foreign?:any}` |
| `MultiPolygon` | `{coordinates:[[[Position]]], bbox?:BBox, foreign?:any}` |
| `GeometryCollection` | `{geometries:[Geometry], bbox?:BBox, foreign?:any}` |
| `Geometry` | the union of the seven |

`bbox` is the optional box of the geometry; `foreign` keeps the other
members of the GeoJSON object (`crs`…), so that the round trip gives the
input back.  See [Named Types](#named-types) and
[Queries on Typed Geometries](typed-geometries.md).

**The GeoJSON form**, for exchange: a
[GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946) geometry object, a
record with a `type` string and its `coordinates`, as files and web pages
carry it.  `spatial.typed` and `spatial.untyped` go from one form to the other.  In
the GeoJSON form, the names used in the synopses stand for these record
types:

| Name in the synopses | Type |
|---|---|
| `Point` | `{type:string,coordinates:[float64]}` |
| `MultiPoint` | `{type:string,coordinates:[[float64]]}` |
| `LineString` | `{type:string,coordinates:[[float64]]}` |
| `MultiLineString` | `{type:string,coordinates:[[[float64]]]}` |
| `Polygon` | `{type:string,coordinates:[[[float64]]]}` |
| `MultiPolygon` | `{type:string,coordinates:[[[[float64]]]]}` |
| `geometry` | any of the above |

A position is `[longitude, latitude]` in degrees, WGS 84.  A third value
(altitude) is accepted and ignored by the measures;
[spatial.force2d](functions/st_editors.md) removes it.  A polygon is an array of
rings, the outer ring first, then its holes; each ring is closed (its last
position repeats the first).  The winding of the rings does not matter on
input.

A `GeometryCollection`, `{type:"GeometryCollection",geometries:[…]}`, is
supported by a few functions only; its members must be simple geometries
(not collections):

| Functions | With a GeometryCollection |
|---|---|
| WKT, EWKT, WKB, KML, GML, SVG, FlatGeobuf input and output; `spatial.astext`, `spatial.asgeojson`, `spatial.geometrytype` | read and written |
| `spatial.area`, `spatial.length`, `spatial.perimeter` | the sum over the members |
| `spatial.numgeometries`, `spatial.geometryn`, `spatial.npoints`, `spatial.isempty`, bounding box (`spatial.xmin`, …, `spatial.envelope`, `spatial.expand`), `spatial.geohash`, `spatial.force2d`, `spatial.flipcoordinates` | over the members |
| every other function and operator (predicates, `spatial.distance`, `spatial.centroid`, `spatial.transform`, …) | an error: split the collection into its members first |

Since some kinds share a record type (MultiPoint and LineString,
MultiLineString and Polygon), the extension tells them apart by the
`type` field, as GeoJSON does.

Features are records with a `geometry` field and any other fields beside
it, for instance `{name:string,geometry:Polygon}`: there is no `properties`
wrapper to unpack once the GeoJSON features are read as rows.

## Rows of the Operators

The operators read and write rows of a few recurring shapes:

| Row | Type | Used by |
|---|---|---|
| a polygon of a layer | `{layer:string,fid:int64,geometry:MultiPolygon}` | the [spatial.prepare](operators/geo_prepare.md) operators |
| a point to locate | `{pid:any,lon:float64,lat:float64}` | [spatial.locate](operators/geo_locate.md) |
| a geometry to measure | `{pid:any,geometry:Polygon\|MultiPolygon}` | [spatial.areas](operators/geo_area.md), [spatial.point_on_surface](operators/geo_point_on_surface.md) |
| a pair of polygons | `{a:int64,b:int64,...}` | [spatial.relate](operators/geo_relate.md), [spatial.de9im_staged](operators/geo_de9im.md), [spatial.intersection_area](operators/geo_intersection_area.md) |

`fid` identifies a polygon within its layer and must be unique there;
`pid` identifies a point or a geometry and may be of any type.
[spatial.to_multipolygon](operators/geo_utilities.md) and
[spatial.polygons](operators/geo_utilities.md) turn a layer of polygons and
multipolygons into multipolygons with a `fid`.

## Grid Coordinates

The prepared datasets and the exact tests use integer coordinates: longitude
and latitude in units of 1e-7 degree, as `int64` (about 1 cm).  The
tables are described with [spatial.prepare](operators/geo_prepare.md).

## Precision

What "precise" means for the extension, in one place.  Three things are
easily confused:

| | What it is | In the extension |
|---|---|---|
| **precision of the coordinates** | the smallest step a position is computed with | the tests round positions to 1e-7 degree: 1.1 cm north–south, 0.76 cm east–west at 46.8° N; on projected coordinates, a power of 10 that keeps them under 1e9 units (the centimetre for metres, up to 10 000 km) |
| **exactness of the tests** | whether the same input always gives the same, provable answer | on the rounded coordinates, the predicates, point in polygon, DE-9IM, validity and overlay compute with integers: a point on a boundary is found on it every time, whatever the floating-point rounding of its decimals |
| **accuracy of the data** | how close the file is to the ground | from the source, not from the extension: a survey, a generalisation by the server, the 1.5 m between NAD83(CSRS) and WGS 84 |

Consequences of the grid: two positions closer than a step can become one,
and a point within half a step of a boundary is reported on it.  An exact
test on a boundary drawn 10 m off gives an exact answer about the wrong
line.

The measures are in floating point: areas agree with GeographicLib within a
relative 1e-7, lengths and distances with PROJ's `geod` within about 10 µm
up to 2 800 km ([st_* measures](functions/st_measures.md)).  The operator
[spatial.point_distance](operators/geo_measures.md#geo_point_distance) trades
accuracy for speed: up to 1.3 m within 7 km.  The readers that round
(`digits` 7 of [spatial.geoarrow_rows](operators/geo_geoarrow.md)) put the
coordinates on the grid of the tests.

## DE-9IM Matrices

A [DE-9IM](https://en.wikipedia.org/wiki/DE-9IM) matrix is a `string` of
nine characters (`F`, `0`, `1`, `2`), in the order of PostGIS's
`ST_Relate`, for instance `"FF2F11212"` for two polygons that touch.  The
`geo9_*` predicates take such a string
(see [spatial.de9im_staged](operators/geo_de9im.md)); how to read one is explained, with a drawing, in
[The DE-9IM Matrix, Step by Step](../geospatial/relations.md#the-de-9im-matrix-step-by-step).

## Errors

A function that cannot handle its input returns an
[error value](https://superdb.org/super-sql/types/error.html) whose `on`
field holds the input, for instance
`error({message:"st: unsupported geometry type",on:{type:"Circle",…}})`.
A null geometry gives `"st: null geometry"` from the `st_*` functions.  The `geo_*` helper functions
([spatial.bbox, spatial.to_multipolygon](functions/geo_geometry.md)) return null for null instead, and the operators
[spatial.areas](operators/geo_area.md) and [spatial.point_on_surface](operators/geo_point_on_surface.md) give no row for it.  An empty geometry has an
area and a length of 0, as in PostGIS; where a function has no value to
give (the bounding box, the distance, the geohash), it gives
`"st: empty geometry"`.

## Named Types

Since version 2.0, `geo-types.spq` declares a named type per kind
(`Point`, `MultiPoint`, `LineString`, `MultiLineString`, `Polygon`,
`MultiPolygon`, `GeometryCollection`, and their union `Geometry`), so that
the kind is part of the value's type (see
[The Tag and the Type](../adm.md#the-tag-and-the-type)).  Every function
takes a geometry in the GeoJSON form described above or in the typed form;
[Queries on Typed Geometries](typed-geometries.md) shows the typed form,
and [Migrating to 2.0](../migration-2.0.md) what changes.
