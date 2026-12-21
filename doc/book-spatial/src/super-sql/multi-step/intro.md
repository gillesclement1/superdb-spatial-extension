# Multi-step Operations

Some results cannot be computed by one SuperSQL query yet: building polygon rings means following segments from
one to the next until each ring closes, and the overlay of two layers needs those rings at the end, and so does a buffer.  Each of these
operations is a sequence of queries over whole layers, run by a small shell driver on a throwaway SuperDB
database: each step reads the tables the previous ones loaded, and the driver repeats a step until nothing changes.

The steps themselves are ordinary [operators](../operators/intro.md) declared by the library; the driver only
orders them and loads their results.  That is why these pages document a command line rather than a pipe stage.

| Operation | Driver | PostGIS equivalent | |
|---|---|---|---|
| [geo_overlay](geo_overlay.md) | `scripts/geo-overlay.sh` | `ST_Intersection`, `ST_Difference`, `ST_Union`, `ST_SymDifference` | polygon overlay, built as polygons |
| [geo_buffer](geo_buffer.md) | `scripts/geo-buffer.sh` | `ST_Buffer` | the places within a distance of a geometry (D < 0: a polygon shrunk) |
| [geo_build](geo_build.md) | `scripts/geo-build.sh` | `ST_BuildArea`, `ST_Polygonize` | polygons from oriented boundary segments |

The drivers take `super` from the `PATH` (or `$SUPER`) and the library from `../lib` (or `$GEO_LIB`).

Other operators also work in stages, each loading a table of the current database, but are documented as
operators because each stage is one query you run yourself: [geo_prepare](../operators/geo_prepare.md),
[geo_de9im_staged](../operators/geo_de9im.md) and [geo_dp_*](../operators/geo_simplify.md).

These operations become single operators once SuperSQL can carry the iteration itself: SuperDB's
[recursive functions](https://superdb.org/super-sql/declarations/functions.html) and its new `get`/`put` table
functions are the way there,
and a recursive variant of the ring construction already exists in the library (`geo-build-rec.spq`).
