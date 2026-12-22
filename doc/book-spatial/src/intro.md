# Introduction

The SuperDB spatial extension adds geometry to
[SuperSQL](https://superdb.org/super-sql/intro.html): areas and distances on
the WGS 84 ellipsoid, point in polygon, relations between polygon layers
(the DE-9IM matrix), areas of intersection, validity, simplification, and
more than a hundred scalar functions named after their
[PostGIS](https://postgis.net/docs/reference.html) counterparts
(`st_area`, `st_contains`, `st_distance`, …).

It is written entirely in SuperSQL, as a library of
[functions](https://superdb.org/super-sql/declarations/functions.html) and
[operators](https://superdb.org/super-sql/declarations/operators.html)
that a query includes with `super -I`.  It needs no native code, no
external geometry library and nothing to compile; it does need a recent
SuperDB build (see [Installation](getting-started/install.md)).

This book documents the extension only.  For SuperDB itself, the `super`
command, SuperSQL and its data formats, see the
[SuperDB documentation](https://superdb.org/).

Three ideas run through the extension:
* **a geometry is a value, not a special column type.**  It is a GeoJSON
  geometry read as an ordinary SuperDB record, whose type can be written
  down, checked and queried like any other
  (see [Spatial Data in the Algebraic Data Model](adm.md));
* **work across whole layers is done by operators on streams of rows**,
  with joins on grid keys, so the vector engine handles every polygon in
  bulk.  Scalar functions are kept for what a scalar does cheaply: one
  geometry, or a point against a geometry;
* **tests are exact on a grid.**  Coordinates are rounded to a grid of
  1e-7 degree (about 1 cm) and every orientation test runs on integers: on
  that grid, a point that lies on a boundary is always reported on the
  boundary.  Two positions closer than the grid step can become one.

How it compares with PostGIS, function by function, is in
[Differences with PostGIS](postgis.md).  To try it, start with
[Getting Started](getting-started/intro.md).

>[!NOTE]
> The extension is a working prototype.  It is not part of SuperDB, and its
> names and signatures may still change.

## Future Directions

These are possible directions, not commitments; none of them is available
today:
* **named types for the kinds of geometry.**  The extension reads the kind
  of a geometry from its `type` field.  A sum of named types, one per kind,
  would put the kind in the value's type (see
  [The Tag and the Type](adm.md#the-tag-and-the-type));
* **a playground** that runs the examples in a browser, which would need a
  WebAssembly build of SuperDB that includes the library;
* **a short-circuit `and` in SuperDB**, proposed to the SuperDB team, which
  would make the simplest form of a filtered join as cheap as the
  conditional form (see [Joining on a Spatial Predicate](joins.md#which-form-to-use)).
