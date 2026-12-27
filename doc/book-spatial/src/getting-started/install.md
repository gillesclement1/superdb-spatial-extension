# Installation

The extension needs two things: SuperDB's `super` command, and the
library files.

## SuperDB

Install `super` as described in the
[SuperDB installation guide](https://superdb.org/getting-started/install.html),
with Homebrew, a pre-built binary or `go install`.

>[!NOTE]
> The library uses recent SuperSQL features, which the releases up to
> v0.5.0 do not have: a release build refuses `geo.spq`.  The library on
> `main` needs the experimental engine described below; the Go build
> `e887166fd`, which ran the library up to the release 2.0.0, does not have
> its functions.  `get()`, used by the optional `lib/geo-build-rec.spq`,
> needs the Go build `e887166fd` or later.

>[!WARNING]
> Since 2026-12-25 the library on `main` needs an experimental SuperDB engine: the Rust engine of `superdb/super`
> at `4d8853bce` with the patches of the branch
> [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine) of our fork.  They add the
> functions `pack`, `unpack`, `range`, `map` with arguments, `map_at`, `reverse`, `pairs` and `reduce`, which
> the measures, the predicates, WKB input and output and the transformations use.  They are proposed to SuperDB
> ([superdb/super#7879](https://github.com/superdb/super/issues/7879)) and are not in an official release yet:
> on an official build, a query that calls one of those functions stops at compilation with a `no such function`
> error, and gives no wrong result.  The last library that runs on an official build is the release
> [2.0.0](https://github.com/gillesclement1/superdb-spatial-extension/commit/ece70fc).

## Building the Experimental Engine

The engine is built from source with Rust's `cargo`; it takes a few minutes the first time.

1. Install Rust (stable) with [rustup](https://rustup.rs), and Git.
2. Get the branch and build `super`:

   ```sh
   git clone --branch spatial-engine https://github.com/gillesclement1/super.git superdb-spatial-engine
   cd superdb-spatial-engine
   cargo build --release -p super
   ```

   The command is `target/release/super`.  Put it first in your `PATH`, or copy it to a directory of your `PATH`
   (`make install-superust` copies it as `superust`, next to an official `super`).
3. Check it, from the `lib/` directory of this repository: the query below needs the engine's functions and prints
   `84786180.`

   ```sh
   super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
   ```

**Updating.**  The branch follows SuperDB's `main` and is rebased when SuperDB moves, so update it with a reset rather
than a merge, then build again:

```sh
cd superdb-spatial-engine
git fetch origin
git reset --hard origin/spatial-engine
cargo build --release -p super
```

When a patch is accepted in SuperDB, it leaves the branch; when they all are, an official build of SuperDB will run
the library and this section will go away.  The [Benchmarks](../benchmarks.md) page names the exact commit it was
measured with.

**Running the tests.**  The repository's checks are described in its README: `sh validation/run-all.sh` runs every
check, and the runner in `doc/book-spatial/runner` runs every example of this book and compares its output.

## Threads

The experimental engine can run `values` and `where` on several threads; it also spreads the values a function
keeps in its memo, the pieces of a recursion and the encoding of BSUP output.  It is off by default: the environment
variable `SUPER_THREADS` turns it on and gives the number of threads (`0` for one per processor core, at most 16).
Even then, a query stays on one thread when its first 2 048 rows took less than 2 ms, so small queries pay nothing.
The results are the same as on one thread, and so is their order wherever one thread gives a defined order.  The
rows that come out of a `fork` or a join have no defined order, even on one thread: sort them when the order
matters.  `geo_knn`, `geo_knn_others` and `geo_dbscan` sort their own output.

## The Library

The library is a set of `.spq` files, kept in the `lib/` directory next to
this book's sources.  Copy them to any directory: a query includes them with
the `-I` option of `super`, by path.

The main files:

| File | Content | Needs (code) | Also used with |
|---|---|---|---|
| `geo-types.spq` | named types for the kinds of geometry (`Point`, …, `GeometryCollection`); `geo_typed` and `geo_untyped` between the GeoJSON form and the typed form | | |
| `geo.spq` | geodesy on the WGS 84 ellipsoid: distance, area, point on surface, bounding box, grid join | `geo-types.spq` | |
| `geo-rel.spq` | database tables of edges and bands; point in polygon (`geo_locate`), polygon relations (`geo_relate`) | | |
| `geo-area.spq` | oriented edges and crossings; area of intersections, length in a polygon | `geo.spq`, `geo-rel.spq` | |
| `geo-de9im.spq` | the DE-9IM matrix of polygon pairs, and the predicates derived from it | `geo-rel.spq` | `geo-area.spq`, whose `geo_prepare_area` fills the tables it reads |
| `geo-valid.spq` | validity of polygons, with the reason | `geo-rel.spq` | |
| `geo-simplify.spq` | Douglas-Peucker simplification of lines and polygon layers | `geo-rel.spq` | |
| `st.spq` | scalar functions with PostGIS names (`st_area`, `st_contains`, …) | `geo-types.spq`, `geo.spq`, `geo-rel.spq` | |
| `st-extra.spq` | more scalar functions with PostGIS names: projections (Québec systems and UTM zones, `st_transform`), WKT input, SVG, KML, GML, geohash, affine transformations, linear referencing, … | `geo.spq`, `st.spq` (and so `geo-rel.spq`) | |
| `geoarrow.spq` | GeoParquet (GeoArrow) input | `geo-types.spq` | |

The other files (overlay, buffer, neighbours, formats, hulls, …) are listed
with their needs in `lib/DEPENDS`, and each reference page names the files
it needs.

Include every file a file needs, directly or through another file; the
order of the `-I` options does not matter.  For the scalar functions of
`st.spq`, that is `-I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq`.  A missing file
shows as a "no such function" error when a function that needs it is
called.

> [!IMPORTANT]
> **Declare your own constants inside parentheses.**  `super` puts the files of `-I` and the query of `-c` end to
> end in one scope, and in SuperSQL a declared name comes before a field of the same name.  A constant declared at
> the top of a query (`const b = 1`) therefore also replaces the field `b` inside the library, and a function can
> give a wrong answer or fail.  In a scope of its own, between parentheses, a constant is seen by your query alone.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "( const b = st_makeenvelope(0, 0, 1, 1) values st_contains(b, st_point(0.5, 0.5)) )"
```
```mdtest-output
true
```

Without the parentheses, the same query gives `false`.

## Try It

In the directory of the library files, measure a box of 0.1 degree by
0.1 degree at latitude 46.8°:
```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
You should get its area in square metres:
```mdtest-output
84786180.
```
Then [find out where you are](where-are-you.md).
