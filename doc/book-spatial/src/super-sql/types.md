# Types

The extension declares no type of its own: everything it reads and writes
is an ordinary SuperDB value, whose type SuperDB infers and checks (see
[Spatial Data in the Algebraic Data Model](../adm.md)).  This page gives the
types that the synopses of the operator and function pages refer to.

## Geometries

A geometry is a [GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946)
geometry object, a record with a `type` string and its `coordinates`.  The
names used in the synopses stand for these record types:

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
[st_force2d](functions/st_editors.md) removes it.  A polygon is an array of
rings, the outer ring first, then its holes; each ring is closed (its last
position repeats the first).  The winding of the rings does not matter on
input.  `GeometryCollection` is not supported.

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
| a polygon of a layer | `{layer:string,fid:int64,geometry:MultiPolygon}` | the [geo_prepare](operators/geo_prepare.md) operators |
| a point to locate | `{pid:any,lon:float64,lat:float64}` | [geo_locate](operators/geo_locate.md) |
| a geometry to measure | `{pid:any,geometry:Polygon\|MultiPolygon}` | [geo_area](operators/geo_area.md), [geo_point_on_surface](operators/geo_point_on_surface.md) |
| a pair of polygons | `{a:int64,b:int64,...}` | [geo_relate](operators/geo_relate.md), [geo_de9im_staged](operators/geo_de9im.md), [geo_intersection_area](operators/geo_intersection_area.md) |

`fid` identifies a polygon within its layer and must be unique there;
`pid` identifies a point or a geometry and may be of any type.
[geo_to_multipolygon](operators/geo_utilities.md) and
[geo_polygons](operators/geo_utilities.md) turn a layer of polygons and
multipolygons into multipolygons with a `fid`.

## Grid Coordinates

The prepared tables and the exact tests use integer coordinates: longitude
and latitude in units of 1e-7 degree, as `int64` (about 1 cm).  The
tables are described with [geo_prepare](operators/geo_prepare.md).

## DE-9IM Matrices

A [DE-9IM](https://en.wikipedia.org/wiki/DE-9IM) matrix is a `string` of
nine characters (`F`, `0`, `1`, `2`), in the order of PostGIS's
`ST_Relate`, for instance `"FF2F11212"` for two polygons that touch.  The
`geo9_*` predicates take such a string
(see [geo_de9im_staged](operators/geo_de9im.md)).

## Errors

A function that cannot handle its input returns an
[error value](https://superdb.org/super-sql/types/error.html) whose `on`
field holds the input, for instance
`error({message:"st: unsupported geometry type",on:{type:"Circle",…}})`.

## Toward Named Types

Today the kind of a geometry is the string in its `type` field.  In the
ADM, the natural representation is a sum of named types, one per kind
(`type Polygon = {…}`), assigned when a layer is read: the kind is then
part of the value's type, and SuperSQL can dispatch on it with type
assertions instead of comparing strings.  This is the planned next step of
the extension; it will not change the GeoJSON that goes in and out.
