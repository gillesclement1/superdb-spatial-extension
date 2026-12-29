# Preparing Layers

The operators of [Query](../interroger/intro.md) that relate layers (which
polygon holds each point, which polygons meet) read tables prepared once per
layer: the extension's spatial index, kept in a SuperDB database, in place of
a GiST index.

| Entry | Kind | What it does |
|---|---|---|
| [spatial.prepare](../operators/geo_prepare.md) | operator | a polygon layer into the prepared datasets of each query operator |
| [spatial.prepare_knn](../operators/geo_knn.md) | operator | the points of a layer into the cell tables of `spatial.knn` and `spatial.voronoi` |
| [geo_* utilities](../operators/geo_utilities.md) | operators | normalised polygon files, boxes, and a grid join of points and boxes |
