# SuperSQL Extension

The extension is SuperSQL code: [functions](functions/intro.md) and
[operators](operators/intro.md) declared with SuperSQL's
[`fn`](https://superdb.org/super-sql/declarations/functions.html) and
[`op`](https://superdb.org/super-sql/declarations/operators.html)
declarations, in the library files.  It adds no syntax and no data type to
the language: a spatial query is a SuperSQL query that calls them.

This part of the book follows the structure of the
[SuperSQL reference](https://superdb.org/super-sql/intro.html), and
documents only what the extension adds:
* [Queries](queries.md): how a query includes the library, and the two
  shapes of spatial queries, on files and on a database;
* [Types](types.md): the types of the values the extension reads and
  writes, geometries first;
* [Operators](operators/intro.md): the `geo_*` operators, which turn
  streams of rows into streams of rows across whole layers;
* [Functions](functions/intro.md): the scalar `st_*` functions named after
  PostGIS, and the scalar `geo_*` helpers.
* [Multi-step Operations](multi-step/intro.md): the polygon overlay and
  the ring construction, which run several queries through a small driver.

The five kinds of building blocks (scalar functions, stream operators,
prepared datasets, multi-step operations, driver scripts) are set out in the
[Introduction](../intro.md#how-it-works).

There are no aggregate functions yet: SuperSQL does not declare user
aggregates.  Aggregating geometries (a union of polygons, the extent of a
layer) is done today with SuperSQL's own aggregates over the values the
extension computes, for instance `min` and `max` of the boxes given by
[spatial.bbox](functions/geo_geometry.md#geo_bbox).

## Naming

| Prefix | Kind | Example |
|---|---|---|
| `st_` | scalar function with a PostGIS name, lower case | `spatial.area(g)` |
| `geo_` | operator on a stream of rows, or scalar helper | `spatial.areas`, `spatial.bbox(g)` |
| `geo9_` | predicate on a DE-9IM matrix | `spatial.im_touches(im)` |
| `_geo`, `_st` | internal, not to be called | |

Names are lower case only: SuperSQL user functions are case sensitive, and
`ST_Area` is not `spatial.area`.
