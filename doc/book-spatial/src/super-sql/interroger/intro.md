# Query

The second half of the extension answers questions about data already there:
where each point is, which shapes meet, how far, how large. These entries
only read: queries built from them run on a read-only database, and the
operators that relate layers read the tables of
[Preparing Layers](../preparer/index-spatial.md).

Each entry is marked **operator** (a pipe stage, for whole layers) or
**function** (a scalar function, for one value at a time).

| Section | What it answers | PostGIS |
|---|---|---|
| [Locating and Relating](relations.md) | which polygon holds a point; which polygons meet, and how | `ST_Contains`, `ST_Intersects`, `ST_Relate` |
| [Measuring](mesurer.md) | areas, lengths, distances, directions | `ST_Area`, `ST_Distance`, `ST_Azimuth` |
| [Neighbours and Clusters](voisins.md) | the N points nearest to each point; clusters of density | `ORDER BY geom <-> point LIMIT N`, `ST_ClusterDBSCAN` |
| [Reading Geometries](lire.md) | the parts, bounds and text of a geometry | accessors, `Box2D`, `ST_AsText` |
