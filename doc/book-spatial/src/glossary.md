# Glossary

The terms of this book, in the sense the book gives them.  Where the book uses PostGIS's word (function names,
geometry types, SRID, envelope, geography…), it keeps it: PostGIS serves as the de facto standard of spatial SQL.
The terms of the ISO/TC 211 standards (ISO 19107 spatial schema, ISO 19109 application schema, ISO 19111
referencing by coordinates, ISO 19157 data quality) and of OGC Simple Features (ISO 19125) are given as synonyms,
so that a reader who knows them finds the book's word.

Most terms are first explained, with a map or an example, on a page of
[Geospatial for SuperDB Developers](geospatial/intro.md); the row says which.

## Data

| Term | Meaning in this book | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| geometry | a value that gives the position and shape of a thing, in one of two forms: a [GeoJSON](https://datatracker.ietf.org/doc/html/rfc7946) geometry object, a record with a `type` string and its `coordinates` (or `geometries`, for a GeometryCollection); or the typed form, the same coordinates in a value of the named type of its kind (`Polygon`…), without the `type` field; see [Types](super-sql/types.md) and [Queries on Typed Geometries](super-sql/typed-geometries.md); explained in [Geometries as ADM Values](geospatial/adm-values.md) | a value of type `geometry` or `geography` | geometry object (ISO 19107); geometry (OGC SF) |
| Point, LineString, Polygon, MultiPoint, MultiLineString, MultiPolygon, GeometryCollection | the seven kinds of geometry: the `type` string of the GeoJSON form, the named type of the typed form; explained in [Geometries as ADM Values](geospatial/adm-values.md) | the same names (`ST_GeometryType` adds `ST_`) | the same names in OGC SF; point, curve, surface and aggregates in ISO 19107 |
| position | an array of two numbers, longitude then latitude in degrees (a third number, the altitude, is allowed); explained in [Coordinates and Reference Systems](geospatial/coordinates.md) | a point's coordinates | direct position (ISO 19107); coordinate tuple (ISO 19111) |
| vertex | a position of a line or a ring | vertex, point | control point of a line string (ISO 19107) |
| edge | the piece of a line or a ring between two consecutive positions; how it is drawn between them (straight in longitude and latitude, great-circle arc or geodesic) depends on the function, see [Measures](super-sql/functions/st_measures.md) | segment | line segment (ISO 19107, OGC SF) |
| segment | a straight piece in longitude and latitude: an edge as the planar predicates see it, or a piece of one cut by an operation | segment | line segment |
| ring | a closed LineString that bounds a polygon: first and last positions equal; explained in [Geometries as ADM Values](geospatial/adm-values.md) | ring | ring (ISO 19107); LinearRing (OGC SF) |
| shell, hole | the first ring of a polygon, and the others | exterior ring, interior ring (`ST_ExteriorRing`, `ST_InteriorRingN`) | exterior and interior rings of a surface boundary (ISO 19107); exterior ring, interior ring (OGC SF) |
| empty geometry | a geometry with no position (`coordinates:[]`, or a GeometryCollection with no member) | empty geometry (`ST_IsEmpty`) | empty geometry (OGC SF `IsEmpty`) |
| layer | the rows that share a name in the `layer` field of the prepared datasets, usually one source file or one table: the regions, the municipalities; explained in [From GeoJSON to a Layer](geospatial/geojson.md) | a table with a geometry column | feature collection, dataset (ISO 19109) |
| feature | one row of a layer: an identifier `fid`, a geometry and attributes; explained in [From GeoJSON to a Layer](geospatial/geojson.md) | a row | feature (ISO 19109) |
| `fid`, `pid`, `tid` | the identifier of a feature of a layer (unique in the layer), of an input point or geometry, and of a point of a layer searched by `geo_knn` | primary key | feature identifier |
| record, named type | a SuperSQL record value; a type given a name (`type Polygon = {…}`): since 2.0, `geo-types.spq` declares one per kind of geometry, and their union `Geometry` (see [Named Types](super-sql/types.md#named-types)) | composite type | feature type (ISO 19109), for a named type that describes features |

## Reference Systems and Units

| Term | Meaning in this book | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| SRID | the number of a reference system in the EPSG registry; geometries carry none, `st_srid` returns 4326 by convention and `st_setsrid` returns its input; a geometry with a coordinate beyond 360 in absolute value is read as projected (see [Which System Is a Geometry In?](geospatial/coordinates.md#which-system-is-a-geometry-in)); explained in [Coordinates and Reference Systems](geospatial/coordinates.md#names-for-reference-systems-epsg-codes) | SRID | identifier of a coordinate reference system |
| WGS 84, NAD83(CSRS) | the reference systems of GPS data and of Québec's official data; about 1.5 m apart in Québec, and the library does not convert between them | the same | geodetic reference frame (ISO 19111:2019; "geodetic datum" in earlier editions) |
| datum | the reference frame that ties coordinates to the Earth (WGS 84, NAD83(CSRS)); [st_transform](super-sql/functions/st_transform.md) keeps it | datum | geodetic reference frame |
| projection | the conversion of longitude and latitude to plane coordinates (Québec Lambert EPSG:32198, MTM, UTM); explained in [Coordinates and Reference Systems](geospatial/coordinates.md) | `ST_Transform` | map projection; coordinate conversion (ISO 19111), as opposed to a coordinate transformation, which changes the datum |
| degrees, metres, square metres | the units: positions in degrees, distances and lengths in metres, areas in square metres (geodesic, on the WGS 84 ellipsoid); on projected coordinates, the units of the projection, in the plane (see [Measuring on a Curved Earth](geospatial/measuring.md)); explained in [Understanding Distances, Areas and Units](geospatial/units.md) | the same for `geography` | — |

## Computation

| Term | Meaning in this book | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| planar | computed on coordinates taken as x and y in a plane: on longitude and latitude, the predicates, point in polygon, the DE-9IM; in the units of the projection, the measures of projected coordinates; in metres of Québec Lambert, `geo_buffer`, `geo_voronoi` and `geo_hex_bin`; explained in [Measuring on a Curved Earth](geospatial/measuring.md) | `geometry` | — |
| geodesic | computed on the WGS 84 ellipsoid: distances (Vincenty's formula), areas (Karney's), see [Geodesy](super-sql/functions/geo_geodesy.md); a geodesic is also the shortest path between two points on the ellipsoid; explained in [Measuring on a Curved Earth](geospatial/measuring.md) | `geography` | — |
| great-circle arc | the shortest path on a sphere, the edge model of `st_closestpoint` and `st_linelocatepoint` | the edge of `geography` | — |
| grid of 1e-7 degree | the integer coordinates of the prepared datasets and of the exact tests: longitude and latitude in units of 1e-7 degree, as `int64` (about 1 cm); see [Grid Coordinates](super-sql/types.md#grid-coordinates) | — (GEOS works on the doubles) | the resolution of the coordinates |
| exact | an answer proven on the grid of 1e-7 degree (exact integer orientation tests), or a result the tests compare with all the cases, never an approximation | — | — |
| candidate, exact test | the two steps of a spatial join: the pairs whose boxes or cells meet (candidates), then the test on the geometries (see [Joining on a Spatial Predicate](joins.md)); explained in [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) | index scan (`&&`), then the predicate | — |
| bounding box | the smallest rectangle in longitude and latitude that holds every position: `{xmin, ymin, xmax, ymax}` from `geo_bbox`, or the bounds `st_xmin` to `st_ymax`; explained in [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) | `box2d`, `ST_XMin`… | envelope, minimum bounding rectangle |
| stored bounding box | the member `bbox` of a geometry, `[west, south, east, north]` (RFC 7946, section 5), written by `st_addbbox` and read by the predicates; see [The Stored Bounding Box](super-sql/functions/st_bbox.md#the-stored-bounding-box) | the box cached in a `geometry` value (`ST_AddBBox`) | — |
| envelope | the bounding box as a Polygon (`st_envelope`); explained in [Building Geometries](geospatial/building.md#shapes-that-enclose) | `ST_Envelope` | envelope (OGC SF) |
| boundary, interior, exterior | the rings of a polygon, the inside without the rings, and the rest of the plane: the three parts the DE-9IM compares; explained in [Relations](geospatial/relations.md) | the same | boundary, interior, exterior (ISO 19107, OGC SF) |
| DE-9IM matrix | the nine characters that say how the interior, boundary and exterior of two geometries meet, in the order of `ST_Relate` (see [DE-9IM Predicates](super-sql/functions/geo9_predicates.md)); explained in [Relations](geospatial/relations.md#the-de-9im-matrix-step-by-step) | `ST_Relate` | Dimensionally Extended 9-Intersection Model (OGC SF, ISO 19125-1) |
| predicate | a test that returns a boolean on two geometries (`st_contains`, `geo9_touches`…); explained in [Relations](geospatial/relations.md) | spatial relationship function | spatial relation (OGC SF) |
| valid | a polygon that follows the OGC rules (closed rings, no crossing, holes inside the shell…), as [geo_validate](super-sql/operators/geo_validate.md) checks them; explained in [Data Quality](geospatial/quality.md#validity) | `ST_IsValid` | valid (OGC SF) |
| tolerance | a distance below which positions or deviations are treated as equal, given by the caller (simplification, snapping), in the units the function states: degrees, or metres where it says so; explained in [Data Quality](geospatial/quality.md#fidelity-and-level-of-detail) | tolerance | — |
| precision, accuracy, resolution | (all three side by side: [Precision](super-sql/types.md#precision)) precision: the number of digits a value is written with; accuracy: how close a value is to the truth (NAD83(CSRS) and WGS 84 differ by about 1.5 m); resolution: the smallest step the data can hold (1e-7 degree on the grid); explained in [Data Quality](geospatial/quality.md#precision-of-the-computations) | precision (of output) | positional accuracy (ISO 19157); resolution |

## SuperSQL and SuperDB

| Term | Meaning in this book | PostGIS | ISO/TC 211, OGC |
|---|---|---|---|
| scalar function | a function declared with `fn`: one value in, one value out, usable in any expression; the `st_*` functions | function | — |
| stream operator | a pipe stage declared with `op`: a stream of rows in, a stream of rows out; the `geo_*` operators work across whole layers | a query or a set-returning function | — |
| multi-step operation | a result computed by several queries in turn, each reading the tables the previous one loaded (overlay, buffer, concave hull), run by a driver script | one function call | — |
| driver script | a shell script under `scripts/` that runs a multi-step operation or a longer task (geocoding, k-means) with one command | — | — |
| database | a SuperDB database, created by `super db init`, whose tables hold the layers and the prepared datasets (earlier SuperDB versions called it a lake, and its tables pools) | database | — |
| prepared datasets | (also *prepared tables*) the tables that the `geo_prepare*` operators load from a layer (`geo_bands`, `geo_boxes`…), read by the operators that relate layers; see [Preparing Layers](super-sql/preparer/index-spatial.md) | a spatial index | spatial index |
| zone map | the least and greatest value of each field in each frame of a BSUP file, which lets a filter skip frames; see [Spatial Indexing the ADM Way](spatial-indexing.md#zone-maps) | — (a BRIN index is the nearest) | — |
| spatial key | a number given to each position by a space-filling curve (Z-order or Morton, Hilbert, a geohash), so that a layer sorted by it is stored region by region | `ST_GeoHash`, the clustering of a table on its index | — |
| working table | a table loaded by one step of a recipe for the next one (`geo9_contacts`) | a temporary table | — |
| null, empty, error, missing | null: no value (`null`); empty: a geometry with no position; error: an [error value](https://superdb.org/super-sql/types/error.html) that says why a function could not answer (`"st: null geometry"`, `"st: unsupported geometry type"`, `"st: empty geometry"`); missing: a field absent from a record (reading it gives the error `"no such field"`, distinct from `null`) | `NULL`, empty geometry, an exception | — |
