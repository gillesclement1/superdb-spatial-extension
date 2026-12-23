# Introduction

The SuperDB spatial extension lets [SuperSQL](https://superdb.org/super-sql/intro.html)
answer spatial questions: which region holds each point, which polygons of two
layers meet and how, how much of a municipality lies in a flood zone, how far a
school is from the nearest park.  It measures areas and distances on the WGS 84
ellipsoid, locates points in polygons, relates polygon layers (the DE-9IM
matrix), computes areas of intersection, checks validity and simplifies
boundaries.  More than a hundred scalar functions carry the names of their
[PostGIS](https://postgis.net/docs/reference.html) counterparts (`st_area`,
`st_contains`, `st_distance`, …).

This book documents the extension only.  For SuperDB itself, the `super`
command, SuperSQL and its data formats, see the
[SuperDB documentation](https://superdb.org/).

## How It Differs

A spatial database usually adds a geometry column type, a library of native
functions for it and a special index.  The extension adds none of these.  Three
principles replace them, and the rest of the book follows them:
* **Geometry as data.**  A geometry is a GeoJSON value read as an ordinary
  SuperDB record.  Its type can be written down, checked and queried like any
  other (see [Spatial Data in the Algebraic Data Model](adm.md)).
* **Spatial processing as queries.**  Preparing a layer, joining two layers and
  building new polygons are SuperSQL pipelines.  Work across whole layers is
  done by operators on streams of rows, so the vector engine handles every
  polygon in bulk; scalar functions are kept for one geometry at a time.
* **Spatial indexes as tables.**  A prepared layer is a set of ordinary tables
  of integer keys, and the spatial predicates are joins on equal keys (see
  [Joining on a Spatial Predicate](joins.md)).

One property follows from computing on integers: **tests are exact on a grid.**
Coordinates are rounded to a grid of 1e-7 degree (about 1 cm) and every
orientation test runs on integers.  On that grid, a point that lies on a
boundary is always reported on the boundary.  Two positions closer than the
grid step can become one.

## How It Works

The extension is a library of SuperSQL
[functions](https://superdb.org/super-sql/declarations/functions.html) and
[operators](https://superdb.org/super-sql/declarations/operators.html),
written entirely in SuperSQL, that a query includes with `super -I`.  It needs
no native code, no external geometry library and nothing to compile; it does
need a recent SuperDB build (see [Installation](getting-started/install.md)).
The area of a square of 0.1 degree, in square metres:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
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
* **typed outputs for the constructors.**  Since version 2.0 the kinds of
  geometry have named types and every function takes either form (see
  [Migrating to 2.0](migration-2.0.md)); the constructors and readers
  (`st_point`, `st_geomfromtext`, …) still return the GeoJSON form;
* **a playground** that runs the examples in a browser, which would need a
  WebAssembly build of SuperDB that includes the library;
* **more projections** in `st_transform`, added progressively in order of priority; to ask for one, open an issue
  on the repository (see [Supported Projections](super-sql/functions/st_transform.md#supported-projections));
* **a short-circuit `and` in SuperDB**, proposed to the SuperDB team, which
  would make the simplest form of a filtered join as cheap as the
  conditional form (see [Joining on a Spatial Predicate](joins.md#which-form-to-use)).
