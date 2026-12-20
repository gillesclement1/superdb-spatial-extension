# Installation

The extension needs two things: SuperDB's `super` command, and the
library files.

## SuperDB

Install `super` as described in the
[SuperDB installation guide](https://superdb.org/getting-started/install.html),
with Homebrew, a pre-built binary or `go install`.

>[!NOTE]
> The library uses recent SuperSQL features.  The examples of this book are
> checked with SuperDB build `e887166fd` (BSUP and database format 0.33);
> an older build may refuse some of the declarations.  `get()`, used by the
> optional `lib/geo-build-rec.spq`, needs `e887166fd` or later.

## The Library

The library is a set of `.spq` files, kept in the `lib/` directory next to
this book's sources.  Copy them to any directory: a query includes them with
the `-I` option of `super`, by path.

| File | Content | Needs |
|---|---|---|
| `geo.spq` | geodesy on the WGS 84 ellipsoid: distance, area, point on surface, bounding box, grid join | |
| `geo-rel.spq` | database tables of edges and bands; point in polygon (`geo_locate`), polygon relations (`geo_relate`) | |
| `geo-area.spq` | oriented edges and crossings; area of intersections, length in a polygon | `geo.spq`, `geo-rel.spq` |
| `geo-de9im.spq` | the DE-9IM matrix of polygon pairs, and the predicates derived from it | `geo.spq`, `geo-rel.spq`, `geo-area.spq` |
| `geo-valid.spq` | validity of polygons, with the reason | `geo-rel.spq` |
| `geo-simplify.spq` | Douglas-Peucker simplification of lines and polygon layers | `geo.spq`, `geo-rel.spq` (polygons) |
| `st.spq` | scalar functions with PostGIS names (`st_area`, `st_contains`, …) | `geo.spq`, `geo-rel.spq` |
| `st-extra.spq` | more scalar functions with PostGIS names: projections for Québec (`st_transform`), WKT input, SVG, KML, GML, geohash, affine transformations, linear referencing, … | `geo.spq`, `geo-rel.spq`, `st.spq` |
| `geoarrow.spq` | GeoParquet (GeoArrow) input | |

Include a file after the files it needs.  For the scalar functions, that is
`-I geo.spq -I geo-rel.spq -I st.spq`.

## Try It

In the directory of the library files, measure a box of 0.1 degree by
0.1 degree at latitude 46.8°:
```mdtest-command dir=lib
super -I geo.spq -I geo-rel.spq -I st.spq -s -c "values round(st_area(st_makeenvelope(-71.3, 46.8, -71.2, 46.9)))"
```
You should get its area in square metres:
```mdtest-output
84786180.
```
Then [find out where you are](where-are-you.md).
