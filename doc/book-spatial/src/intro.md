# Introduction

The SuperDB spatial extension adds geometry to
[SuperSQL](https://superdb.org/super-sql/intro.html): areas and distances on
the WGS 84 ellipsoid, point in polygon, relations between polygon layers
(the DE-9IM matrix), areas of intersection, validity, simplification, and
about ninety scalar functions named after their
[PostGIS](https://postgis.net/docs/reference.html) counterparts
(`st_area`, `st_contains`, `st_distance`, …).

It is written entirely in SuperSQL, as a library of
[functions](https://superdb.org/super-sql/declarations/functions.html) and
[operators](https://superdb.org/super-sql/declarations/operators.html)
that a query includes with `super -I`.  So it runs on any SuperDB build:
no native code, no external geometry library, nothing to compile.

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
* **tests are exact.**  Coordinates are rounded to a grid of 1e-7 degree
  (about 1 cm) and every orientation test runs on integers: a point that
  lies on a boundary is always reported on the boundary.

How it compares with PostGIS, function by function, is in
[Differences with PostGIS](postgis.md).  To try it, start with
[Getting Started](getting-started/intro.md).

>[!NOTE]
> The extension is a working prototype.  It is not part of SuperDB, and its
> names and signatures may still change.
