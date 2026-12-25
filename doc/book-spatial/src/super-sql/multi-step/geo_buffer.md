# geo_buffer

*Multi-step operation (a driver script)*

Buffers: the places within a distance of a geometry, or the part of a polygon farther than that from its boundary

## Synopsis

```
sh scripts/geo-buffer.sh D [Q] INPUT OUTPUT
```
```
input:   {fid: int64, geometry: Point | LineString | Polygon | MultiPoint | MultiLineString | MultiPolygon}  (degrees)
output:  {fid, geometry: MultiPolygon}   (degrees, on the 1e-7 degree grid; no row when the buffer is empty;
                                         a geometry null or absent, not valid, or a GeometryCollection:
                                         {fid, geometry: the error {message, on}}, never a lost row)
D        distance in metres on the ground; D < 0 shrinks polygons (points and lines then give nothing)
Q        segments per quarter circle (8 by default, as in PostGIS)
```

Library: `geo-buffer.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` and `st-extra.spq`), and the driver
`scripts/geo-buffer.sh`, which builds the offset curves with one query and gives them to
[geo_overlay](geo_overlay.md).  Equivalent in PostGIS: `ST_Buffer(geom, D, 'quad_segs=Q')` with round ends and
joins.

## Description

**The construction.**  Each ring is followed once, offset by D (its shells and holes, interior on the left; a line
there and back; a point alone).  Each edge moves by the vertex of the disk (a regular polygon of 4 Q sides) that
supports its side.  Where the boundary turns away from the offset side, the disk vertices between the two edges make
a round join; where it turns towards it, the curve goes back through the vertex itself, as GEOS and Clipper do; a
line's ends get a half disk.  The buffer is the set of the points whose **winding number** around these curves is
positive: exactly the rule of the [overlay](geo_overlay.md), which cuts the curves where they cross and keeps, for
each feature, the faces of positive winding.

Going back through the vertex is what keeps the rule right.  With arcs stepped backwards instead (the convolution of
Guibas, Ramshaw and Stolfi), a small hole that the buffer should fill, or a small part of a polygon that a negative
buffer should remove, is offset through itself in both directions and keeps a winding number of the wrong sign.

**The reference.**  The buffer is, by definition, the union of the *capsules* of the segments (each segment widened
by D, with a half disk at each end), and of the polygon itself; for D < 0, the polygon minus its edges' capsules.
`GEO_BUFFER=capsules` builds exactly that.  It is slow, because neighbouring capsules overlap and every pair of their
edges must be cut, but it is right by construction.  `validation/buffer/` compares the two on random shapes (holes
that fill, narrow parts that vanish, dense wavy outlines): they agree to 1e-5 of the area.

