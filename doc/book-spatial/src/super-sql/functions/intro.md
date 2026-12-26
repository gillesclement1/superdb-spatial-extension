# Functions

The library declares scalar SuperSQL
[functions](https://superdb.org/super-sql/declarations/functions.html):
the `st_*` functions, named after PostGIS, and a few `geo_*` helpers.  A
function handles one value at a time, so it fits anywhere an expression
does: `values`, `where`, `SELECT`, a join condition.  Work across whole
layers is better done with the [operators](../operators/intro.md).

The `st_*` functions of `st.spq` need `geo.spq`, `geo-rel.spq` and
`st.spq`; those of `st-extra.spq` need it too; a few others are in
`geo-formats.spq`, `geo-hull.spq`, `geo-lines.spq` and `geo-compare.spq`
(each page names its files, and `lib/DEPENDS` what each file needs).  The
order of the `-I` options does not matter.  On longitude and latitude,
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
| [Constructors](st_constructors.md) | `st_geomfromgeojson`, `st_point`, `st_makepoint`, `st_makeenvelope`, `st_makeline`, `st_makepolygon`, `st_multi`, `st_setsrid`, `st_srid` |
| [Accessors](st_accessors.md) | `st_x`, `st_y`, `st_geometrytype`, `st_dimension`, `st_isempty`, `st_npoints`, `st_numgeometries`, `st_geometryn`, `st_exteriorring`, `st_numinteriorrings`, `st_interiorringn`, `st_pointn`, `st_startpoint`, `st_endpoint`, `st_isclosed` |
| [Editors](st_editors.md) | `st_force2d`, `st_flipcoordinates`, `st_reverse` |
| [Bounding Box](st_bbox.md) | `st_xmin`, `st_ymin`, `st_xmax`, `st_ymax`, `st_envelope`, `st_expand` |
| [Measures](st_measures.md) | `st_area`, `st_length`, `st_perimeter`, `st_distance`, `st_distancespheroid`, `st_dwithin` |
| [Azimuth and Projection](st_azimuth.md) | `st_azimuth`, `st_project` |
| [Centroid](st_centroid.md) | `st_centroid` |
| [Predicates](st_predicates.md) | `st_intersects`, `st_disjoint`, `st_contains`, `st_within`, `st_covers`, `st_coveredby`, `st_containsproperly`, `st_relatematch` |
| [Output as Text](st_output.md) | `st_astext`, `st_asgeojson`, `st_asgeojson_digits` |

In `st-extra.spq` (with `st.spq`):

| Category | Functions |
|---|---|
| [Projections](st_transform.md) | `st_transform` (WGS 84, NAD83, Web Mercator, Québec Lambert, MTM zones 3–10, UTM zones; others to come, see [Supported Projections](st_transform.md#supported-projections)) |
| [Collections and Extent](st_collections.md) | `st_polygon`, `st_collect`, `st_collect_array`, `st_extent`, `st_numpoints` |
| [Sphere Distance and Closest Point](st_closest.md) | `st_distancesphere`, `st_closestpoint`, `st_shortestline` |
| [Linear Referencing](st_linear_referencing.md) | `st_lineinterpolatepoint`, `st_linesubstring` |
| [Affine, Grid and Clip](st_affine.md) | `st_snaptogrid`, `st_snaptogrid_xy`, `st_snaptogrid_origin`, `st_translate`, `st_scale`, `st_rotate`, `st_rotate_origin`, `st_affine`, `st_clipbybox2d` |
| [WKT, SVG, KML, GML, Geohash](st_formats.md) | `st_geomfromtext`, `st_geomfromewkt`, `st_asewkt`, `st_assvg`, `st_assvg_opts`, `st_askml`, `st_askml_digits`, `st_asgml`, `st_asgml_digits`, `st_geohash`, `st_geohash_n`, `st_pointfromgeohash`, `st_pointfromgeohash_n` |

## geo_* Functions

Scalar helpers of the library, used on their own or with the [operators](../operators/intro.md).

| Category | Functions | Library |
|---|---|---|
| [Typed and GeoJSON Forms](geo_types.md) | `geo_typed`, `geo_untyped`, `geo_typed_as`, `geo_typed_feature`, `geo_untyped_feature`, `geo_typed_collection`, `geo_untyped_collection`, `geo_kind`, `geo_coords`, `geo_parts`, `geo_foreign` | `geo-types.spq` |
| [Geodesy](geo_geodesy.md) | `geo_geodesic`, `geo_edge_area`, `geo_edge_area_short` | `geo.spq` |
| [Polygon Helpers](geo_geometry.md) | `geo_to_multipolygon`, `geo_bbox` | `geo.spq` |
| [DE-9IM Predicates](geo9_predicates.md) | `geo9_intersects`, `geo9_disjoint`, `geo9_touches`, `geo9_overlaps`, `geo9_equals`, `geo9_within`, `geo9_contains`, `geo9_covers`, `geo9_coveredby`, `geo9_containsproperly` | `geo-de9im.spq` |
| [geo_from_geoarrow](geo_from_geoarrow.md) | `geo_from_geoarrow` | `geoarrow.spq` |
| [The Normal Distribution](geo_norm.md) | `geo_norm_cdf`, `geo_norm_sf`, `geo_norm_p2` | `geo-stats.spq` |
| [Median, Square Grid, Random Points](st_points.md) | `st_geometricmedian`, `geo_geometric_median`, `st_generatepoints` | `geo-points.spq` |

## Aggregate Functions

None yet: SuperSQL has no declaration for user aggregates.  Use SuperSQL's
own [aggregate functions](https://superdb.org/super-sql/aggregates/intro.html)
over the values the functions return, for instance the extent of a layer as
`min` and `max` of its boxes from `geo_bbox`, or collect the geometries of a
group into an array for [st_collect_array and st_extent](st_collections.md).
