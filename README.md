# SuperDB Spatial Extension

A spatial extension for [SuperDB](https://superdb.org), written entirely in SuperSQL.

> **Branch `package`: prototype 3.0.**  The extension as two SuperSQL packages, `spatial` and `postgis`, loaded
> with `import`.  It needs SuperDB with packages, from a pull request that is **not merged yet**
> ([superdb/super#7807](https://github.com/superdb/super/pull/7807)).  The stable version, 2.x, is on `main`, and
> its book is at [gillesclement1.github.io/superdb-spatial-extension](https://gillesclement1.github.io/superdb-spatial-extension/)
> (also [in French](https://gillesclement1.github.io/superdb-spatial-extension/fr/)).  The book of this branch is
> in `doc/book-spatial/` and `doc/book-spatial-fr/` (see [The book](#the-book-docbook-spatial) to build it).

The extension adds geometric operations comparable to part of PostGIS: geodesic areas and distances on the
WGS 84 ellipsoid, exact point in polygon, relations and DE-9IM matrices of polygon layers, areas of intersection,
validity, simplification, rasterization, polygon overlay (intersection, difference, union, symmetric difference), buffers,
and more than a hundred scalar functions named after their PostGIS counterparts (`spatial.area`, `spatial.contains`,
`spatial.distance`, …; with the `postgis` package, `postgis.st_area`, …).

It is a library of SuperSQL functions and operators (`.spq` files): no native function, no external geometry
library, nothing to compile. It runs on an experimental SuperDB engine: `superdb/super` at `4d8853bce` with the
patches of the branch [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine) (see below).
Geometries are GeoJSON values or their typed form (named types `spatial.Point`, …, `geo-types.spq`), longitude then
latitude in degrees (WGS 84).

> The extension is a working prototype. It is not part of SuperDB, and its names and signatures may still change.

![Architecture of the SuperDB spatial extension](docs/architecture/architecture.png)

## Thinking in SuperDB's data model

SuperDB is built on an [algebraic data model](https://superdb.org/adm.html), and the extension follows it
instead of bolting a geometry column type onto it:

- **A geometry is a value, not an opaque blob.** It is a GeoJSON geometry read as an ordinary SuperDB record,
  whose type SuperDB infers, checks and queries like any other. Kinds of geometry are named types, and layers of
  mixed kinds are fused without loss.
- **Work across whole layers is done by operators** on streams of rows, so SuperDB's vector engine handles every
  polygon in bulk. Scalar functions are kept for what a scalar does cheaply: one geometry, or a point against a
  geometry.
- **The spatial index is ordinary tables.** `spatial.prepare*` fills tables of a SuperDB database (grid cells, bands,
  boxes, edges) that operators join on equality keys, instead of an R-tree. It is the equivalent of
  `CREATE INDEX … USING GIST`, but nothing is maintained automatically: prepare again after each load.
- **Tests are exact.** Coordinates are rounded to a grid of 1e-7 degree (about 1 cm) in int64, and every
  orientation test runs on integers: a point that lies on a boundary is always reported on the boundary.
- **Measures are geodesic**, on the WGS 84 ellipsoid, as with PostGIS `geography`.
- **Failures are values**: an error value that carries its input, not a silent null.

## Install and use

### 3.0: the packages (prototype)

1. **SuperDB with packages (temporary prerequisite).**  Packages and imports are in pull request
   [superdb/super#7807](https://github.com/superdb/super/pull/7807), not merged yet.  Until they are released, build
   `super` from that pull request (Go, the version named in its `go.mod`):

   ```sh
   git clone https://github.com/superdb/super.git superdb-packages
   cd superdb-packages
   git fetch origin pull/7807/head:pr-7807
   git checkout pr-7807
   go build -o super ./cmd/super
   ```

   This build has `super get` and `import`, but its Go engine stops on the named geometry types and lacks the
   functions of the experimental Rust engine that the library needs: today it runs the package mechanics and a few
   functions only.  The whole library will run through `import` when SuperDB's Rust engine has imports.
2. **Install the packages** from GitHub, `spatial` first (`postgis` imports it); `@package` names this branch:

   ```sh
   super get github.com/gillesclement1/superdb-spatial-extension@package
   super get github.com/gillesclement1/superdb-spatial-extension/postgis@package
   ```

   From a clone of this branch: `super get ./` and `super get ./postgis` (or `-link` to follow your changes).
   Set `GITHUB_TOKEN` if GitHub refuses for its rate limit.
3. **Import them** in a query:

   ```sh
   super -s -c "import spatial values round(spatial.area(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
   # 84786180.
   super -s -c "import postgis import spatial values round(postgis.st_area(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
   # 84786180.
   ```

   Operators work on whole layers:

   ```sh
   super -s -c "import spatial values {pid:name, geometry} | spatial.areas | values {name:pid, km2:a / 1e6}" areas.json
   ```

Every 2.x name has a 3.0 name (`st_area` → `spatial.area`, `geo_knn` → `spatial.knn`, `geo_area` →
`spatial.areas`, …): the table is in the book, page "The Two Packages" (`doc/book-spatial/src/getting-started/packages.md`).

### Today: 2.x with `-I`, on the experimental engine

Until SuperDB's Rust engine has imports, the version that runs every query is 2.x, on `main`:

1. Build `super` from the branch [`spatial-engine`](https://github.com/gillesclement1/super/tree/spatial-engine)
   (`superdb/super` at `4d8853bce` with its patches, proposed in
   [superdb/super#7879](https://github.com/superdb/super/issues/7879)).  On an official build, a query that calls
   one of those functions stops with `no such function`; the last library that runs there is the release 2.0.0.
2. Clone the repository on `main`, or copy its `lib/` directory anywhere.
3. Include the library files a query needs with `super -I`, with the files they need (`lib/DEPENDS`), and call the
   2.x names:

```sh
cd lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
# 84786180.
```

Operators that relate layers (`spatial.locate`, `spatial.relate`, `spatial.de9im_staged`, `spatial.intersection_area`,
`spatial.validate`) read tables that `spatial.prepare*` loads into a SuperDB database; the book shows the steps for each.

## The library (`lib/`)

| File | Role | Needs |
|---|---|---|
| `geo-types.spq` | Named types for the kinds of geometry (`Point`, …, `GeometryCollection`, as proposed by the SuperDB team); `spatial.typed`, `spatial.untyped` and their Feature and FeatureCollection forms. Every function takes either form since 2.0 (`docs/plan-types.md`) | |
| `geo.spq` | WGS 84 geodesy: distance (Vincenty), area (Karney), bounding box, point on surface, grid cells | `geo-types.spq` |
| `geo-rel.spq` | Preparation of layers in a database (edges, bands, boxes); exact point in polygon (`spatial.locate`); contacts and relations of polygon pairs (`spatial.relate`) | |
| `geo-area.spq` | Oriented edges and crossings; area of intersections, length of lines inside polygons | `geo-rel.spq`, `geo.spq` |
| `geo-de9im.spq` | DE-9IM matrix of polygon pairs and the predicates derived from it; staged version `spatial.de9im_staged` (less memory) | `geo-rel.spq` |
| `geo-valid.spq` | OGC validity (`ST_IsValid`, with the reason), simplicity | `geo-rel.spq` |
| `geo-simplify.spq` | Douglas-Peucker by rounds; polygon layers whose shared boundaries are simplified once, with local repair | `geo-rel.spq`, `geo-types.spq` |
| `geo-build.spq` | Polygons from oriented segments: rings by pointer doubling, holes given to their shell | `geo-rel.spq`, `geo-types.spq`, `geo.spq` |
| `geo-build-rec.spq` | The ring construction of `geo-build.spq` as one recursive query with `get()` (`GEO_RECURSIVE=1`): walks in chunks of 2 000 steps under SuperDB's recursion limit; degenerate groups fall back to the rounds | |
| `geo-overlay.spq` | Overlay: snap rounding (hot pixels), classification by sides; built intersection, difference, union and symmetric difference (`scripts/geo-overlay.sh`) | `geo-build.spq`, `geo-rel.spq` |
| `geo-buffer.spq` | Buffers: curves offset by d, kept where their winding number is positive (`scripts/geo-buffer.sh`); the union of the capsules as the reference | `geo-rel.spq`, `geo-types.spq`, `st-extra.spq` (and the overlay) |
| `geo-hull.spq` | Hulls and enclosing shapes: `spatial.convexhull`, `spatial.minimumboundingradius`, `spatial.minimumboundingcircle`, `spatial.orientedenvelope`, `spatial.maximum_inscribed_circle` | `geo-rel.spq`, `geo-types.spq`, `st-extra.spq`, `st.spq` |
| `geo-concave.spq` | Concave hulls (`ST_ConcaveHull`, GEOS's algorithm): Delaunay triangles of each feature eroded from the border (`scripts/geo-concavehull.sh`) | `geo-hull.spq`, `st-extra.spq` (and geo-build) |
| `geo-compare.spq` | Comparing two geometries: `spatial.hausdorffdistance`, `spatial.maxdistance`, discrete Fréchet distance (`geo-frechet.sh`), `spatial.longestline` (planar, as PostGIS on geometry); same values as GEOS | `geo-types.spq`, `st-extra.spq`, `st.spq` |
| `geo-cluster.spq` | Connected components (`spatial.components`), clusters of intersecting polygons (`spatial.cluster_intersecting`), k-means (`geo-kmeans.sh`); same clusters as GEOS and a reference Lloyd | `geo-knn.spq`, `geo-rel.spq` |
| `geo-lines.spq` | Lines: `spatial.linelocatepoint`, `spatial.segmentize` (geodesic), `spatial.node`, `spatial.split_geom`, `spatial.linemerge` (same pieces and chains as GEOS), `geo-subdivide.sh` (ST_Subdivide) | `geo-types.spq`, `geo.spq`, `st-extra.spq`, `st.spq` |
| `geo-formats.spq` | WKB and EWKB in and out (`spatial.asbinary`, `spatial.geomfromwkb`…, the same bytes as SpatiaLite), encoded polylines, vector tiles (`spatial.asmvtgeom`, `spatial.asmvt`), FlatGeobuf files in and out (`spatial.asflatgeobuf`, `spatial.fromflatgeobuf`); read back by GDAL | `geo-types.spq`, `st-extra.spq`, `st.spq` |
| `geo-geocode.spq` | Geocoding of Québec civic addresses against a local copy of the Référentiel québécois des adresses (MRNF, CC BY 4.0): normalization, matching, interpolation; with `scripts/geo-geocode.sh` | |
| `geo-repair.spq` | Repair of polygons (`ST_MakeValid`): the rings as they are, for the overlay's even-odd rule (`scripts/geo-makevalid.sh`) | `geo-rel.spq`, `geo-types.spq`, `st-extra.spq` (and the overlay) |
| `geo-scan.spq` | Rasterization by scanlines (`spatial.scan`) on square or hexagonal grids | `geo.spq` |
| `geo-hex.spq` | Hexagon tessellation in Québec Lambert (`spatial.hex_bin`, `spatial.hex_cell`, `spatial.hex_center`, `spatial.hex_polygon`) | `geo-types.spq`, `st-extra.spq` |
| `geo-knn.spq` | Nearest neighbours (`spatial.prepare_knn`, `spatial.knn`, `spatial.knn_others`) and clusters of density (`spatial.dbscan`, `spatial.cluster_within`) | `geo.spq` |
| `geo-voronoi.spq` | Voronoi tessellation and Delaunay triangles (`spatial.voronoi`, `spatial.delaunay`) | `geo-knn.spq`, `geo-types.spq`, `geo.spq`, `st-extra.spq` |
| `st.spq` | 53 `st_*` scalar functions with PostGIS names (lower case), measures in metres as with `geography` | `geo-rel.spq`, `geo-types.spq`, `geo.spq` |
| `st-extra.spq` | 33 more `st_*` functions: `spatial.transform` (WGS 84, NAD83, Web Mercator, Québec Lambert, MTM zones 3–10, UTM zones), WKT/EWKT input, EWKT/SVG/KML/GML output, geohash, collections and extent, sphere distance and closest point, linear referencing, affine transformations, snapping to a grid, clipping by a box | `geo-types.spq`, `geo.spq`, `st.spq` |
| `geoarrow.spq` | Reading GeoArrow geometries (GeoParquet, for example as written by GDAL) | `geo-types.spq` |
| `geo-stats.spq` | Spatial statistics on weights kept in a table: contiguity, k-nearest and distance weights, spatial lag, Moran's I and LISA, Getis-Ord Gi and Gi*, empirical Bayes rates; the normal distribution (p-values); the same numbers as R's spdep | `geo-knn.spq`, `geo-types.spq`, `geo.spq` |
| `geo-points.spq` | Point patterns: centre, standard distance and ellipse (aspace), quartic kernel density and bandwidths (spatstat), Clark-Evans; `spatial.geometricmedian`, `spatial.square_grid` (ST_SquareGrid), `spatial.generatepoints` with a seed | `geo-knn.spq`, `geo-stats.spq`, `geo-types.spq`, `geo.spq`, `st-extra.spq`, `st.spq` |

## Multi-step operations (`scripts/`)

Building polygon rings and overlaying two layers cannot be done by one SuperSQL query yet. Each of these
operations is a sequence of queries over whole layers, run by a small POSIX shell driver on a throwaway SuperDB
database: each step reads the tables the previous ones loaded, and the driver repeats a step until nothing
changes.
`scripts/geo-lib.sh`, read by every driver, holds what they share: the binary (`$SUPER`) and library (`$GEO_LIB`),
the work directory (`$GEO_WORK`, else a temporary one), the `-I` options of a file and of the files it needs
(`lib/DEPENDS`), and the step repeated until no row is left to do.

| Driver | Operation |
|---|---|
| `scripts/geo-build.sh [-dissolve] SEGMENTS OUTPUT`, `scripts/geo-build.sh -polygons POLYGONS OUTPUT` | polygons from oriented segments (`ST_BuildArea`, `ST_Polygonize`) |
| `scripts/geo-overlay.sh intersection\|difference\|difference-by-fid\|even-odd\|union\|symdifference A B OUTPUT` | polygon overlay of layers A and B (`ST_Intersection`, `ST_Difference`, `ST_Union`, `ST_SymDifference`); `B` may be `-` |
| `scripts/geo-buffer.sh D [Q] INPUT OUTPUT` | buffer of every feature by D metres (`ST_Buffer`, Q segments a quarter circle); D < 0 shrinks polygons |
| `scripts/geo-concavehull.sh R INPUT OUTPUT` | concave hull of every feature (`ST_ConcaveHull(geom, R)`, without holes); calls geo-build.sh |
| `scripts/geo-makevalid.sh INPUT OUTPUT` | repair of invalid polygons (`ST_MakeValid`, polygons only); calls geo-overlay.sh |

The drivers take `super` from the `PATH` (or `$SUPER`) and the library from `../lib` next to the script (or
`$GEO_LIB`). `GEO_WORK=DIR` keeps the work files; `GEO_TIMES=1` (overlay) prints the time of each step.
Output is BSUP, with geometries as MultiPolygons in degrees, on the 1e-7 degree grid, in the form of the input:
GeoJSON in, GeoJSON out (the rows of 1.x, byte for byte in JSON; in BSUP, `geo-subdivide.sh` keeps float64
coordinates), typed in, typed out, never a mix (a layer with any GeoJSON
geometry gives GeoJSON).  `a.json` and `b.json` below are GeoJSON, so `-j` prints GeoJSON geometries.

```sh
sh scripts/geo-overlay.sh intersection a.json b.json i.bsup
super -j -c "values {a, b, geometry}" i.bsup
```

## The book (`doc/book-spatial/`)

The user documentation, an [mdBook](https://rust-lang.github.io/mdBook/) with the structure of the
SuperDB book (online: [gillesclement1.github.io/superdb-spatial-extension](https://gillesclement1.github.io/superdb-spatial-extension/)): the extension in the algebraic data model, differences with PostGIS, spatial joins, getting
started, and a page for every operator, function and multi-step operation. `src/lib/` and `src/scripts/` are
copies of `lib/` and `scripts/` (the examples run there); keep them identical.

Build it:

```sh
cd doc/book-spatial
mdbook build      # or: mdbook serve, then http://localhost:3000
```

The French version, `doc/book-spatial-fr/` (online under [`/fr/`](https://gillesclement1.github.io/superdb-spatial-extension/fr/)),
has the same pages under the same file names, so a link in the top bar of each page leads to its twin in the other
language. Its maps, `lib/` and `scripts/` are those of the English book, copied before each build; its lexicon is
`src/glossaire.md`. `partage.sh` then translates the text of the copied figures with `outils/svg_fr.py`, from the
table `outils/svg_fr.tsv`, and stops on any English text the table lacks: when a figure is regenerated, add its new
texts there. When an English page changes, translate the change, then run the checks of
`doc/book-spatial-fr/outils/livre_fr.py` (anchors, links, twins). The English book is the technical reference; the
French book is a faithful adaptation in natural French, equivalent in meaning but not sentence for sentence. Language
fixes (grammar, register, literal turns) change the French only; clarity, teaching order, technical ambiguities,
titles, structure and code examples change both books, which keep the same pages, anchors, examples and lexicon:

```sh
sh doc/book-spatial-fr/partage.sh
mdbook build doc/book-spatial-fr
```

Every example (`mdtest-command` blocks) is run and its output compared by the runner in `runner/`, which uses
SuperDB's `mdtest` package and the `super` found first in the `PATH`.  The examples of this branch `import spatial`:
put first in the `PATH` a `super` that has imports and the functions of the experimental engine.  Until one exists,
they were checked on the experimental Rust engine through a wrapper named `super` that turns `import spatial` into
`-I` of the scripts of `package.sup`, drops the prefix `spatial.` from the query, and names the library's types
`spatial.Point`, … in the output, as a package does:

```sh
cd doc/book-spatial/runner
MDDIR=$PWD/../src go test -count=1 ./...
```

## Validation (`validation/`)

`sh validation/run-all.sh` runs every check in about three minutes: `lib/DEPENDS` matches the code, the copies in the
book match `lib/` and `scripts/`, every example of the book, then the checks below.

`validate.sh` checks `scripts/geo-overlay.sh` against GEOS (SpatiaLite, through GDAL): for each operation, the
total geodesic area, the validity of the result, the area of the symmetric difference with GEOS's result, and
the largest gap of a single result. It needs GDAL with SpatiaLite (`ogr2ogr`, `ogrinfo`) and `/usr/bin/time -l`
(macOS or BSD). Two small sample layers are included:

```sh
sh validation/overlay/validate.sh validation/overlay/sample/a.json validation/overlay/sample/b.json /tmp/overlay-check
```

`validation/knn/validate.sh` checks `spatial.knn`, `spatial.knn_others`, `spatial.dbscan` and `spatial.cluster_within` against
all the pairs (3,000 points; about 40 s).

`validation/buffer/validate.sh` checks `scripts/geo-buffer.sh` against the union of the capsules
(`GEO_BUFFER=capsules`, exact by construction) and against GEOS's `ST_Buffer`; `formes.py` makes random test shapes
(holes that a buffer fills, narrow parts that a negative buffer removes, dense wavy outlines):

```sh
sh validation/buffer/validate.sh validation/buffer/sample.jsonl /tmp/buffer-check 50
```

`validation/geostat/validate.sh` checks the spatial statistics (`geo-stats.spq`, `geo-points.spq`) against R
(spdep 1.4-3, spatstat 3.6, aspace 4.1-2) on test data: the same neighbours, and every statistic within a relative
1e-9 (in practice 1e-12 or better), plus edge cases.  R is not needed to run it: R's values are in
`validation/geostat/expected-r.jsonl`, written by `validation/geostat/reference.R`.  `validate2.sh` does the same
for the second lot (permutations, point patterns, IDW, variograms, GWR, emerging hot spots), and `validate3.sh` for
the third: kriging and leave-one-out cross-validation against gstat (2.1-7), the relative risk and its bandwidth
against spatstat (3.6), the thin plate spline against fields (18.0), on the test points, on sp's meuse and on three
patterns of spatstat (`validation/geostat/make-data3.R` writes them, `reference3.R` and `reference3-tps.R` R's
values).

`validation/concave/validate.sh` checks `scripts/geo-concavehull.sh` against GEOS's concave hull (`geosop
concaveHull`); `clouds.py` makes 30 random point sets (uniform, clustered, an L, rings, C shapes, grids). With R = 0.1
and 0.2, all 30 hulls are equal to GEOS's:

```sh
python3 validation/concave/clouds.py 7 > /tmp/clouds.jsonl
sh validation/concave/validate.sh /tmp/clouds.jsonl /tmp/concave-check 0.2
```

## Architecture diagram

`docs/architecture/architecture.html` is the source of `architecture.png`; render it again after a change with
`node docs/architecture/render.mjs` (needs `playwright-core` and Chrome).

## Licence

© Gilles Clément, Conseil Stratégique, Inc. BSD 3-Clause, see [LICENSE](LICENSE). This extension is an independent project; it is not part of SuperDB, which
has its own licence (SuperDB Source Available License).  The BSD licence does not cover the folders of `data/`: each one carries its own licence (CC BY 4.0, ODbL 1.0 or the end-use licence of ECCC) in its
`NOTICE` file.
