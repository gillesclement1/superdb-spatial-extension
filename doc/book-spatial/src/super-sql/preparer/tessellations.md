# Tessellations

A tessellation covers the plane with cells, without gaps or overlaps.  Counting points or measuring polygons by
cell gives maps and statistics whose units are all alike, unlike administrative boundaries.

**Under `super db` only.**  [spatial.voronoi and spatial.delaunay](../operators/geo_voronoi.md) read tables of the database (geo_knn_points, geo_knn_counts): they run under
`super db`, and under `super -c` the query stops with an error (see
[Queries on Files, Queries on a Database](../queries.md#queries-on-files-queries-on-a-database)).

| Entry | Kind | Cells | What it does |
|---|---|---|---|
| [spatial.hex_bin](../operators/geo_hex.md) | operator, functions | hexagons of a fixed grid in Québec Lambert | the hexagon of each point, and the points of each hexagon |
| [spatial.scan](../operators/geo_scan.md) | operator | squares or hexagons of any planar grid | the cells whose centre lies in each polygon: rasterization |
| [spatial.voronoi, spatial.delaunay](../operators/geo_voronoi.md) | operators | the cell of each point, the part of the plane nearest to it; Delaunay triangles | the zone nearest to each point, as the crow flies (not by road) |

Hexagons are the usual choice for density maps: every neighbour is at the same distance from the centre, and their
outline follows curved patterns better than squares.  Square grids match rasters and image tiles.

Hexagons and squares are fixed grids; Voronoi cells are built from the points themselves, one per point, small where
points are dense and large where they are sparse.  To compare them on real data, the pages show each on a map: the shops of Montréal
counted in hexagons ([spatial.hex_bin](../operators/geo_hex.md#common-uses)) and the nearest hospital of each place of
Bas-Saint-Laurent as Voronoi cells ([spatial.voronoi](../operators/geo_voronoi.md#common-uses)).
