# Installation

The extension needs two things: SuperDB's `super` command, and the
library files.

## SuperDB

Install `super` as described in the
[SuperDB installation guide](https://superdb.org/getting-started/install.html),
with Homebrew, a pre-built binary or `go install`.

>[!NOTE]
> The library uses recent SuperSQL features, which the releases up to
> v0.5.0 do not have: a release build refuses `geo.spq`.  The examples of
> this book are checked with SuperDB built from `superdb/super-rs` at
> `4d8853b` or later.  The Go build `e887166fd` also runs the library, but
> reading FlatGeobuf is very slow there.  `get()`, used by the optional
> `lib/geo-build-rec.spq`, needs the Go build `e887166fd` or later.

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
