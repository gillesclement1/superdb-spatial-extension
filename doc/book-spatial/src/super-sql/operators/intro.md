# Operators

The `geo_*` operators are SuperSQL
[operators](https://superdb.org/super-sql/declarations/operators.html)
declared by the library: pipe stages that turn a stream of rows into
another, so that work across whole layers runs in bulk on SuperDB's vector
engine.  Each page gives the shape of the rows in and out (see
[Types](../types.md)), the library files to include, and the PostGIS
equivalent.

Operators that relate layers read tables prepared in a SuperDB database
(see [Queries](../queries.md#queries-on-files-queries-on-a-database)).

The pages of the operators that measure and relate layers open with an
**At a glance** table (units, coordinate assumption, edge cases,
limitations, related pages), as described in
[How a Reference Page Is Organized](../functions/intro.md#how-a-reference-page-is-organized).

| Operator | PostGIS equivalent | |
|---|---|---|
| [spatial.prepare, spatial.prepare_locate, spatial.prepare_area, spatial.prepare_lines, spatial.prepare_valid](geo_prepare.md) | `CREATE INDEX … USING GIST` | prepare a layer into database tables |
| [spatial.locate](geo_locate.md) | `ST_Intersects`, `ST_Contains` (point, polygon) | the polygons that hold each point |
| [spatial.contacts, spatial.relate](geo_relate.md) | `ST_Intersects`, `ST_Within` (polygon, polygon) | intersection and inclusion of polygon pairs |
| [spatial.de9im_staged, spatial.de9im](geo_de9im.md) | `ST_Relate`, `ST_Touches`, `ST_Overlaps`, … | DE-9IM matrix of polygon pairs |
| [spatial.crossings, spatial.intersection_area, spatial.area_shares, spatial.length_in](geo_intersection_area.md) | `ST_Area(ST_Intersection(…))` | area of intersections, length of lines in polygons |
| [spatial.areas](geo_area.md) | `ST_Area(geography)` | geodesic area of polygons |
| [spatial.prepare_valid, spatial.valid_pairs, spatial.validate](geo_validate.md) | `ST_IsValid`, `ST_IsValidReason`, `ST_IsSimple` | validity of polygons |
| [spatial.dp_*](geo_simplify.md) | `ST_Simplify`, `ST_CoverageSimplify` | Douglas-Peucker, shared boundaries kept |
| [spatial.scan](geo_scan.md) | `ST_AsRaster`, `gdal_rasterize` | the grid cells whose centre lies in each polygon |
| [spatial.point_on_surface](geo_point_on_surface.md) | `ST_PointOnSurface` | a point inside each polygon |
| [spatial.edge_rows, spatial.near_boxes, spatial.point_distance](geo_measures.md) | `ST_Distance(geography)` | distance from points to polygons |
| [spatial.polygons, spatial.box_cells, spatial.point_cells](geo_utilities.md) | `ST_Multi`, `Box2D`, GiST | normalisation, boxes, grid join |
| [spatial.geoarrow_rows](geo_geoarrow.md) | (loading) | GeoParquet input |
| [spatial.weights_*, spatial.spatial_lag](geo_weights.md) | none (R: `spdep::poly2nb`, `knn2nb`, `dnearneigh`, `nb2listw`, `lag.listw`) | spatial weights in a table, spatial lag |
| [spatial.moran, spatial.lisa](geo_moran.md) | none (R: `spdep::moran.test`, `localmoran`) | global and local Moran's I |
| [spatial.gi, spatial.gi_star](geo_gi.md) | none (R: `spdep::localG`) | hot spots |
| [spatial.eb_rate](geo_eb_rate.md) | none (R: `spdep::EBest`, `EBlocal`) | empirical Bayes rates |
| [spatial.mean_center, spatial.std_distance, spatial.std_ellipse](geo_centrography.md) | `ST_Centroid` of a collection, unweighted (R: `aspace`) | centre, spread and direction of points |
| [spatial.kde, spatial.kde_sum, spatial.kde_bandwidth](geo_kde.md) | none (R: `spatstat::density.ppp`) | kernel density |
| [spatial.clark_evans](geo_clark_evans.md) | none (R: `spatstat::clarkevans.test`) | nearest-neighbour index |
| [spatial.square_grid](../functions/st_points.md#spatialsquare_grid) | `ST_SquareGrid` | square grid over a geometry |

Every name on these pages is an operator (`op`): a pipe stage.  The scalar `geo_*` and `geo9_*` helpers used
with them are [functions](../functions/intro.md#geo_-functions), and the overlay and the ring construction, which
take several queries, are [multi-step operations](../multi-step/intro.md).
