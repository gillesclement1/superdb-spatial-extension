# Query

The second half of the extension answers questions about data already there:
where each point is, which shapes meet, how far, how large.  The functions
answer for one value at a time; the operators that relate whole layers read
the prepared datasets of [Preparing Layers](../preparer/index-spatial.md):
prepare once, query many times.

Each entry is marked **operator** (a stream operator, a pipe stage, for whole
layers) or **function** (a scalar function, for one value at a time).

| Section | What it answers | PostGIS |
|---|---|---|
| [Locating and Relating](relations.md) | which polygon holds a point; which polygons meet, and how | `ST_Contains`, `ST_Intersects`, `ST_Relate` |
| [Measuring](mesurer.md) | areas, lengths, distances, directions | `ST_Area`, `ST_Distance`, `ST_Azimuth` |
| [Neighbours and Clusters](voisins.md) | the N points nearest to each point; clusters of density | `ORDER BY geom <-> point LIMIT N`, `ST_ClusterDBSCAN` |
| [Reading Geometries](lire.md) | the parts, bounds and text of a geometry | accessors, `Box2D`, `ST_AsText` |

These entries do not change the layers, with one exception: the contacts that
[spatial.de9im_staged](../operators/geo_de9im.md) reads are loaded first into the
working table `de9im_contacts`.
