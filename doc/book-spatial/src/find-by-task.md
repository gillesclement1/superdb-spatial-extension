# Find by Task

Start from the question.  Each row names the entry to use, and the page of the path that explains the idea behind
it, for a reader new to spatial data.

## Load, Check and Convert

| I want to… | Use | The idea |
|---|---|---|
| read a GeoJSON file from an open data portal as rows | `unnest features \| values {...properties, geometry}` | [From GeoJSON to a Layer](geospatial/geojson.md) |
| read GeoParquet, Shapefile, GeoPackage, WKT, WKB | [Reading Data](super-sql/preparer/lire.md), [File Formats](super-sql/preparer/formats.md) | [From GeoJSON to a Layer](geospatial/geojson.md) |
| turn a Québec civic address into a position | [geo_geocode](super-sql/operators/geo_geocode.md) | [Coordinates and Reference Systems](geospatial/coordinates.md) |
| convert coordinates between longitude and latitude and a projection, such as a projected layer before `geo_prepare` or `geo_knn`, which take degrees only | [st_transform](super-sql/functions/st_transform.md) | [Coordinates and Reference Systems](geospatial/coordinates.md) |
| find the invalid polygons of a layer, and why | [geo_validate](super-sql/operators/geo_validate.md) | [Data Quality](geospatial/quality.md) |
| repair them | [geo_makevalid](super-sql/multi-step/geo_makevalid.md) | [Data Quality](geospatial/quality.md) |
| simplify a layer without opening gaps between neighbours | [geo_simplify](super-sql/operators/geo_simplify.md) | [Data Quality](geospatial/quality.md#fidelity-and-level-of-detail) |
| store a layer in the typed form, or write GeoJSON back | [Queries on Typed Geometries](super-sql/typed-geometries.md) | [Geometries as ADM Values](geospatial/adm-values.md) |
| read the coordinates of a geometry, its number of points, its parts or its rings | [Accessors](super-sql/functions/st_accessors.md) | [Geometries as ADM Values](geospatial/adm-values.md) |

## Locate and Relate

| I want to… | Use | The idea |
|---|---|---|
| know which polygon holds one point | [st_contains, st_covers, st_intersects](super-sql/functions/st_predicates.md) | [Relations](geospatial/relations.md) |
| know which polygon holds each point of a layer | [geo_locate](super-sql/operators/geo_locate.md) | [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) |
| keep the rows near a place, fast | [Filter by Box, Then Refine](super-sql/functions/st_bbox.md#filter-by-box-then-refine), [Spatial Indexing the ADM Way](spatial-indexing.md) | [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) |
| know which polygons of two layers meet, or lie within others | [geo_relate](super-sql/operators/geo_relate.md) | [Relations](geospatial/relations.md) |
| know whether two polygons touch, overlap or cross | [geo_de9im_staged](super-sql/operators/geo_de9im.md) | [The DE-9IM Matrix, Step by Step](geospatial/relations.md#the-de-9im-matrix-step-by-step) |
| find the points within a distance of a place | [st_dwithin](super-sql/functions/st_measures.md#st_dwithin) | [Understanding Distances, Areas and Units](geospatial/units.md) |
| find the N nearest points of each point | [geo_knn](super-sql/operators/geo_knn.md) | [Understanding Distances, Areas and Units](geospatial/units.md) |
| prepare a layer once, so that whole layers can be related to it | [geo_prepare](super-sql/operators/geo_prepare.md) | [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) |
| write a join of two layers on a spatial condition, in SQL or in pipes | [Joining on a Spatial Predicate](joins.md) | [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) |
| group polygons that touch, or points within a distance of each other | [geo_components, geo_cluster_intersecting](super-sql/operators/geo_cluster.md), [geo_cluster_within](super-sql/operators/geo_dbscan.md) | [Relations](geospatial/relations.md) |
| split points into k groups | [geo-kmeans.sh](super-sql/operators/geo_cluster.md#geo-kmeanssh) | [Point Patterns](super-sql/statistiques/points.md) |

## Measure

| I want to… | Use | The idea |
|---|---|---|
| the area of a polygon, or of every polygon of a layer | [st_area](super-sql/functions/st_measures.md#st_area), [geo_area](super-sql/operators/geo_area.md) | [Measuring on a Curved Earth](geospatial/measuring.md) |
| the length of a line, the perimeter of a polygon | [st_length, st_perimeter](super-sql/functions/st_measures.md) | [Measuring on a Curved Earth](geospatial/measuring.md) |
| the distance between two places | [st_distance](super-sql/functions/st_measures.md#st_distance) | [Understanding Distances, Areas and Units](geospatial/units.md) |
| the distance from every point of a layer to the polygons of another | [geo_point_distance](super-sql/operators/geo_measures.md#geo_point_distance) | [Understanding Distances, Areas and Units](geospatial/units.md) |
| how much of each polygon lies in another | [geo_intersection_area](super-sql/operators/geo_intersection_area.md) | [Building Geometries](geospatial/building.md#cutting-and-combining-areas) |
| the length of a road or a river inside each polygon | [geo_length_in](super-sql/operators/geo_intersection_area.md) | [Measuring on a Curved Earth](geospatial/measuring.md) |
| how far apart two outlines are, to compare two versions of a boundary | [st_hausdorffdistance, geo-frechet.sh](super-sql/functions/st_compare.md) | [Data Quality](geospatial/quality.md#fidelity-and-level-of-detail) |
| a point at a given distance along a line, or the part of a line between two distances | [Linear Referencing](super-sql/functions/st_linear_referencing.md) | [Measuring on a Curved Earth](geospatial/measuring.md) |
| a direction between two points | [st_azimuth](super-sql/functions/st_azimuth.md) | [Understanding Distances, Areas and Units](geospatial/units.md) |
| the point at a distance and a direction from another | [st_project](super-sql/functions/st_azimuth.md#st_project) | [Measuring on a Curved Earth](geospatial/measuring.md) |

## Build

| I want to… | Use | The idea |
|---|---|---|
| a point from longitude and latitude columns, a box or a line from numbers | [Constructors](super-sql/functions/st_constructors.md) | [Geometries as ADM Values](geospatial/adm-values.md) |
| one point inside each polygon, for a label; the centre of a shape | [geo_point_on_surface](super-sql/operators/geo_point_on_surface.md), [st_centroid](super-sql/functions/st_centroid.md) | [Building Geometries](geospatial/building.md) |
| the band within a distance of a river or a road | [geo_buffer](super-sql/multi-step/geo_buffer.md) | [Building Geometries](geospatial/building.md#the-places-within-a-distance) |
| polygons from boundary segments | [geo_build](super-sql/multi-step/geo_build.md) | [Building Geometries](geospatial/building.md) |
| cut, merge or split lines | [Lines](super-sql/functions/st_lines.md) | [Building Geometries](geospatial/building.md) |
| the intersection, difference or union of two layers | [geo_overlay](super-sql/multi-step/geo_overlay.md) | [Building Geometries](geospatial/building.md#cutting-and-combining-areas) |
| the shape that encloses a set of points | [st_convexhull](super-sql/functions/st_hulls.md#st_convexhull), [geo_concavehull](super-sql/multi-step/geo_concavehull.md) | [Building Geometries](geospatial/building.md#shapes-that-enclose) |
| count points in hexagons, or cut space into cells | [geo_hex_bin](super-sql/operators/geo_hex.md), [geo_voronoi](super-sql/operators/geo_voronoi.md) | [Counts in Hexagons or a Kernel Density?](super-sql/operators/geo_kde.md#counts-in-hexagons-or-a-kernel-density) |
| the grid cells whose centre lies in each polygon, as a raster would | [geo_scan](super-sql/operators/geo_scan.md) | [Tessellations](super-sql/preparer/tessellations.md) |
| a square grid over an area, or random points inside it | [geo_square_grid, st_generatepoints](super-sql/functions/st_points.md) | [Tessellations](super-sql/preparer/tessellations.md) |
| move, rotate, scale or snap a geometry | [Affine, Grid and Clip](super-sql/functions/st_affine.md) | [Building Geometries](geospatial/building.md) |

## Analyse

| I want to… | Use | The idea |
|---|---|---|
| know whether similar values sit next to each other | [geo_moran, geo_lisa](super-sql/operators/geo_moran.md), by permutation [geo_moran_mc](super-sql/operators/geo_moran_mc.md), [geo_geary](super-sql/operators/geo_geary.md) | [Spatial Autocorrelation](super-sql/statistiques/autocorrelation.md) |
| decide which areas count as neighbours, and with what weight | [geo_weights_*](super-sql/operators/geo_weights.md) | [Spatial Weights](super-sql/statistiques/weights.md) |
| the same question for a category (deprived or not) or for two variables | [geo_joincount](super-sql/operators/geo_joincount.md), [geo_lee](super-sql/operators/geo_lee.md) | [Spatial Autocorrelation](super-sql/statistiques/autocorrelation.md) |
| find hot spots | [geo_gi_star](super-sql/operators/geo_gi.md) | [Hot Spots and Rates](super-sql/statistiques/hotspots.md) |
| see how hot spots change from year to year | [geo_emerging_hotspots](super-sql/operators/geo_emerging_hotspots.md) | [Hot Spots and Rates](super-sql/statistiques/hotspots.md) |
| compare rates of places with small populations | [geo_eb_rate](super-sql/operators/geo_eb_rate.md) | [Hot Spots and Rates](super-sql/statistiques/hotspots.md) |
| map where points are dense | [geo_kde](super-sql/operators/geo_kde.md) | [Point Patterns](super-sql/statistiques/points.md) |
| the centre of a set of points and how spread out it is | [geo_mean_center, geo_std_distance, geo_std_ellipse](super-sql/operators/geo_centrography.md) | [Point Patterns](super-sql/statistiques/points.md) |
| test whether points cluster more than chance would put them | [geo_clark_evans](super-sql/operators/geo_clark_evans.md), [geo_kest](super-sql/operators/geo_kest.md), [geo_quadrat_test](super-sql/operators/geo_quadrat_test.md) | [Point Patterns](super-sql/statistiques/points.md) |
| where cases are more likely than among controls (one kind of event against another) | [geo_relrisk](super-sql/operators/geo_relrisk.md) | [Point Patterns](super-sql/statistiques/points.md) |
| group points into clusters | [geo_dbscan](super-sql/operators/geo_dbscan.md) | [Point Patterns](super-sql/statistiques/points.md) |
| estimate a value where nothing was measured | [geo_idw](super-sql/operators/geo_idw.md), [geo_krige_points](super-sql/operators/geo_krige.md), [geo_tps_points](super-sql/operators/geo_tps.md) | [Interpolation](super-sql/statistiques/interpolation.md) |
| see how fast a measure changes with distance, before choosing a method | [geo_variogram](super-sql/operators/geo_variogram.md) | [Interpolation](super-sql/statistiques/interpolation.md) |
| compare interpolation methods on the same points | [geo_krige_cv, geo_idw_cv](super-sql/operators/geo_krige.md) | [Interpolation](super-sql/statistiques/interpolation.md) |
| fit a regression whose slopes vary in space | [geo_gwr](super-sql/operators/geo_gwr.md) | [Geographically Weighted Models](super-sql/statistiques/gw.md) |
| local means, spreads and correlations | [geo_gwss](super-sql/operators/geo_gwss.md) | [Geographically Weighted Models](super-sql/statistiques/gw.md) |
| a p-value from a z-score or a chi-squared statistic | [The Normal and Chi-Squared Distributions](super-sql/functions/geo_norm.md) | [Spatial Statistics](super-sql/statistiques/intro.md) |

## Write Out

| I want to… | Use | The idea |
|---|---|---|
| write GeoJSON for a map or a web page | `geo_untyped`, [st_asgeojson](super-sql/functions/st_output.md) | [Migrating to 2.0](migration-2.0.md#what-the-constructors-return) |
| write WKT, KML, SVG or a vector tile | [WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md), [geo_asmvt](super-sql/operators/geo_formats.md) | [File Formats](super-sql/preparer/formats.md) |

Each new function or operator gets a row here.  The words of the field are in the [Glossary](glossary.md); the PostGIS name of each entry, in
[Differences with PostGIS](postgis.md).
