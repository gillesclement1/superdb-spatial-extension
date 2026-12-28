# Differences with PostGIS

PostGIS is the reference for spatial SQL, and the extension follows its
names wherever it can.  The differences come from the
[algebraic data model](adm.md) (in the SuperDB book:
[The Algebraic Data Model](https://superdb.org/adm.html)) and from
SuperDB's vector engine.

## In Short

**Geometries are values, not a geometry type.**  A geometry is a GeoJSON
geometry read as a SuperDB record, for instance
`{type:"Polygon",coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.8]]]}`,
or, since 2.0, the same coordinates in a value of a named type (the typed form).
Coordinates are longitude and latitude in degrees (WGS 84; NAD83 positions
are read as WGS 84 ones, a difference of about 1.5 m at most in Québec, see
[st_transform](super-sql/functions/st_transform.md)).  There is no SRID: `st_setsrid` does
nothing and `st_srid` returns 4326.  [`st_transform`](super-sql/functions/st_transform.md)
converts positions to and from the projections used in Québec.  The
measures and the point-in-polygon tests also take projected coordinates,
recognised by a coordinate beyond 360 in absolute value, and work on them
in the plane, in their units (see
[Which System Is a Geometry In?](geospatial/coordinates.md#which-system-is-a-geometry-in));
the other functions expect longitude and latitude.  Other projections will be added progressively, in order of priority: see [Supported Projections](super-sql/functions/st_transform.md#supported-projections).

**Many operations are operators on rows, not scalar functions.**  PostGIS
writes `ST_Area(geom)` for one value.  Here, an operator such as
[`geo_area`](super-sql/operators/geo_area.md) turns a stream of rows
`{pid, geometry}` into rows `{pid, a}`: a user-defined
[operator](https://superdb.org/super-sql/declarations/operators.html) in
a SuperSQL [pipeline](https://superdb.org/super-sql/queries.html), next to
the built-in [operators](https://superdb.org/super-sql/operators/intro.html).  Work that PostGIS does with a GiST
index (finding which polygon holds a point, which pairs of polygons touch)
is done with joins on grid keys, so every row of every polygon is handled
in bulk by the vector engine.

**Some operations need a database.**  Predicates between layers first
*prepare* each layer into tables of a
[SuperDB database](https://superdb.org/database/intro.html): edges,
multilevel bands, boxes.  This is the equivalent of building an index,
done once per layer (see
[Prepared Datasets as a Spatial Index](#prepared-datasets-as-a-spatial-index)).
Later queries read these tables.

**Predicates are exact on a grid.**  Coordinates are rounded to a grid of
1e-7 degree (about 1 cm), as integers.  Every orientation test is then
computed exactly in `int64`, so a point that lies on a boundary of the
rounded geometry is reported as such; two positions closer than the grid
step can become one.
PostGIS computes in binary floating point.  Its results can differ when a
vertex sits exactly on an edge in decimal but not in binary.

**Measurements are geodesic.**  On longitude and latitude, areas, lengths
and distances are computed on the WGS 84 ellipsoid, like PostGIS's
`geography` type, not in the plane of the coordinates: areas in square
metres, lengths and distances in metres.  On projected coordinates they
are planar, like `geometry` in that SRID.  One difference: `st_distance` to a line or a polygon takes each
edge as a straight segment in longitude and latitude, where `geography`
takes a geodesic (see [st_distance](super-sql/functions/st_measures.md#st_distance)).
Predicates are planar in longitude and latitude, like PostGIS on
`geometry` with SRID 4326, and so are the functions that work in the plane
of the coordinates (bounding box, `st_expand`, affine transformations,
`st_snaptogrid`): they take and return degrees.  Angles are in radians.

## Prepared Datasets as a Spatial Index

In PostGIS, `CREATE INDEX … USING GIST (geom)` builds an R-tree of the
bounding boxes, and the planner uses it by itself when a query tests
`ST_Intersects` or `ST_Contains`.  The preparation operators of the
extension ([geo_prepare](super-sql/operators/geo_prepare.md),
`geo_prepare_locate`, `geo_prepare_area`, `geo_prepare_valid`) play the same
part, in another way:
- **a grid instead of a tree.**  Boxes, edges and bands are given keys in a
  multilevel grid, and the operators find candidates by joins on equal keys,
  which SuperDB runs as hash joins on whole columns;
- **the geometry is already decomposed.**  Each polygon is stored as its
  edges, cut into cells and bands, with integer coordinates: the later tests
  read no geometry and parse nothing;
- **nothing is maintained automatically.**  The tables are ordinary tables,
  built by a query: after a layer changes, prepare it again.  And nothing is
  implicit: the query calls the operator that reads them
  (`geo_locate 'regions'`), where PostGIS would choose the index for a plain
  `JOIN … ON ST_Contains(…)`.

## Scalar Functions with PostGIS Names

The [functions](super-sql/functions/intro.md) of `st.spq` and
`st-extra.spq` are named after PostGIS: constructors, accessors, editors,
bounding box, measures, azimuth and projection, centroid, predicates,
output as text; projections for Québec, collections, closest points, linear
referencing, affine transformations, WKT input, SVG, KML, GML and geohash.
Decisions:
- **lower case only** (`st_area`, not `ST_Area`): SuperSQL user functions
  are case sensitive;
- **measures in metres and square metres**, as PostGIS on `geography`:
  `st_area`, `st_length`, `st_perimeter`, `st_distance` work on the WGS 84
  ellipsoid, with no variant in degrees (on projected coordinates, in the
  plane, in their units);
- **the same name, not always the same behaviour**: a function keeps the
  name of what it computes, but its accepted inputs can be narrower.  The
  scalar predicates (`st_intersects`, `st_contains`, …) take a point and a
  point or a polygon, where PostGIS takes any pair;
- **scalars only where a scalar is cheap**: one geometry, or a point
  against a geometry (linear in its edges).  Polygon × polygon relations,
  validity, intersections and simplification stay
  [operators](super-sql/operators/intro.md) on tables; the scalar predicates
  give an error that points to them;
- **text output in two dimensions**: `st_astext` and `st_asgeojson` drop a
  third coordinate without warning, where PostGIS keeps it
  ([output as text](super-sql/functions/st_output.md)).

A scalar predicate works in a native join:

```
from points | join (from regions) as {P, M} on st_within(P.p, M.g) | aggregate n:=count() by code:M.code
```

but SuperDB runs a join whose condition is not an equality as a nested
loop: every point is tested against every polygon, and each test reads all
the polygon's edges.  Testing the bounding boxes first leaves the exact test
to the candidate pairs only, but only if it is written as a conditional
(`<boxes> ? st_within(…) : false`, with the boxes from
[geo_bbox](super-sql/functions/geo_geometry.md#geo_bbox)): the vector `and`
evaluates both of its sides on every row.  For whole layers,
[geo_locate](super-sql/operators/geo_locate.md) joins on grid keys instead.
[Joining on a Spatial Predicate](joins.md) shows the same queries in
PostGIS and in SuperDB, step by step.

## Correspondence

| PostGIS | Extension |
|---|---|
| `CREATE INDEX … USING GIST` | [geo_prepare, geo_prepare_locate, geo_prepare_area, geo_prepare_lines, geo_prepare_valid](super-sql/operators/geo_prepare.md) |
| `ST_Intersects`, `ST_Contains` (point, polygon), on whole layers | [geo_locate](super-sql/operators/geo_locate.md) |
| `ST_Intersects`, `ST_Within` (polygon, polygon) | [geo_contacts, geo_relate](super-sql/operators/geo_relate.md) |
| `ST_Relate`, `ST_Touches`, `ST_Overlaps`, … (polygon, polygon) | [geo_de9im_staged, geo_de9im](super-sql/operators/geo_de9im.md), [geo9_*](super-sql/functions/geo9_predicates.md) |
| `ST_Area(ST_Intersection(…))`, `ST_Length(ST_Intersection(…))` | [geo_crossings, geo_intersection_area, geo_area_shares, geo_length_in](super-sql/operators/geo_intersection_area.md) |
| `ST_Area(geography)`, on whole layers | [geo_area](super-sql/operators/geo_area.md) |
| `ST_IsValid`, `ST_IsValidReason`, `ST_IsSimple` | [geo_prepare_valid, geo_valid_pairs, geo_validate](super-sql/operators/geo_validate.md) |
| `ST_Simplify`, `ST_SimplifyPreserveTopology`, `ST_CoverageSimplify` | [geo_dp_*](super-sql/operators/geo_simplify.md) |
| `ST_Intersection`, `ST_Difference`, `ST_Union`, `ST_SymDifference` (polygon layers, as geometries) | [geo_overlay](super-sql/multi-step/geo_overlay.md) (multi-step) |
| `ST_BuildArea`, `ST_Polygonize` | [geo_build](super-sql/multi-step/geo_build.md) (multi-step) |
| `ST_Buffer` (round ends and joins, `quad_segs`) | [geo_buffer](super-sql/multi-step/geo_buffer.md) (multi-step) |
| `ORDER BY geom <-> point LIMIT N` (KNN) | [geo_knn, geo_knn_others](super-sql/operators/geo_knn.md) |
| `ST_ClusterDBSCAN`, `ST_ClusterWithin` | [geo_dbscan, geo_cluster_within](super-sql/operators/geo_dbscan.md) |
| `ST_ClusterIntersecting`, `ST_ClusterIntersectingWin`, `ST_ClusterKMeans` | [geo_cluster_intersecting, geo-kmeans.sh](super-sql/operators/geo_cluster.md) |
| `ST_VoronoiPolygons`, `ST_DelaunayTriangles` | [geo_voronoi, geo_delaunay](super-sql/operators/geo_voronoi.md) |
| `ST_HexagonGrid` with a count by cell | [geo_hex_bin](super-sql/operators/geo_hex.md) |
| `ST_SquareGrid`, `ST_GeometricMedian`, `ST_GeneratePoints` (with a seed) | [geo_square_grid, st_geometricmedian, st_generatepoints](super-sql/functions/st_points.md) |
| none: spatial weights, Moran's I, LISA (analytic and by permutation), Geary's C, join counts, Lee's L, IDW to any places (PostGIS: to a raster only), the variogram and its fit, geographically weighted statistics and regression, emerging hot spots, Getis-Ord Gi*, empirical Bayes rates, centrography, kernel density, Clark-Evans, Ripley's K and L, quadrat test (R's spdep, spatstat, aspace) | [Spatial Statistics](super-sql/statistiques/intro.md) |
| `ST_PointOnSurface` | [geo_point_on_surface](super-sql/operators/geo_point_on_surface.md) |
| `ST_Distance(geography)`, points to polygons | [geo_edge_rows, geo_near_boxes, geo_point_distance](super-sql/operators/geo_measures.md) |
| `ST_Distance(geography)`, two points; the internals of `ST_Area(geography)` | [geo_geodesic, geo_edge_area](super-sql/functions/geo_geodesy.md) |
| `ST_Multi`, `Box2D` | [geo_to_multipolygon, geo_bbox](super-sql/functions/geo_geometry.md), [geo_polygons](super-sql/operators/geo_utilities.md) |
| `shp2pgsql`, `ogr2ogr` (loading) | [File Formats](super-sql/preparer/formats.md) (`ogr2ogr` to GeoJSONSeq), [geo_from_geoarrow](super-sql/functions/geo_from_geoarrow.md), [geo_geoarrow_rows](super-sql/operators/geo_geoarrow.md) |
| `ST_GeomFromGeoJSON`, `ST_Point`, `ST_MakeEnvelope`, … | [constructors](super-sql/functions/st_constructors.md) |
| `ST_X`, `ST_GeometryType`, `ST_NPoints`, … | [accessors](super-sql/functions/st_accessors.md) |
| `ST_Force2D`, `ST_FlipCoordinates`, `ST_Reverse` | [editors](super-sql/functions/st_editors.md) |
| `ST_XMin`, `ST_Envelope`, `ST_Expand`, … | [bounding box](super-sql/functions/st_bbox.md) |
| `ST_Area`, `ST_Length`, `ST_Distance`, `ST_DWithin`, … | [measures](super-sql/functions/st_measures.md) |
| `ST_Azimuth`, `ST_Project` | [azimuth and projection](super-sql/functions/st_azimuth.md) |
| `ST_Centroid` | [centroid](super-sql/functions/st_centroid.md) |
| `ST_ConvexHull`, `ST_MinimumBoundingRadius`, `ST_MinimumBoundingCircle`, `ST_OrientedEnvelope`, `ST_MaximumInscribedCircle` | [hulls and enclosing shapes](super-sql/functions/st_hulls.md) |
| `ST_MakeValid` (polygons) | [geo_makevalid](super-sql/multi-step/geo_makevalid.md) |
| `ST_ConcaveHull` (without holes) | [geo_concavehull](super-sql/multi-step/geo_concavehull.md) |
| `ST_Intersects`, `ST_Contains`, `ST_Covers`, … (a point against a point or a polygon) | [predicates](super-sql/functions/st_predicates.md) |
| `ST_AsText`, `ST_AsGeoJSON` | [output as text](super-sql/functions/st_output.md) |
| `ST_Transform` (Québec projections: EPSG 3857, 32198, 6622, 32183–32190, 2945–2952; UTM: 32601–32660, 32701–32760, 26901–26923, NAD83(CSRS) zones 7N–22N) | [st_transform](super-sql/functions/st_transform.md) |
| `ST_Polygon`, `ST_Collect`, `ST_Extent`, `ST_NumPoints` | [collections and extent](super-sql/functions/st_collections.md) |
| `ST_DistanceSphere`, `ST_ClosestPoint`, `ST_ShortestLine` (a point and a geometry) | [sphere distance and closest point](super-sql/functions/st_closest.md) |
| `ST_HausdorffDistance`, `ST_FrechetDistance`, `ST_MaxDistance`, `ST_LongestLine` | [comparing two geometries](super-sql/functions/st_compare.md) |
| `ST_LineLocatePoint`, `ST_Segmentize`, `ST_Node`, `ST_Split` (lines), `ST_LineMerge`, `ST_Subdivide` | [lines](super-sql/functions/st_lines.md) |
| `ST_AsBinary`, `ST_AsEWKB`, `ST_AsHEXEWKB`, `ST_GeomFromWKB`, `ST_GeomFromEWKB`, `ST_AsEncodedPolyline`, `ST_LineFromEncodedPolyline`, `ST_TileEnvelope`, `ST_AsMVTGeom` | [WKB, polylines, vector tiles](super-sql/functions/st_binary.md) |
| `ST_AsMVT`, `ST_AsFlatGeobuf`, `ST_FromFlatGeobuf` | [geo_asmvt, geo_asflatgeobuf, geo_fromflatgeobuf](super-sql/operators/geo_formats.md) |
| `geocode`, `normalize_address` (postgis_tiger_geocoder, United States) | [geo_geocode, geo_address_parse](super-sql/operators/geo_geocode.md), for Québec |
| `ST_LineInterpolatePoint`, `ST_LineSubstring` | [linear referencing](super-sql/functions/st_linear_referencing.md) |
| `ST_SnapToGrid`, `ST_Translate`, `ST_Scale`, `ST_Rotate`, `ST_Affine`, `ST_ClipByBox2D` | [affine, grid and clip](super-sql/functions/st_affine.md) |
| `ST_GeomFromText`, `ST_GeomFromEWKT`, `ST_AsEWKT`, `ST_AsSVG`, `ST_AsKML`, `ST_AsGML`, `ST_GeoHash`, `ST_PointFromGeoHash` | [WKT, SVG, KML, GML, geohash](super-sql/functions/st_formats.md) |

## Not Available

Projections other than those used in Québec and UTM
(`ST_Transform` knows WGS 84, NAD83, NAD83(CSRS), Web Mercator, Québec
Lambert, the MTM zones 3–10 and the UTM zones, without datum shifts; others will be added progressively, see
[Supported Projections](super-sql/functions/st_transform.md#supported-projections); WKT and EWKT input is
available with [`st_geomfromtext`](super-sql/functions/st_formats.md#st_geomfromtext)),
and constructions that build a new geometry from others
other than the polygon overlay and the buffer (`ST_Union` or `ST_Intersection` as scalars on two geometries:
the [multi-step operations](super-sql/multi-step/intro.md) work on whole layers).
