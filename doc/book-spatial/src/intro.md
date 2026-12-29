# SuperDB Spatial Extension {#introduction}

*Concepts, processing and analysis of geospatial data with SuperSQL*

The SuperDB spatial extension adds the processing and analysis of geospatial
data to [SuperSQL](https://superdb.org/super-sql/intro.html).  It lets
developers work with locations, shapes, distances and geographic relationships
using the same data model and query language they already use for other data.
For example, you can:
* find which municipality contains a geocoded address;
* list the buildings that lie within a flood zone;
* compute the distance from a school to a park;
* relate geographic datasets that come from different sources.

This book introduces the geospatial ideas behind these operations and shows how
to express them in SuperSQL.  No prior experience with geographic information
systems (GIS), or with PostGIS, is required.

This book documents the extension only.  For SuperDB itself, the `super`
command, SuperSQL and its data formats, see the
[SuperDB documentation](https://superdb.org/).

## How to Read This Book

Five ways in, depending on what you need; each is a short reading list, in
order.  Wherever you start, [Find by Task](find-by-task.md) goes from a
question to the entry that answers it.

| Path | For | Read, in order |
|---|---|---|
| **A first query** | trying the extension in ten minutes | [Installation](getting-started/install.md), [Where Are You?](getting-started/where-are-you.md), [TL;DR](getting-started/tldr.md) |
| **Spatial concepts** | developers new to spatial data | [Geospatial for SuperDB Developers](geospatial/intro.md), its ten pages from coordinates to the [case study](geospatial/case-study.md), then [Spatial Data in the Algebraic Data Model](adm.md) |
| **Spatial data processing** | reading, checking, joining and building layers | [Queries](super-sql/queries.md) (on files or on a database), [Prepare and Build](super-sql/preparer/intro.md) with its [multi-step operations](super-sql/multi-step/intro.md), [Joining on a Spatial Predicate](joins.md), then [Query](super-sql/interroger/intro.md) |
| **Spatial analytics** | readers who know the statistical methods | [Spatial Statistics](super-sql/statistiques/intro.md), [Spatial Weights](super-sql/statistiques/weights.md), then the family of the question; each page names its R equivalent |
| **Reference** | looking up a function or a term | the [Function Reference](super-sql/functions/intro.md), the [operators](super-sql/operators/intro.md), the [Glossary](glossary.md), and, if you know PostGIS, [Differences with PostGIS](postgis.md) |

New to both spatial data and spatial statistics?  Read **Spatial concepts** first, up to
[Understanding Distances, Areas and Units](geospatial/units.md), then **Spatial analytics**.

## How It Differs

A spatial database usually stores a shape in a special column type,
`geometry`, with its own functions and its own kind of index.
[PostGIS](https://postgis.net/), the spatial extension of PostgreSQL, is the
best-known example.  The special type exists for good reasons: the database
can check a shape when it is stored, compute on it with fast native code (the
GEOS library), and keep a tree of boxes beside the table so that a query on
a region reads only the rows near it.

The SuperDB extension adds no such column type to the engine, no native
function and no special index.  It works with three ideas instead, which the
rest of the book follows:
* **Geometry as data.**  A geometry is an ordinary SuperDB value: a GeoJSON
  record, or the same coordinates in a value of a named type (`Polygon`,
  `Point`…) that the library declares in SuperSQL.  Its type can be written
  down, checked and queried like any other (see
  [Spatial Data in the Algebraic Data Model](adm.md)).
* **Spatial processing as queries.**  Preparing a layer, joining two layers and
  building new polygons are SuperSQL pipelines.  Work across whole layers is
  done by operators on streams of rows, so the vector engine handles every
  polygon in bulk; scalar functions are kept for one geometry at a time.
* **Spatial indexes as tables.**  A prepared layer is a set of ordinary tables
  of integer keys, and the spatial tests between layers are joins on equal
  keys (see [Joining on a Spatial Predicate](joins.md)).

**What it means in practice.**  A layer is an ordinary file or table that any
query can read, filter, join and write, with its geometry beside its other
fields, and nothing to keep in step with it.  The work is visible: the
filter by boxes, the preparation of a layer and the join on keys are written
in the query rather than chosen by a planner.  In return, a shape is not
checked when it is stored (check a layer once, with
[spatial.validate](super-sql/operators/geo_validate.md)), and some operations
that are one function call in PostGIS take several queries here (the
[multi-step operations](super-sql/multi-step/intro.md)).

More than a hundred scalar functions carry the names of their
[PostGIS counterparts](https://postgis.net/docs/reference.html) (`spatial.area`,
`spatial.contains`, `spatial.distance`, …).  The name says what a function computes; it
does not promise every behaviour of PostGIS.  For instance `spatial.contains` and
`spatial.intersects` test a point against a point or a polygon, and two polygons go
to the operators made for whole layers (see
[Where Are You?](getting-started/where-are-you.md#which-pairs-the-predicates-take)).

## How It Works

The extension is a library of SuperSQL
[functions](https://superdb.org/super-sql/declarations/functions.html) and
[operators](https://superdb.org/super-sql/declarations/operators.html),
written entirely in SuperSQL, that a query loads with `import spatial` (version 3.0, a
prototype; 2.x includes its files with `super -I`).  The
library itself needs no native code, no external geometry library and nothing
to compile.  The engine it runs on, for now, is an experimental build of
SuperDB with functions that are not in an official release yet: on an official
release, a query stops with a `no such function` error (see
[Installation](getting-started/install.md)).

> [!NOTE]
> **Five kinds of building blocks.**  The book uses these five terms throughout.  To choose among them:
>
> | If you want to… | Use | For instance |
> |---|---|---|
> | compute on one geometry, or one pair, in any expression | a **scalar function** (`fn`, mostly `st_*`): one value in, one value out | `spatial.area(geometry)` |
> | apply a step to every row of a whole layer, in a pipe | a **stream operator** (`op`, `geo_*`): rows in, rows out | `spatial.point_on_surface` |
> | relate two whole layers: which polygon holds each point, which polygons touch | **prepared datasets**: tables of a SuperDB database that a `spatial.prepare*` operator writes from a layer (its boxes with keys on a grid, its edges cut into bands), read by the operators that relate layers; they play the part of a spatial index | `spatial.prepare`, then `spatial.locate 'regions'` |
> | get a result that no single query computes: polygon overlay, buffers, building polygons, repair | a **multi-step operation**: several queries in turn, each reading the tables the previous one loaded | the steps of `geo_overlay` |
> | run a multi-step operation, or a longer task (geocoding, k-means), with one command | a **driver script**, a shell script under `scripts/` | `sh scripts/geo-overlay.sh intersection A B OUTPUT` |

The area of a square of 0.1 degree, in square metres:

```mdtest-command dir=lib
super -s -c "import spatial values round(spatial.area(spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
```mdtest-output
84786180.
```

To try it, start with [Getting Started](getting-started/intro.md).  How it
compares with PostGIS, function by function, is in
[Differences with PostGIS](postgis.md).

>[!NOTE]
> The extension is a working prototype.  It is not part of SuperDB, and its
> names and signatures may still change.

## Future Directions

These are possible directions, not commitments; none of them is available
today:
* **a playground** that runs the examples in a browser, which would need a
  WebAssembly build of SuperDB that includes the library;
* **more projections** in `spatial.transform`, added progressively in order of priority; to ask for one, open an issue
  on the repository (see [Supported Projections](super-sql/functions/st_transform.md#supported-projections));
* **a short-circuit `and` in SuperDB**, proposed to the SuperDB team, which
  would make the simplest form of a filtered join as cheap as the
  conditional form (see [Joining on a Spatial Predicate](joins.md#which-form-to-use)).
