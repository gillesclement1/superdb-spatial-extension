# st_* linear referencing

*Functions*

points and parts of a line by fraction of its length

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (include all five).  The examples run in the
`lib/` directory.

Fractions are of the geodesic length on the WGS 84 ellipsoid (`st_length`), as PostGIS 3.4 on `geography`; a
point inside an edge lies on the geodesic between its ends.  `LineString` only.  The position is found by bisection
on partial sums (a SuperSQL query has no running sum): a line of n positions costs O(n).  On projected coordinates
(a coordinate of the line beyond 360 in absolute value, see [st_* measures](st_measures.md)), fractions are of the
planar length and a point inside an edge lies on the segment, as PostGIS on `geometry`.

Performance: every call measures every edge of the line with Vincenty's formula.  Fine for a few lines or a few
thousand rows, slow on whole layers ([Benchmarks](../../benchmarks.md#transformations)).

| Function | Returns |
|---|---|
| [`st_lineinterpolatepoint`](#st_lineinterpolatepoint) | Point |
| [`st_linesubstring`](#st_linesubstring) | LineString |

## st_lineinterpolatepoint

```
st_lineinterpolatepoint(line LineString, f float64) -> Point
```

PostGIS: `ST_LineInterpolatePoint(geography, fraction)`.

The point at fraction `f` (0 to 1) of the length of the line.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_lineinterpolatepoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 0.25), st_lineinterpolatepoint({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 0.5)"
```
```mdtest-output
{type:"Point",coordinates:[-71.27501158976295,46.82500278498426]}
{type:"Point",coordinates:[-71.25,46.85]}
```

### Common uses

*Speed at scale: [Transformations](../../benchmarks.md#transformations) in Benchmarks.*

**Markers every quarter of a bike path** (drawn roughly along the river front), for the map:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values [0.25, 0.5, 0.75] | unnest this | values {f:this, p:st_astext(st_lineinterpolatepoint({type:'LineString',coordinates:[[-71.25,46.80],[-71.23,46.81],[-71.21,46.81],[-71.19,46.82]]}, this))}"
```
```mdtest-output
{f:0.25,p:"POINT(-71.23595981406027 46.807020847958)"}
{f:0.5,p:"POINT(-71.22000149068045 46.81000043683644)"}
{f:0.75,p:"POINT(-71.20404342860255 46.81297904063641)"}
```

## st_linesubstring

```
st_linesubstring(line LineString, from float64, to float64) -> LineString | Point
```

PostGIS: `ST_LineSubstring(geography, from, to)`.

The part of the line between two fractions of its length; a `Point` when they are equal.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_linesubstring({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 0.25, 0.75)"
```
```mdtest-output
{type:"LineString",coordinates:[[-71.27501158976295,46.82500278498426],[-71.25,46.85],[-71.22498841023705,46.82500278498426]]}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values round(st_length(st_linesubstring({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 0.25, 0.75)) / st_length({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}) * 1000.0) / 1000.0"
```
```mdtest-output
0.5
```

### Common uses

*Speed at scale: [Transformations](../../benchmarks.md#transformations) in Benchmarks.*

**The reach of the path between 20 % and 40 % of its length**, for instance a stretch closed for works, and its length:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_linesubstring({type:'LineString',coordinates:[[-71.25,46.80],[-71.23,46.81],[-71.21,46.81],[-71.19,46.82]]}, 0.2, 0.4) | values {line:st_astext(this), m:round(st_length(this))}"
```
```mdtest-output
{line:"LINESTRING(-71.23876814350234 46.805616816847085,-71.23 46.81,-71.2269497722913 46.81000022584734)",m:1061.}
```
