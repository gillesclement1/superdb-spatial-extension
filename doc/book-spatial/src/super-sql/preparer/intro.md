# Prepare and Build

The first half of the extension produces data: it reads layers in, checks and
cleans them, prepares the tables that make spatial joins fast, and builds new
geometries (shapes, overlays, tessellations). Its results are usually kept, as database
tables or files, and queried many times afterwards with the entries of
[Query](../interroger/intro.md).

Each entry is marked by how it is called:

- **operator**: a stream operator, a pipe stage (`op`), for work across whole
  layers in bulk;
- **function**: a scalar function (`fn`), for one value at a time;
- **multi-step**: a multi-step operation, a sequence of queries run by a driver
  script, for results that one SuperSQL query cannot compute yet.

(The five kinds of building blocks are set out in the
[Introduction](../../intro.md#how-it-works).)

| Section | What it does | PostGIS |
|---|---|---|
| [Reading Data](lire.md) | GeoParquet, text formats, projections | `ST_GeomFromText`, `ST_Transform`, `shp2pgsql` |
| [Checking and Cleaning](verifier.md) | validity, simplification | `ST_IsValid`, `ST_Simplify` |
| [Preparing Layers](index-spatial.md) | the spatial index of the extension, as prepared datasets | `CREATE INDEX … USING GIST` |
| [Building Geometries](construire.md) | new points, lines and polygons from others | constructors, editors, `ST_Centroid` |
| [Building Polygons and Overlays](../multi-step/intro.md) | rings from segments, union, intersection, difference | `ST_Polygonize`, `ST_Union`, `ST_Intersection` |
| [Tessellations](tessellations.md) | hexagons and grid cells: points by hexagon, cells in polygons | `ST_HexagonGrid`, `ST_AsRaster` |
