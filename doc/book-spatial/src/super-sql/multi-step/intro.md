# Multi-step Operations

Some results cannot be computed by one SuperSQL query: building polygon rings means following segments from
one to the next until each ring closes, and the overlay of two layers needs those rings at the end, and so does a buffer.  Each of these
operations is a sequence of queries over whole layers, run by a small shell driver on a throwaway SuperDB
database: each step reads the tables the previous ones loaded, and the driver repeats a step until nothing changes.

The steps themselves are ordinary [operators](../operators/intro.md) declared by the library; the driver only
orders them and loads their results.  That is why these pages document a command line rather than a pipe stage.

A driver script runs on a SuperDB database of its own, created and removed for the run: give it a file in and a
file out.

| Operation | Driver | PostGIS equivalent | |
|---|---|---|---|
| [geo_overlay](geo_overlay.md) | `scripts/geo-overlay.sh` | `ST_Intersection`, `ST_Difference`, `ST_Union`, `ST_SymDifference` | polygon overlay, built as polygons |
| [geo_buffer](geo_buffer.md) | `scripts/geo-buffer.sh` | `ST_Buffer` | the places within a distance of a geometry (D < 0: a polygon shrunk) |
| [geo_build](geo_build.md) | `scripts/geo-build.sh` | `ST_BuildArea`, `ST_Polygonize` | polygons from oriented boundary segments |

> [!NOTE]
> **Under `super db` only, on the branch `main`.**  The steps of [geo_build](geo_build.md) and [geo_overlay](geo_overlay.md), and the operators they call, read tables of the database (geo_b*, geo_o*), always
> on its branch `main` (`from <table>@main`).  They run only under `super db`; under `super -c` the query stops
> before it reads anything, and the first line of the error is
>
> ```
> unknown argument "commit" in <file>.spq at line <n>, column <c>:
> ```
>
> (the place of the first read of a table).  Before this rule, `super -c` read a file of the table's name in the
> current directory instead, and reread it once per input row: wrong results ([Changes](../../changes.md)).

**The form of the input.**  A driver gives its geometries in the form of its input: GeoJSON in, GeoJSON out (the
rows of 1.x, byte for byte), typed in, typed out, never a mix in one output (a layer with any GeoJSON geometry gives
GeoJSON).  `geo-build.sh` from segments, which have no geometry, gives the typed form, as the constructors.

The drivers take `super` from the `PATH` (or `$SUPER`) and the library from `../lib` (or `$GEO_LIB`).  The
`super` on the `PATH` must be a recent build (see [Installation](../../getting-started/install.md)): a release build
fails on the library.

Other operators also work in stages, each loading a table of the current database, but are documented as
operators because each stage is one query you run yourself: [geo_prepare](../operators/geo_prepare.md),
[geo_de9im_staged](../operators/geo_de9im.md) and [geo_dp_*](../operators/geo_simplify.md).

The library also holds an experimental variant of the ring construction that uses SuperDB's
[recursive functions](https://superdb.org/super-sql/declarations/functions.html) instead of a driver
(`geo-build-rec.spq`, which needs `get()`, see [Installation](../../getting-started/install.md)).
