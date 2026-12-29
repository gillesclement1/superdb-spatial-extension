# Installation

>[!WARNING]
> **Prototype 3.0.**  This book describes the extension as two SuperSQL packages, `spatial` and `postgis`, that a
> query loads with `import`.  Packages and imports come from a pull request to SuperDB,
> [superdb/super#7807](https://github.com/superdb/super/pull/7807), which is **not merged yet**: until it is, you
> build SuperDB from that pull request.  Names and steps may still change.  The stable version, 2.x, loads its
> files with `-I` and has [its own book](https://gillesclement1.github.io/superdb-spatial-extension/).

The extension needs two things: a SuperDB `super` command that knows packages, and the packages themselves.

## SuperDB with Packages (Temporary)

Packages and imports are in pull request [#7807](https://github.com/superdb/super/pull/7807), in the Go engine of
SuperDB.  Until it is merged and released, build `super` from it; you need [Go](https://go.dev/dl/) (the version
named in its `go.mod`) and Git:

```sh
git clone https://github.com/superdb/super.git superdb-packages
cd superdb-packages
git fetch origin pull/7807/head:pr-7807
git checkout pr-7807
go build -o super ./cmd/super
```

Put `./super` first in your `PATH`.  `super get -h` tells you that you have the right build.

>[!IMPORTANT]
> This step is temporary, and the build is not yet enough for the whole extension:
> - The library also relies on functions of an experimental Rust engine (`reduce`, `pairs`, `map` with arguments,
>   see [The current way](#the-current-way-2x-with--i) below), and the Go engine of the pull request stops on the
>   named geometry types.  On that build, `super get`, `import` and the functions that need neither (such as
>   `spatial.norm_cdf` or the constants) work; most geometry functions do not yet.
> - SuperDB's `main` branch has since moved to the Rust engine, which does not have imports yet.  When it does,
>   the packages will run there with no change to your queries, and this section will go away.

## Installing the Packages

`super get` installs a package from a directory of a GitHub repository at a branch, tag or commit.  The `spatial`
package is at the root of the repository, the `postgis` package in its `postgis/` directory; `@package` names the
branch of the prototype:

```sh
super get github.com/gillesclement1/superdb-spatial-extension@package
super get github.com/gillesclement1/superdb-spatial-extension/postgis@package
```
```
spatial@3.0.0 installed from github.com/gillesclement1/superdb-spatial-extension@package
postgis@3.0.0 installed from github.com/gillesclement1/superdb-spatial-extension/postgis@package
```

Install `spatial` first: `postgis` imports it, and `super get` checks that the packages a package imports are
installed.  `super pkg list` lists the installed packages; `super pkg rm` removes one.

Notes:
- `super get` reads GitHub through its REST API, without `git`.  It copies the whole directory, about 19 MB for
  `spatial` (the book and the test data come along).  If GitHub refuses for its rate limit, set `GITHUB_TOKEN` to a
  token of yours.
- From a clone of the repository on the `package` branch, install the local directories instead (`super get ./`,
  then `super get ./postgis`), or link them with `-link` so that a change takes effect without reinstalling.
- Packages go to `~/.super/packages`, or to `$SUPER_HOME/packages`.

## Using Them

A query imports the package, then names its members with the prefix `spatial.`:

```mdtest-command
super -s -c "import spatial values round(spatial.area(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```

That is the area, in square metres, of a box of 0.1 degree by 0.1 degree at latitude 46.8°.  Operators work on
whole layers the same way:

```sh
super -s -c "import spatial values {pid:name, geometry} | spatial.areas | values {name:pid, km2:a / 1e6}" areas.json
```

The `postgis` package keeps the PostGIS names (`st_area`, `st_contains`, …) on top of `spatial`.  Import `spatial`
too when the query names a type or a function that has no `st_*` name:

```mdtest-command
super -s -c "import postgis import spatial values round(postgis.st_area(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```

An alias shortens the prefix (`import spatial as s` then `s.area(…)`); a path imports a package without installing
it (`import "./superdb-spatial-extension"`).  [The Two Packages](packages.md) lists the members and the new name of
every 2.x name.

A package has a scope of its own: your declarations do not reach the declarations of the package.  The rule of 2.x
for `-I`, "declare your own constants inside parentheses", is therefore not needed with `import`:

```sh
super -s -c "import spatial const b = spatial.makeenvelope(0, 0, 1, 1) values spatial.contains(b, spatial.point(0.5, 0.5))"
# true
```

Then [find out where you are](where-are-you.md).

## The Current Way: 2.x with `-I`

Until SuperDB's Rust engine has imports, the extension that runs every query of this book is the 2.x version, on the
`main` branch of the repository, with the experimental engine below.  Its files are included with the `-I` option
of `super`, and its names have prefixes instead of a package (`st_area`, `geo_knn`, …; see the
[correspondence of names](packages.md#from-2x-names-to-30-names)).  Its book, at the usual address, describes it:
[Installation (2.x)](https://gillesclement1.github.io/superdb-spatial-extension/getting-started/install.html).

### Building the Experimental Engine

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

The patches of the branch (`pack`, `unpack`, `range`, `map` with arguments, `map_at`, `reverse`, `pairs` and
`reduce`) are proposed to SuperDB ([superdb/super#7879](https://github.com/superdb/super/issues/7879)).  On an
official build, a query that calls one of those functions stops at compilation with a `no such function` error, and
gives no wrong result.

**Updating.**  The branch follows SuperDB's `main` and is rebased when SuperDB moves, so update it with a reset rather
than a merge, then build again:

```sh
cd superdb-spatial-engine
git fetch origin
git reset --hard origin/spatial-engine
cargo build --release -p super
```

### Threads

The experimental engine can run `values` and `where` on several threads; it also spreads the values a function
keeps in its memo, the pieces of a recursion and the encoding of BSUP output.  It is off by default: the environment
variable `SUPER_THREADS` turns it on and gives the number of threads (`0` for one per processor core, at most 16).
Even then, a query stays on one thread when its first 2 048 rows took less than 2 ms, so small queries pay nothing.
The results are the same as on one thread, and so is their order wherever one thread gives a defined order.  The
rows that come out of a `fork` or a join have no defined order, even on one thread: sort them when the order
matters.  `spatial.knn`, `spatial.knn_others` and `spatial.dbscan` sort their own output.

## The Library

The packages are made of the `.spq` files of the `lib/` directory, next to this book's sources.  The manifest
`package.sup`, at the root of the repository, lists them: with `import spatial`, they form one scope, and you no
longer choose files.  Each reference page still names the file that defines a function, under "Library:".

The main files:

| File | Content | Needs (code) | Also used with |
|---|---|---|---|
| `geo-types.spq` | named types for the kinds of geometry (`spatial.Point`, …, `spatial.GeometryCollection`); `spatial.typed` and `spatial.untyped` between the GeoJSON form and the typed form | | |
| `geo.spq` | geodesy on the WGS 84 ellipsoid: distance, area, point on surface, bounding box, grid join | `geo-types.spq` | |
| `geo-rel.spq` | database tables of edges and bands; point in polygon (`spatial.locate`), polygon relations (`spatial.relate`) | | |
| `geo-area.spq` | oriented edges and crossings; area of intersections, length in a polygon | `geo.spq`, `geo-rel.spq` | |
| `geo-de9im.spq` | the DE-9IM matrix of polygon pairs, and the predicates derived from it | `geo-rel.spq` | `geo-area.spq`, whose `spatial.prepare_area` fills the tables it reads |
| `geo-valid.spq` | validity of polygons, with the reason | `geo-rel.spq` | |
| `geo-simplify.spq` | Douglas-Peucker simplification of lines and polygon layers | `geo-rel.spq` | |
| `st.spq` | scalar functions named after PostGIS (`spatial.area`, `spatial.contains`, …) | `geo-types.spq`, `geo.spq`, `geo-rel.spq` | |
| `st-extra.spq` | more scalar functions named after PostGIS: projections (Québec systems and UTM zones, `spatial.transform`), WKT input, SVG, KML, GML, geohash, affine transformations, linear referencing, … | `geo.spq`, `st.spq` (and so `geo-rel.spq`) | |
| `geoarrow.spq` | GeoParquet (GeoArrow) input | `geo-types.spq` | |

The other files (overlay, buffer, neighbours, formats, hulls, …) are listed with their needs in `lib/DEPENDS`.

**How the examples of this book are checked.**  Every example runs and its output is compared, on the experimental
Rust engine, through a small emulator of `import` that includes the files of the manifest with `-I`: the same single
scope as a package.  The names of types are the one difference it cannot reproduce, so it writes them as a package
does (`spatial.Point`).  The real test will come when the Rust engine has imports.
