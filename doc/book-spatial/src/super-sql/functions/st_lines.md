# Lines

*Functions and a multi-step operation*

locating a point along a line, segmentizing, noding, splitting, merging and subdividing

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-lines.spq`.  The examples
run in the `lib/` directory.  Measures along a line are geodesic, in metres on the WGS 84 ellipsoid, as
[st_lineinterpolatepoint](st_linear_referencing.md) (PostGIS on `geography`); noding, splitting and merging are planar on the
coordinates, as GEOS.  On projected coordinates (a coordinate beyond 360 in absolute value, see
[st_* measures](st_measures.md)), `st_linelocatepoint` and `st_segmentize` are planar, in the units of the
coordinates, as PostGIS on `geometry`.

| Function | Returns |
|---|---|
| [`st_linelocatepoint`](#st_linelocatepoint) | float64 |
| [`st_segmentize`](#st_segmentize) | geometry |
| [`st_node`](#st_node) | MultiLineString |
| [`st_split`](#st_split) | GeometryCollection |
| [`st_linemerge`](#st_linemerge) | LineString or MultiLineString |
| [`geo-subdivide.sh`](#geo-subdividesh) (multi-step) | one row per piece |

## st_linelocatepoint

```
st_linelocatepoint(line LineString, p Point) -> float64
```

PostGIS: `ST_LineLocatePoint(line, point)` (on `geography`, PostGIS 3.4+).

The fraction of the line's geodesic length at the point of the line nearest to `p` (the nearest edge is found on
the sphere, as [st_closestpoint](st_closest.md)), so that `st_lineinterpolatepoint(line, st_linelocatepoint(line,
p))` is that nearest point.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values {l:st_geomfromtext('LINESTRING(-71.3 46.8,-71.2 46.8,-71.2 46.9)')} | values {at:st_linelocatepoint(l, st_point(-71.2, 46.85)), back:st_astext(st_lineinterpolatepoint(l, st_linelocatepoint(l, st_point(-71.15, 46.85))))}"
```
```mdtest-output
{at:0.7035623870409723,back:"POINT(-71.2 46.850010885571976)"}
```

### Common uses

