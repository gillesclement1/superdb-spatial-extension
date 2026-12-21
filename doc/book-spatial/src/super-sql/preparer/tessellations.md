# Tessellations

A tessellation covers the plane with cells, without gaps or overlaps.  Counting points or measuring polygons by
cell gives maps and statistics whose units are all alike, unlike administrative boundaries.

| Entry | Kind | Cells | What it does |
|---|---|---|---|
| [geo_hex_bin](../operators/geo_hex.md) | operator, functions | hexagons of a fixed grid in Québec Lambert | the hexagon of each point, and the points of each hexagon |
| [geo_scan](../operators/geo_scan.md) | operator | squares or hexagons of any planar grid | the cells whose centre lies in each polygon: rasterization |
| [geo_voronoi, geo_delaunay](../operators/geo_voronoi.md) | operators | the cell of each point, the part of the plane nearest to it; Delaunay triangles | the zone each point serves |

Hexagons are the usual choice for density maps: every neighbour is at the same distance from the centre, and their
outline follows curved patterns better than squares.  Square grids match rasters and image tiles.

Hexagons and squares are fixed grids; Voronoi cells are built from the points themselves, one per point, small where
points are dense and large where they are sparse.
