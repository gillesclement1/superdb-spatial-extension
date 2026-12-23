# geo_scan

*Operator*

Rasterization by scanlines: the cells of a grid whose centre lies in each polygon

## Synopsis

```
geo_scan <x0>, <y0>, <w>, <h>, <off>, <nc>, <nr>
```
```
input:  {id: any, geometry: Polygon | MultiPolygon}   (planar coordinates)
output: {id, r: int64, c: int64, n: int64}             (a run of cells)
```

Library: `geo-scan.spq` (with `geo-types.spq`, `geo.spq` and `geo-rel.spq`).  Equivalents: GDAL's `gdal_rasterize`; in PostGIS,
`ST_AsRaster` or `ST_Intersects(raster, geometry)` over a raster grid.

## Description

The grid is planar: use coordinates in a projected reference system (metres), not longitude and latitude
([st_transform](../functions/st_transform.md#supported-projections) converts them; other projections will be added
progressively).  The cell
of column `c` and row `r` has its centre at

- x = `<x0>` + `c` × `<w>` (+ `<off>` when `r` is odd),
- y = `<y0>` + `r` × `<h>`.

`<off>` 0 and `<h>` = `<w>` give square cells; `<off>` = `<w>`/2 and `<h>` = `<w>`·√3/2 give pointy-top hexagons.
Columns go from 0 to `<nc>` − 1 and rows from 0 to `<nr>` − 1; cells outside are cut off.

A cell belongs to a polygon when its centre is inside, as with `gdal_rasterize` (pixel centres).  A centre on an edge
goes to one side only: rows count over `[ymin, ymax)` and spans over `[xa, xb)`, so polygons that tile the plane give
each cell once.

There is no point-in-polygon test at all:
1. each edge that is not horizontal gives its crossing with every row whose centre line it spans;
2. per polygon and row, the crossings are sorted by x and taken two by two: each pair is a span, and the cells whose
   centre lies in it make a run `{id, r, c, n}` (cells `c` to `c + n − 1`).

Holes come out by themselves (even-odd rule), and the work grows with the edges and the rows, not with the cells:
far less than testing each centre with `geo_locate`.  The cells are those of `gdal_rasterize`, except for a rare
centre that lies exactly on a boundary.

Differences from GDAL:
- the output is runs, not a raster file: aggregate them, join them, or write them where you need them;
- where polygons overlap, each one gets its runs, so a cell can be counted twice.  Sorting by `id` only orders
  them; to burn as GDAL does (the last feature wins), expand the runs to cells (`c` to `c + n - 1` on row `r`) and
  keep, for each cell, the largest `id`;
- `ALL_TOUCHED` (every cell an edge touches) is not offered.

## Examples

---

A triangle and a 10 × 10 square with a 4 × 4 hole, on a grid of unit squares centred on the half units:

```mdtest-input polys.json
{"id":1,"geometry":{"type":"Polygon","coordinates":[[[0,0],[4,0],[0,4],[0,0]]]}}
{"id":2,"geometry":{"type":"Polygon","coordinates":[[[0,0],[10,0],[10,10],[0,10],[0,0]],[[3,3],[3,7],[7,7],[7,3],[3,3]]]}}
```

The runs of the triangle: the centre (3.5, 0.5) lies on the edge and is left out.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-scan.spq -s -c "
  where id == 1 | geo_scan 0.5, 0.5, 1.0, 1.0, 0.0, 100, 100 | sort r" ~/polys.json
```
```mdtest-output
{id:1,r:0,c:0,n:3}
{id:1,r:1,c:0,n:2}
{id:1,r:2,c:0,n:1}
```

The other centres on that edge, (2.5, 1.5), (1.5, 2.5) and (0.5, 3.5), are left out too, which is why row 3 has no
run; a polygon on the other side of the edge would get them.

---

The number of cells of each polygon (the square: 100 − 16):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-scan.spq -s -c "
  geo_scan 0.5, 0.5, 1.0, 1.0, 0.0, 100, 100 | aggregate cells:=sum(n) by id | sort id" ~/polys.json
```
```mdtest-output
{id:1,cells:6}
{id:2,cells:84}
```

The triangle, of area 8, gets 6 cells: a cell counts whole or not at all, by its centre, so the count only
approaches the area, the less so for small or thin polygons.  The square's 84 is exact because its edges lie
between the centres.

---

Hexagons 2 units wide (rows √3 apart, odd rows shifted by 1): the holed square, of area 84, holds 24 of them, of
area 3.46 each.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I geo-scan.spq -s -c "
  where id == 2 | geo_scan 0.0, 0.0, 2.0, 1.7320508075688772, 1.0, 100, 100 | aggregate cells:=sum(n)" ~/polys.json
```
```mdtest-output
{cells:24}
```

## See also

- GDAL [gdal_rasterize](https://gdal.org/programs/gdal_rasterize.html)
- [geo_locate](geo_locate.md): the polygon of each point, when the points are not on a grid
