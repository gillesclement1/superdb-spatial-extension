# Tessellations

A tessellation covers the plane with cells, without gaps or overlaps.  Counting points or measuring polygons by
cell gives maps and statistics whose units are all alike, unlike administrative boundaries.

**Under `super db` only, on the branch `main`.**  [geo_voronoi and geo_delaunay](../operators/geo_voronoi.md) read tables of the database (geo_knn_points, geo_knn_counts), always
on its branch `main` (`from <table>@main`).  They run only under `super db`; under `super -c` the query stops
before it reads anything, and the first line of the error is

```
unknown argument "commit" in <file>.spq at line <n>, column <c>:
```

(the place of the first read of a table).  Before this rule, `super -c` read a file of the table's name in the
current directory instead, and reread it once per input row: wrong results ([Changes](../../changes.md)).

| Entry | Kind | Cells | What it does |
|---|---|---|---|
| [geo_hex_bin](../operators/geo_hex.md) | operator, functions | hexagons of a fixed grid in Québec Lambert | the hexagon of each point, and the points of each hexagon |
| [geo_scan](../operators/geo_scan.md) | operator | squares or hexagons of any planar grid | the cells whose centre lies in each polygon: rasterization |
| [geo_voronoi, geo_delaunay](../operators/geo_voronoi.md) | operators | the cell of each point, the part of the plane nearest to it; Delaunay triangles | the zone nearest to each point, as the crow flies (not by road) |

Hexagons are the usual choice for density maps: every neighbour is at the same distance from the centre, and their
outline follows curved patterns better than squares.  Square grids match rasters and image tiles.

Hexagons and squares are fixed grids; Voronoi cells are built from the points themselves, one per point, small where
points are dense and large where they are sparse.
