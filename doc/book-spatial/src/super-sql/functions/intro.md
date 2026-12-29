# Functions

The library declares scalar SuperSQL
[functions](https://superdb.org/super-sql/declarations/functions.html):
the `st_*` functions, named after PostGIS, and a few `geo_*` helpers.  A
function handles one value at a time, so it fits anywhere an expression
does: `values`, `where`, `SELECT`, a join condition.  Work across whole
layers is better done with the [operators](../operators/intro.md).

The functions named after PostGIS are in `st.spq` and `st-extra.spq`; a few
others are in `geo-formats.spq`, `geo-hull.spq`, `geo-lines.spq` and
`geo-compare.spq` (each page names its file).  With `import spatial`, all
of them are available; the `postgis` package also gives them their PostGIS
names (`postgis.st_area`, …).  On longitude and latitude,
areas are in square metres, lengths and distances in metres, on the WGS 84
ellipsoid; on projected coordinates, in the plane, in the units of the
projection (see [Understanding Distances, Areas and Units](../../geospatial/units.md)).
Predicates are exact on coordinates rounded to 1e-7 degree.

## How a Reference Page Is Organized

Every page has a synopsis (the signature, or the rows in and out), a
description, examples with their results, common uses on Québec data, and
links to its neighbours.  The pages of the measures, the predicates and the
operators that relate layers also open with an **At a glance** table:
- **Input** and **Output**: the kinds of geometry taken, the type returned;
- **Units**: of the result, on longitude and latitude and on projected
  coordinates;
- **Coordinate assumption**: what the function takes the coordinates to be;
- **Edge cases**: null, empty, invalid, a point on the boundary;
- **Limitations**: what it does not check or does not handle;
- **Related**: the function or operator to use instead, and the page of the
  path that explains the idea.

Simple functions (accessors, constructors) keep the synopsis and the
examples: a table would repeat them.

## st_* Functions

In `st.spq`:

| Category | Functions |
|---|---|
| [Constructors](st_constructors.md) | `spatial.geomfromgeojson`, `spatial.point`, `spatial.makepoint`, `spatial.makeenvelope`, `spatial.makeline`, `spatial.makepolygon`, `spatial.multi`, `spatial.setsrid`, `spatial.srid` |
| [Accessors](st_accessors.md) | `spatial.x`, `spatial.y`, `spatial.geometrytype`, `spatial.dimension`, `spatial.isempty`, `spatial.npoints`, `spatial.numgeometries`, `spatial.geometryn`, `spatial.exteriorring`, `spatial.numinteriorrings`, `spatial.interiorringn`, `spatial.pointn`, `spatial.startpoint`, `spatial.endpoint`, `spatial.isclosed` |
| [Editors](st_editors.md) | `spatial.force2d`, `spatial.flipcoordinates`, `spatial.reverse_geom` |
| [Bounding Box](st_bbox.md) | `spatial.xmin`, `spatial.ymin`, `spatial.xmax`, `spatial.ymax`, `spatial.envelope`, `spatial.expand` |
| [Measures](st_measures.md) | `spatial.area`, `spatial.length`, `spatial.perimeter`, `spatial.distance`, `spatial.distancespheroid`, `spatial.dwithin` |
| [Azimuth and Projection](st_azimuth.md) | `spatial.azimuth`, `spatial.project` |
| [Centroid](st_centroid.md) | `spatial.centroid` |
| [Predicates](st_predicates.md) | `spatial.intersects`, `spatial.disjoint`, `spatial.contains`, `spatial.within`, `spatial.covers`, `spatial.coveredby`, `spatial.containsproperly`, `spatial.relatematch` |
| [Output as Text](st_output.md) | `spatial.astext`, `spatial.asgeojson`, `spatial.asgeojson_digits` |

In `st-extra.spq` (with `st.spq`):

| Category | Functions |
|---|---|
| [Projections](st_transform.md) | `spatial.transform` (WGS 84, NAD83, Web Mercator, Québec Lambert, MTM zones 3–10, UTM zones; others to come, see [Supported Projections](st_transform.md#supported-projections)) |
| [Collections and Extent](st_collections.md) | `spatial.polygon`, `spatial.collect_geom`, `spatial.collect_geom_array`, `spatial.extent`, `spatial.numpoints` |
| [Sphere Distance and Closest Point](st_closest.md) | `spatial.distancesphere`, `spatial.closestpoint`, `spatial.shortestline` |
| [Linear Referencing](st_linear_referencing.md) | `spatial.lineinterpolatepoint`, `spatial.linesubstring` |
| [Affine, Grid and Clip](st_affine.md) | `spatial.snaptogrid`, `spatial.snaptogrid_xy`, `spatial.snaptogrid_origin`, `spatial.translate`, `spatial.scale`, `spatial.rotate`, `spatial.rotate_origin`, `spatial.affine`, `spatial.clipbybox2d` |
| [WKT, SVG, KML, GML, Geohash](st_formats.md) | `spatial.geomfromtext`, `spatial.geomfromewkt`, `spatial.asewkt`, `spatial.assvg`, `spatial.assvg_opts`, `spatial.askml`, `spatial.askml_digits`, `spatial.asgml`, `spatial.asgml_digits`, `spatial.geohash`, `spatial.geohash_n`, `spatial.pointfromgeohash`, `spatial.pointfromgeohash_n` |

## geo_* Functions

Scalar helpers of the library, used on their own or with the [operators](../operators/intro.md).

| Category | Functions | Library |
|---|---|---|
| [Typed and GeoJSON Forms](geo_types.md) | `spatial.typed`, `spatial.untyped`, `spatial.typed_as`, `spatial.typed_feature`, `spatial.untyped_feature`, `spatial.typed_collection`, `spatial.untyped_collection`, `spatial.kindof`, `spatial.coords`, `spatial.parts`, `spatial.foreign` | `geo-types.spq` |
| [Geodesy](geo_geodesy.md) | `spatial.geodesic`, `spatial.edge_area`, `spatial.edge_area_short` | `geo.spq` |
| [Polygon Helpers](geo_geometry.md) | `spatial.to_multipolygon`, `spatial.bbox` | `geo.spq` |
| [DE-9IM Predicates](geo9_predicates.md) | `spatial.im_intersects`, `spatial.im_disjoint`, `spatial.im_touches`, `spatial.im_overlaps`, `spatial.im_equals`, `spatial.im_within`, `spatial.im_contains`, `spatial.im_covers`, `spatial.im_coveredby`, `spatial.im_containsproperly` | `geo-de9im.spq` |
| [spatial.from_geoarrow](geo_from_geoarrow.md) | `spatial.from_geoarrow` | `geoarrow.spq` |
| [The Normal Distribution](geo_norm.md) | `spatial.norm_cdf`, `spatial.norm_sf`, `spatial.norm_p2` | `geo-stats.spq` |
| [Median, Square Grid, Random Points](st_points.md) | `spatial.geometricmedian`, `spatial.geometric_median`, `spatial.generatepoints` | `geo-points.spq` |

## Aggregate Functions

None yet: SuperSQL has no declaration for user aggregates.  Use SuperSQL's
own [aggregate functions](https://superdb.org/super-sql/aggregates/intro.html)
over the values the functions return, for instance the extent of a layer as
`min` and `max` of its boxes from `spatial.bbox`, or collect the geometries of a
group into an array for [spatial.collect_geom_array and spatial.extent](st_collections.md).
