# Find by Task

Start from the question.  Each row names the entry to use, and the page of the path that explains the idea behind
it, for a reader new to spatial data.

## Load, Check and Convert

| I want to… | Use | The idea |
|---|---|---|
| read a GeoJSON file from an open data portal as rows | `unnest features \| values {...properties, geometry}` | [From GeoJSON to a Layer](geospatial/geojson.md) |
| read GeoParquet, Shapefile, GeoPackage, WKT, WKB | [Reading Data](super-sql/preparer/lire.md), [File Formats](super-sql/preparer/formats.md) | [From GeoJSON to a Layer](geospatial/geojson.md) |
| turn a Québec civic address into a position | [spatial.geocode](super-sql/operators/geo_geocode.md) | [Coordinates and Reference Systems](geospatial/coordinates.md) |
| convert coordinates between longitude and latitude and a projection, such as a projected layer before `spatial.prepare` or `spatial.knn`, which take degrees only | [spatial.transform](super-sql/functions/st_transform.md) | [Coordinates and Reference Systems](geospatial/coordinates.md) |
| find the invalid polygons of a layer, and why | [spatial.validate](super-sql/operators/geo_validate.md) | [Data Quality](geospatial/quality.md) |
| repair them | [geo_makevalid](super-sql/multi-step/geo_makevalid.md) | [Data Quality](geospatial/quality.md) |
| simplify a layer without opening gaps between neighbours | [geo_simplify](super-sql/operators/geo_simplify.md) | [Data Quality](geospatial/quality.md#fidelity-and-level-of-detail) |
| store a layer in the typed form, or write GeoJSON back | [Queries on Typed Geometries](super-sql/typed-geometries.md) | [Geometries as ADM Values](geospatial/adm-values.md) |
| read the coordinates of a geometry, its number of points, its parts or its rings | [Accessors](super-sql/functions/st_accessors.md) | [Geometries as ADM Values](geospatial/adm-values.md) |

## Locate and Relate

| I want to… | Use | The idea |
|---|---|---|
| know which polygon holds one point | [spatial.contains, spatial.covers, spatial.intersects](super-sql/functions/st_predicates.md) | [Relations](geospatial/relations.md) |
| know which polygon holds each point of a layer | [spatial.locate](super-sql/operators/geo_locate.md) | [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) |
| keep the rows near a place, fast | [Filter by Box, Then Refine](super-sql/functions/st_bbox.md#filter-by-box-then-refine), [Spatial Indexing the ADM Way](spatial-indexing.md) | [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) |
| know which polygons of two layers meet, or lie within others | [spatial.relate](super-sql/operators/geo_relate.md) | [Relations](geospatial/relations.md) |
| know whether two polygons touch, overlap or cross | [spatial.de9im_staged](super-sql/operators/geo_de9im.md) | [The DE-9IM Matrix, Step by Step](geospatial/relations.md#the-de-9im-matrix-step-by-step) |
| find the points within a distance of a place | [spatial.dwithin](super-sql/functions/st_measures.md#spatialdwithin) | [Understanding Distances, Areas and Units](geospatial/units.md) |
| find the N nearest points of each point | [spatial.knn](super-sql/operators/geo_knn.md) | [Understanding Distances, Areas and Units](geospatial/units.md) |
| prepare a layer once, so that whole layers can be related to it | [spatial.prepare](super-sql/operators/geo_prepare.md) | [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) |
| write a join of two layers on a spatial condition, in SQL or in pipes | [Joining on a Spatial Predicate](joins.md) | [Boxes, Indexes and Spatial Joins](geospatial/boxes.md) |
| group polygons that touch, or points within a distance of each other | [spatial.components, spatial.cluster_intersecting](super-sql/operators/geo_cluster.md), [spatial.cluster_within](super-sql/operators/geo_dbscan.md) | [Relations](geospatial/relations.md) |
| split points into k groups | [geo-kmeans.sh](super-sql/operators/geo_cluster.md#geo-kmeanssh) | [Point Patterns](super-sql/statistiques/points.md) |

## Measure

| I want to… | Use | The idea |
|---|---|---|
| the area of a polygon, or of every polygon of a layer | [spatial.area](super-sql/functions/st_measures.md#spatialarea), [spatial.areas](super-sql/operators/geo_area.md) | [Measuring on a Curved Earth](geospatial/measuring.md) |
| the length of a line, the perimeter of a polygon | [spatial.length, spatial.perimeter](super-sql/functions/st_measures.md) | [Measuring on a Curved Earth](geospatial/measuring.md) |
| the distance between two places | [spatial.distance](super-sql/functions/st_measures.md#spatialdistance) | [Understanding Distances, Areas and Units](geospatial/units.md) |
| the distance from every point of a layer to the polygons of another | [spatial.point_distance](super-sql/operators/geo_measures.md#geo_point_distance) | [Understanding Distances, Areas and Units](geospatial/units.md) |
| how much of each polygon lies in another | [spatial.intersection_area](super-sql/operators/geo_intersection_area.md) | [Building Geometries](geospatial/building.md#cutting-and-combining-areas) |
| the length of a road or a river inside each polygon | [spatial.length_in](super-sql/operators/geo_intersection_area.md) | [Measuring on a Curved Earth](geospatial/measuring.md) |
| how far apart two outlines are, to compare two versions of a boundary | [spatial.hausdorffdistance, geo-frechet.sh](super-sql/functions/st_compare.md) | [Data Quality](geospatial/quality.md#fidelity-and-level-of-detail) |
| a point at a given distance along a line, or the part of a line between two distances | [Linear Referencing](super-sql/functions/st_linear_referencing.md) | [Measuring on a Curved Earth](geospatial/measuring.md) |
| a direction between two points | [spatial.azimuth](super-sql/functions/st_azimuth.md) | [Understanding Distances, Areas and Units](geospatial/units.md) |
| the point at a distance and a direction from another | [spatial.project](super-sql/functions/st_azimuth.md#spatialproject) | [Measuring on a Curved Earth](geospatial/measuring.md) |

## Build

| I want to… | Use | The idea |
|---|---|---|
| a point from longitude and latitude columns, a box or a line from numbers | [Constructors](super-sql/functions/st_constructors.md) | [Geometries as ADM Values](geospatial/adm-values.md) |
| one point inside each polygon, for a label; the centre of a shape | [spatial.point_on_surface](super-sql/operators/geo_point_on_surface.md), [spatial.centroid](super-sql/functions/st_centroid.md) | [Building Geometries](geospatial/building.md) |
| the band within a distance of a river or a road | [geo_buffer](super-sql/multi-step/geo_buffer.md) | [Building Geometries](geospatial/building.md#the-places-within-a-distance) |
| polygons from boundary segments | [geo_build](super-sql/multi-step/geo_build.md) | [Building Geometries](geospatial/building.md) |
| cut, merge or split lines | [Lines](super-sql/functions/st_lines.md) | [Building Geometries](geospatial/building.md) |
| the intersection, difference or union of two layers | [geo_overlay](super-sql/multi-step/geo_overlay.md) | [Building Geometries](geospatial/building.md#cutting-and-combining-areas) |
| the shape that encloses a set of points | [spatial.convexhull](super-sql/functions/st_hulls.md#spatialconvexhull), [geo_concavehull](super-sql/multi-step/geo_concavehull.md) | [Building Geometries](geospatial/building.md#shapes-that-enclose) |
| count points in hexagons, or cut space into cells | [spatial.hex_bin](super-sql/operators/geo_hex.md), [spatial.voronoi](super-sql/operators/geo_voronoi.md) | [Counts in Hexagons or a Kernel Density?](super-sql/operators/geo_kde.md#counts-in-hexagons-or-a-kernel-density) |
| the grid cells whose centre lies in each polygon, as a raster would | [spatial.scan](super-sql/operators/geo_scan.md) | [Tessellations](super-sql/preparer/tessellations.md) |
| a square grid over an area, or random points inside it | [spatial.square_grid, spatial.generatepoints](super-sql/functions/st_points.md) | [Tessellations](super-sql/preparer/tessellations.md) |
| move, rotate, scale or snap a geometry | [Affine, Grid and Clip](super-sql/functions/st_affine.md) | [Building Geometries](geospatial/building.md) |

## Analyse

| I want to… | Use | The idea |
|---|---|---|
| know whether similar values sit next to each other | [spatial.moran, spatial.lisa](super-sql/operators/geo_moran.md), by permutation [spatial.moran_mc](super-sql/operators/geo_moran_mc.md), [spatial.geary](super-sql/operators/geo_geary.md) | [Spatial Autocorrelation](super-sql/statistiques/autocorrelation.md) |
| decide which areas count as neighbours, and with what weight | [spatial.weights_*](super-sql/operators/geo_weights.md) | [Spatial Weights](super-sql/statistiques/weights.md) |
| the same question for a category (deprived or not) or for two variables | [spatial.joincount](super-sql/operators/geo_joincount.md), [spatial.lee](super-sql/operators/geo_lee.md) | [Spatial Autocorrelation](super-sql/statistiques/autocorrelation.md) |
| find hot spots | [spatial.gi_star](super-sql/operators/geo_gi.md) | [Hot Spots and Rates](super-sql/statistiques/hotspots.md) |
| see how hot spots change from year to year | [spatial.emerging_hotspots](super-sql/operators/geo_emerging_hotspots.md) | [Hot Spots and Rates](super-sql/statistiques/hotspots.md) |
| compare rates of places with small populations | [spatial.eb_rate](super-sql/operators/geo_eb_rate.md) | [Hot Spots and Rates](super-sql/statistiques/hotspots.md) |
| map where points are dense | [spatial.kde](super-sql/operators/geo_kde.md) | [Point Patterns](super-sql/statistiques/points.md) |
| the centre of a set of points and how spread out it is | [spatial.mean_center, spatial.std_distance, spatial.std_ellipse](super-sql/operators/geo_centrography.md) | [Point Patterns](super-sql/statistiques/points.md) |
| test whether points cluster more than chance would put them | [spatial.clark_evans](super-sql/operators/geo_clark_evans.md), [spatial.kest](super-sql/operators/geo_kest.md), [spatial.quadrat_test](super-sql/operators/geo_quadrat_test.md) | [Point Patterns](super-sql/statistiques/points.md) |
| where cases are more likely than among controls (one kind of event against another) | [spatial.relrisk](super-sql/operators/geo_relrisk.md) | [Point Patterns](super-sql/statistiques/points.md) |
| group points into clusters | [spatial.dbscan](super-sql/operators/geo_dbscan.md) | [Point Patterns](super-sql/statistiques/points.md) |
| estimate a value where nothing was measured | [spatial.idw](super-sql/operators/geo_idw.md), [spatial.krige_points](super-sql/operators/geo_krige.md), [spatial.tps_points](super-sql/operators/geo_tps.md) | [Interpolation](super-sql/statistiques/interpolation.md) |
| see how fast a measure changes with distance, before choosing a method | [spatial.variogram](super-sql/operators/geo_variogram.md) | [Interpolation](super-sql/statistiques/interpolation.md) |
| compare interpolation methods on the same points | [spatial.krige_cv, spatial.idw_cv](super-sql/operators/geo_krige.md) | [Interpolation](super-sql/statistiques/interpolation.md) |
| fit a regression whose slopes vary in space | [spatial.gwr](super-sql/operators/geo_gwr.md) | [Geographically Weighted Models](super-sql/statistiques/gw.md) |
| local means, spreads and correlations | [spatial.gwss](super-sql/operators/geo_gwss.md) | [Geographically Weighted Models](super-sql/statistiques/gw.md) |
| a p-value from a z-score or a chi-squared statistic | [The Normal and Chi-Squared Distributions](super-sql/functions/geo_norm.md) | [Spatial Statistics](super-sql/statistiques/intro.md) |

## Write Out

| I want to… | Use | The idea |
|---|---|---|
| write GeoJSON for a map or a web page | `spatial.untyped`, [spatial.asgeojson](super-sql/functions/st_output.md) | [Migrating to 2.0](migration-2.0.md#what-the-constructors-return) |
| write WKT, KML, SVG or a vector tile | [WKT, SVG, KML, GML, Geohash](super-sql/functions/st_formats.md), [spatial.asmvt](super-sql/operators/geo_formats.md) | [File Formats](super-sql/preparer/formats.md) |

Each new function or operator gets a row here.  The words of the field are in the [Glossary](glossary.md); the PostGIS name of each entry, in
[Differences with PostGIS](postgis.md).