*Speed at scale: [Transformations](../../benchmarks.md#transformations) in Benchmarks.*

**Order sampling stations from upstream to downstream** along the Saint-Charles river (drawn roughly): the fraction of the river's length at the point nearest each station.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values {s:'A', lon:-71.25, lat:46.823}, {s:'B', lon:-71.35, lat:46.851}, {s:'C', lon:-71.30, lat:46.832} | values {station:s, at:round(st_linelocatepoint({type:'LineString',coordinates:[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}, st_point(lon, lat)) * 1000) / 1000} | sort at"
```
```mdtest-output
{station:"B",at:0.145}
{station:"C",at:0.496}
{station:"A",at:0.809}
```

Multiply by `st_length` of the river for the distance in metres from its upstream end.

## st_segmentize

```
st_segmentize(g geometry, max float64) -> geometry
```

PostGIS: `ST_Segmentize(geography, max_segment_length)`.

Every edge longer than `max` metres is cut into n equal geodesic pieces, n = ceil(length / max); the new positions
lie on the geodesic between the ends, so an east-west edge bows slightly north, as the geodesic does.  Points are
left as they are.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_segmentize(st_geomfromtext('LINESTRING(-71.3 46.8,-71.2 46.8)'), 3000.0))"
```
```mdtest-output
"LINESTRING(-71.3 46.8,-71.2666666686651 46.80000970770316,-71.2333333313349 46.80000970770316,-71.2 46.8)"
```

### Common uses

*Speed at scale: [Transformations](../../benchmarks.md#transformations) in Benchmarks.*

**Densify a long straight limit before projecting it**: the 45th parallel between Québec and Vermont, drawn with two ends only, gets a position every 10 km so that its projection follows the parallel.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_segmentize({type:'LineString',coordinates:[[-73.35,45.0],[-71.5,45.0]]}, 10000.0) | values {positions:len(this.coordinates)}"
```
```mdtest-output
{positions:16}
```

## st_node

```
st_node(lines geometry) -> MultiLineString
```

PostGIS: `ST_Node(geom)`.

The lines cut at every node: where they cross (themselves included), touch, or begin and end an overlap.  The pieces
of each line between its nodes keep the line's vertices; a piece given twice (overlapping lines) is kept once, as
GEOS.  Every pair of segments is compared (O(s²) for s segments: up to a few hundred); crossings are computed in
floating point, and nodes within 1e-9 of each other are taken as one.  Against GEOS (`geosop node`) on 60 random
sets of lines, half of them on an integer grid (touches, overlaps): the same pieces.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_node(st_geomfromtext('MULTILINESTRING((0 0,10 10),(0 10,10 0),(0 5,10 5))'))), st_astext(st_node(st_geomfromtext('LINESTRING(0 0,10 10,10 0,0 10)')))"
```
```mdtest-output
"MULTILINESTRING((0 0,5 5),(5 5,10 10),(0 10,5 5),(5 5,10 0),(0 5,5 5),(5 5,10 5))"
"MULTILINESTRING((0 0,5 5),(5 5,10 10,10 0,5 5),(5 5,0 10))"
```

### Common uses

*Speed at scale: [Transformations](../../benchmarks.md#transformations) in Benchmarks.*

**Cut two roads where they cross**, to build a network whose segments meet at the crossings:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_node({type:'MultiLineString',coordinates:[[[-71.30,46.80],[-71.20,46.85]],[[-71.30,46.85],[-71.20,46.80]]]}))"
```
```mdtest-output
"MULTILINESTRING((-71.3 46.8,-71.25 46.825),(-71.25 46.825,-71.2 46.85),(-71.3 46.85,-71.25 46.825),(-71.25 46.825,-71.2 46.8))"
```

## st_split

```
st_split(input geometry, blade geometry) -> GeometryCollection
```

PostGIS: `ST_Split(input, blade)`, for a linear input.

A LineString or MultiLineString cut by points (Point, MultiPoint: those lying on the line) or by a line (LineString,
MultiLineString, or the boundary of a Polygon or MultiPolygon: wherever they cross or touch), as a
GeometryCollection of LineStrings in the order of the input.  A blade that runs along the line is an error, as in
PostGIS.  A polygon input is not handled: it gives an error.  Against GEOS on 60 random lines and blades: the cuts are the points
of `geosop intersection`, and the pieces put end to end give the line back.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_split(st_geomfromtext('LINESTRING(0 0,10 0,10 10)'), st_geomfromtext('MULTIPOINT((5 0),(10 5),(3 3))'))), st_astext(st_split(st_geomfromtext('LINESTRING(0 0,10 0)'), st_geomfromtext('POLYGON((2 -1,4 -1,4 1,2 1,2 -1))'))), st_split(st_geomfromtext('LINESTRING(0 0,10 0)'), st_geomfromtext('LINESTRING(2 0,4 0)'))"
```
```mdtest-output
"GEOMETRYCOLLECTION(LINESTRING(0 0,5 0),LINESTRING(5 0,10 0,10 5),LINESTRING(10 5,10 10))"
"GEOMETRYCOLLECTION(LINESTRING(0 0,2 0),LINESTRING(2 0,4 0),LINESTRING(4 0,10 0))"
type Position=[float64]
type BBox=[float64]
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
error({message:"st_split: the blade runs along the input (a linear intersection)",on:{coordinates:[[2.,0.],[4.,0.]]}::LineString})
```

### Common uses

*Speed at scale: [Transformations](../../benchmarks.md#transformations) in Benchmarks.*

**Split a river at a bridge**, to measure the reaches upstream and downstream of it:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_split({type:'LineString',coordinates:[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}, st_point(-71.29, 46.83)) | unnest this.geometries | values round(st_length(this))"
```
```mdtest-output
7023.
5538.
```

## st_linemerge

```
st_linemerge(lines geometry) -> LineString | MultiLineString
```

PostGIS: `ST_LineMerge(geom)` (GEOS's LineMerger).

Lines joined end to end through the nodes where exactly two line ends meet; a node where one, three or more meet
ends a chain.  As GEOS, a chain runs the way most of its lines run, so a line may come out reversed.  A LineString
comes back as it is; one chain gives a LineString, several a MultiLineString.  Up to 2048 lines.

**Method, without a loop.**  Each line taken both ways gives two oriented edges; the next edge of each is the one
leaving the node where it arrives, when two ends meet there.  Pointer jumping (12 passes) gives every edge the
smallest edge of its chain, which finds the closed chains and cuts them there, then the last edge of its chain and
its distance to it: the chain in order.  Against GEOS (`geosop lineMerge`) on 80 random sets of shuffled, partly
reversed pieces: the same chains; the same way and start in 77 (the other 3 are loops hanging from a node, where
both ways have as many lines).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_linemerge(st_geomfromtext('MULTILINESTRING((0 0,1 1),(2 2,1 1),(2 2,3 0))'))), st_astext(st_linemerge(st_geomfromtext('MULTILINESTRING((0 0,5 0),(5 0,10 0),(10 0,10 5),(10 5,5 0))')))"
```
```mdtest-output
"LINESTRING(0 0,1 1,2 2,3 0)"
"MULTILINESTRING((0 0,5 0),(5 0,10 0,10 5,5 0))"
```

### Common uses

*Speed at scale: [Transformations](../../benchmarks.md#transformations) in Benchmarks.*

**Join the pieces of a river** cut by the tiles of a source (three pieces that meet end to end):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-lines.spq -s -c "values st_astext(st_linemerge({type:'MultiLineString',coordinates:[[[-71.37,46.86],[-71.33,46.84]],[[-71.29,46.83],[-71.33,46.84]],[[-71.29,46.83],[-71.22,46.82]]]}))"
```
```mdtest-output
"LINESTRING(-71.37 46.86,-71.33 46.84,-71.29 46.83,-71.22 46.82)"
```

The middle piece was drawn the other way: `st_linemerge` turns it around.

## geo-subdivide.sh

*Multi-step operation*

```
sh scripts/geo-subdivide.sh M INPUT OUTPUT
input:   {fid, geometry}           (any type, degrees)
output:  BSUP {fid, geometry}      (one row per piece; a geometry null or absent, or not valid: {fid, geometry: the error})
```

PostGIS: `ST_Subdivide(geom, max_vertices)`.

A geometry with more than `M` positions (`M` ≥ 5) is cut in two at the middle of its box, across its longer side,
and each half again, until every piece has at most `M` positions, as PostGIS does.  Lines are clipped by the half
boxes ([st_clipbybox2d](st_affine.md#st_clipbybox2d)); polygons are intersected with them by the [overlay](../multi-step/geo_overlay.md),
so the pieces are valid polygons on the 1e-7 degree grid.  A piece made of several parts gives one piece per part.
PostGIS chooses its cuts a little differently, so the pieces differ, not their union.  On 20 random star-shaped
polygons of 200 to 2 000 positions, with `M` = 64: 3 165 valid pieces of at most 64 positions, their areas adding
up to each polygon's within 1e-7 (25 s).

```mdtest-command dir=lib
echo '{fid:1,geometry:{type:"LineString",coordinates:[[0,0],[1,1],[2,0],[3,1],[4,0],[5,1],[6,0],[7,1],[8,0],[9,1],[10,0]]}}' > ~/zigzag.sup
sh ../scripts/geo-subdivide.sh 5 ~/zigzag.sup ~/pieces.bsup
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_astext(geometry)" ~/pieces.bsup
```
```mdtest-output
"LINESTRING(0 0,1 1,2 0,2.5 0.5)"
"LINESTRING(2.5 0.5,3 1,4 0,5 1)"
"LINESTRING(5 1,6 0,7 1,7.5 0.5)"
"LINESTRING(7.5 0.5,8 0,9 1,10 0)"
```

The line of 11 positions was cut at x = 5, then each half at x = 2.5 and x = 7.5, leaving pieces of 4 positions.  The
cuts at 2.5 and 7.5 add new positions, (2.5 0.5) and (7.5 0.5), repeated at the end of one piece and the start of the
next; the cut at x = 5 fell on the vertex (5 1).

### Common uses

*Speed at scale: [Transformations](../../benchmarks.md#transformations) in Benchmarks.*

**Cut a river of 8 positions into pieces of at most 5**, so that the box of each piece is small and a test "within 100 m" reads few edges:

```mdtest-command dir=lib
echo '{fid:1,geometry:{type:"LineString",coordinates:[[-71.37,46.86],[-71.35,46.852],[-71.33,46.84],[-71.31,46.836],[-71.29,46.83],[-71.27,46.823],[-71.25,46.82],[-71.22,46.82]]}}' > ~/riviere.sup
sh ../scripts/geo-subdivide.sh 5 ~/riviere.sup ~/morceaux.bsup
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {n:len(geometry.coordinates), m:round(st_length(geometry))}" ~/morceaux.bsup
```
```mdtest-output
{n:5,m:6630.}
{n:5,m:5981.}
```

## See also

- [Linear referencing](st_linear_referencing.md): `st_lineinterpolatepoint`, `st_linesubstring`
- PostGIS [ST_LineLocatePoint](https://postgis.net/docs/ST_LineLocatePoint.html),
  [ST_Segmentize](https://postgis.net/docs/ST_Segmentize.html), [ST_Node](https://postgis.net/docs/ST_Node.html),
  [ST_Split](https://postgis.net/docs/ST_Split.html), [ST_LineMerge](https://postgis.net/docs/ST_LineMerge.html),
  [ST_Subdivide](https://postgis.net/docs/ST_Subdivide.html)