**Distances on the ground.**  The curves are built in Québec Lambert (EPSG:32198; other projections will be added
progressively to `st_transform`, see [Supported Projections](../functions/st_transform.md#supported-projections)).  It is conformal, so a disk stays a
disk; D is multiplied by the scale of the projection at the latitude of each vertex (`geo_lambert_scale`: 1.0022 at
45°, 0.9981 at 47°, 0.9925 at 53°).

**Compared with GEOS** on the 11 524 contaminated sites of Québec (points, lines, polygons): the mean gap is 0.02 % of
the area for D = 100 m, and every buffer is a valid polygon.  The largest gaps are a nearly closed line, where the
buffer equals the union of the capsules and GEOS's lacks a part, and polygons that a negative buffer almost
removes, where a few square metres are left either way.  A point's disk agrees to 4e-5 (the 1e-7 degree grid).

## Examples

---

A point, a line with a corner, and a rectangle with a small hole:

```mdtest-input lieux.json
{"fid":1,"geometry":{"type":"Point","coordinates":[-71.2056,46.8118]}}
{"fid":2,"geometry":{"type":"LineString","coordinates":[[-71.215,46.805],[-71.205,46.805],[-71.205,46.812]]}}
{"fid":3,"geometry":{"type":"Polygon","coordinates":[[[-71.25,46.80],[-71.23,46.80],[-71.23,46.81],[-71.25,46.81],[-71.25,46.80]],[[-71.2405,46.8048],[-71.2395,46.8048],[-71.2395,46.8052],[-71.2405,46.8052],[-71.2405,46.8048]]]}}
```

Within 100 m: a disk, a band with round ends, and the rectangle grown by 100 m, its hole filled:

```mdtest-command dir=lib
sh ../scripts/geo-buffer.sh 100 ~/lieux.json ~/b.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I st.spq -s -c "values {fid, polygons:len(geometry.coordinates), rings:len(geometry.coordinates[0]), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/b.bsup
```
```mdtest-output
{fid:1,polygons:1,rings:1,km2:0.031}
{fid:2,polygons:1,rings:1,km2:0.337}
{fid:3,polygons:1,rings:1,km2:2.256}
```

The disk is a polygon of 32 sides (0.0312 km², against π × 0.01 = 0.0314 for the true circle).  The hole, about
76 m by 44 m on the ground, is filled because every point of it is within 22 m of its edge.

---

Within 20 m, the hole is still there, smaller:

```mdtest-command dir=lib
sh ../scripts/geo-buffer.sh 20 ~/lieux.json ~/b.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I st.spq -s -c "where fid == 3 | values {fid, rings:len(geometry.coordinates[0]), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/b.bsup
```
```mdtest-output
{fid:3,rings:2,km2:1.804}
```

20 m is less than half the hole's 44 m height: what is left of it is about 36 m by 4.5 m (each side less 2 × 20 m).
From 22 m on, it is filled.

---

Farther than 300 m from the boundary: the hole, widened by 300 m, cuts the rectangle in two.  At 600 m nothing is
left:

```mdtest-command dir=lib
sh ../scripts/geo-buffer.sh -300 ~/lieux.json ~/b.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I st.spq -s -c "values {fid, polygons:len(geometry.coordinates), km2:round(st_area(geometry) / 1000.0) / 1000.0}" ~/b.bsup
sh ../scripts/geo-buffer.sh -600 ~/lieux.json ~/b.bsup 2> /dev/null
super -s -c "count()" ~/b.bsup
```
```mdtest-output
{fid:3,polygons:2,km2:0.161}
0
```

On the ground the rectangle is about 1.52 km by 1.11 km: 300 m in from its edges, 256 m are left above and below
the centre, and the hole, grown by 300 m, reaches 322 m: a piece is left on each side of the hole.  At −600 m, more
than half the height (556 m), nothing is left.

---

A coarser disk: 4 segments a quarter circle, 16 sides, the closing vertex, and 2 more where the line's buffer,
50 m away, crosses it (each feature keeps its own buffer, but the overlay cuts the curves of all of them where they
cross):

```mdtest-command dir=lib
sh ../scripts/geo-buffer.sh 100 4 ~/lieux.json ~/b.bsup 2> /dev/null
super -s -c "where fid == 1 | values len(geometry.coordinates[0][0])" ~/b.bsup
```
```mdtest-output
19
```

## Common uses

![Map of the Rivière Saint-Charles in Québec City, with nested bands of 10, 50, 100, 250 and 500 m along it, and an inset 1.5 km wide where the narrow bands show](../../images/maps/riparian-bands-saint-charles.svg)

<small>Hydrography: Géobase du réseau hydrographique du Québec (GRHQ), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small><br>
<small>Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

Riparian bands along the 34 km of the Rivière Saint-Charles, from the Lac Saint-Charles to the estuary: the band of
100 m covers 6.4 km², less than 2 × 100 m × 33.9 km = 6.8 km², because the bands of the two banks overlap inside
the meanders, and so does the river with itself; at 500 m the meanders fill in (28.1 km² instead of 33.9).  The
segments of the river are joined into one MultiLineString, so that each buffer is one polygon:

```mdtest-command dir=lib
super -o ~/river.bsup -c "aggregate c:=collect(geometry.coordinates)
  | values {fid:1, geometry:{type:'MultiLineString', coordinates:c}}" ../../../../data/grhq/saint-charles.jsonl
sh ../scripts/geo-buffer.sh 100 ~/river.bsup ~/b.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {km:round(st_length(geometry) / 100) / 10}" ~/river.bsup
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {polygons:len(geometry.coordinates), km2:round(st_area(geometry) / 1e4) / 100}" ~/b.bsup
```
```mdtest-output
{km:33.9}
{polygons:1,km2:6.4}
```

The map is drawn by [`scripts/maps/buffer-river.sh`](../../scripts/maps/buffer-river.sh) (`sh
doc/book-spatial/src/scripts/maps/buffer-river.sh data map.svg` at the root of the repository, five buffers, about
14 s); the area of each band, a buffer minus the one inside it: 0.68, 2.66, 3.06, 8.46 and 13.25 km².
