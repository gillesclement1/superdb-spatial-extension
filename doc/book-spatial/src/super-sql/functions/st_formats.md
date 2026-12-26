# st_* WKT, SVG, KML, GML, geohash

*Functions*

text input and output, geohash

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (include all five).  The examples run in the
`lib/` directory.

Numbers are written as the shortest decimal that reads back the same float64, in fixed notation, with 15
decimals at most (PostGIS 3.1 and later).  Functions with an option PostGIS passes as an extra argument have a
second name (`st_assvg_opts`, `st_askml_digits`, `st_asgml_digits`, `st_geohash_n`, `st_pointfromgeohash_n`):
SuperSQL functions cannot be overloaded.

| Function | Returns |
|---|---|
| [`st_geomfromtext`](#st_geomfromtext) | geometry |
| [`st_asewkt`](#st_asewkt) | string |
| [`st_assvg`](#st_assvg) | string |
| [`st_askml`](#st_askml) | string |
| [`st_asgml`](#st_asgml) | string |
| [`st_geohash`](#st_geohash) | string |
| [`st_pointfromgeohash`](#st_pointfromgeohash) | Point |

## st_geomfromtext

```
st_geomfromtext(wkt string) -> geometry
st_geomfromewkt(ewkt string) -> geometry
```

PostGIS: `ST_GeomFromText(text)`, `ST_GeomFromEWKT(text)`.

Point, LineString, Polygon, the Multi types, a GeometryCollection (not nested), `EMPTY`, Z, M and ZM (the extra values stay in the positions), in any case.  An EWKT prefix `SRID=n;` other than 4326, 4269 or 4617 converts the positions to longitude/latitude with [`st_transform`](st_transform.md) (an SRID it does not know is an error; see [Supported Projections](st_transform.md#supported-projections), to which others will be added progressively).

Performance: the text is parsed with regular expressions on the whole string, then read as a SUP value, which
takes much memory on large layers ([Benchmarks](../../benchmarks.md#reading-formats)).  For large layers, load GeoJSON or
GeoParquet ([geo_from_geoarrow](geo_from_geoarrow.md)) instead of WKT.

A ring that is not closed, or that has fewer than four positions, is an error, as in PostGIS:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_geomfromtext('POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9))')"
```
```mdtest-output
error({message:"st_geomfromtext: every ring must be closed and have 4 positions or more",on:"POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9))"})
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_geomfromtext('MULTIPOINT((-71.2 46.8),(-71.3 46.9))'), st_geomfromtext('GEOMETRYCOLLECTION(POINT(-71.2 46.8),LINESTRING(-71.2 46.8,-71.3 46.9))')"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type MultiPoint={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[-71.2,46.8],[-71.3,46.9]]}::MultiPoint
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
type MultiLineString={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
type MultiPolygon={coordinates:[[[Position]]],bbox?:BBox,foreign?:super(all)}
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
type Polygon={coordinates:[[Position]],bbox?:BBox,foreign?:super(all)}
type Geometry=GeometryCollection|LineString|MultiLineString|MultiPoint|MultiPolygon|Point|Polygon
type GeometryCollection={geometries:[Geometry],bbox?:BBox,foreign?:super(all)}
{geometries:[{coordinates:[-71.2,46.8]}::Point,{coordinates:[[-71.2,46.8],[-71.3,46.9]]}::LineString]::[Geometry]}::GeometryCollection
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_geomfromtext('SRID=32198;POINT(-205749.442 315495.610)')"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.19999999471099,46.80000000167801]}::Point
```

## st_asewkt

```
st_asewkt(g geometry) -> string
```

PostGIS: `ST_AsEWKT(geom)`.

`SRID=4326;` then the WKT, in PostGIS's extended form (`MULTIPOINT(1 2,3 4)`); GeometryCollection included.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_asewkt(st_collect(st_point(-71.2, 46.8), st_point(-71.3, 46.9)))"
```
```mdtest-output
"SRID=4326;MULTIPOINT(-71.2 46.8,-71.3 46.9)"
```

## st_assvg

```
st_assvg(g geometry) -> string
st_assvg_opts(g geometry, rel int64, maxdecimals int64) -> string
```

PostGIS: `ST_AsSVG(geom, rel, maxdecimaldigits)`.

SVG path data, y negated.  A point is `cx="x" cy="-y"` (relative: `x="x" y="-y"`); a line `M x -y L x -y …` (relative: `M x -y l dx -dy …`); a ring `M … Z` without its closing position.

Performance: the absolute form costs about as much as `st_asewkt`.  The relative form (`st_assvg_opts(g, 1, n)`)
indexes every position to take differences, which is slower and takes more memory
([Benchmarks](../../benchmarks.md#writing-formats)).  Fine for a few geometries; prefer the absolute form for whole layers.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_assvg({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}), st_assvg_opts({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 1, 2)"
```
```mdtest-output
"M -71.3 -46.8 L -71.2 -46.8 -71.2 -46.9 -71.3 -46.9 Z"
"M -71.3 -46.8 l 0.05 -0.05 0.05 0.05"
```

## st_askml

```
st_askml(g geometry) -> string
st_askml_digits(g geometry, maxdecimals int64) -> string
```

PostGIS: `ST_AsKML(geom, maxdecimaldigits)`.

KML 2.2 geometry; Multi types and collections as `MultiGeometry`.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_askml(st_point(-71.2, 46.8)), st_askml_digits({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 2)"
```
```mdtest-output
"<Point><coordinates>-71.2,46.8</coordinates></Point>"
"<LineString><coordinates>-71.3,46.8 -71.25,46.85 -71.2,46.8</coordinates></LineString>"
```

## st_asgml

```
st_asgml(g geometry) -> string
st_asgml_digits(g geometry, maxdecimals int64) -> string
```

PostGIS: `ST_AsGML(geom)` (GML 2, short srsName).

GML 2, `srsName="EPSG:4326"` on the outer element.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_asgml(st_collect(st_point(-71.2, 46.8), st_point(-71.3, 46.9)))"
```
```mdtest-output
"<gml:MultiPoint srsName=\"EPSG:4326\"><gml:pointMember><gml:Point><gml:coordinates>-71.2,46.8</gml:coordinates></gml:Point></gml:pointMember><gml:pointMember><gml:Point><gml:coordinates>-71.3,46.9</gml:coordinates></gml:Point></gml:pointMember></gml:MultiPoint>"
```

## st_geohash

```
st_geohash(g geometry) -> string
st_geohash_n(g geometry, maxchars int64) -> string
```

PostGIS: `ST_GeoHash(geom, maxchars)`.

The geohash of a point (20 characters by default), or of the centre of the box of another geometry, with as many characters as keep the box in one cell (PostGIS's rule).  Integer arithmetic and PostGIS's bisection: SuperSQL has no bitwise operator.

Performance: without bitwise operators, each character takes ten integer divisions
([Benchmarks](../../benchmarks.md#writing-formats)).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_geohash(st_point(-126, 48)), st_geohash_n(st_point(-71.2, 46.8), 7), st_geohash({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
"c0w3hf1s70w3hf1s70w3"
"f2m65z9"
"f2m6"
```

## st_pointfromgeohash

```
st_pointfromgeohash(h string) -> Point
st_pointfromgeohash_n(h string, precision int64) -> Point
```

PostGIS: `ST_PointFromGeoHash(geohash, precision)`.

The centre of the cell of the hash (or of its first `precision` characters).  A geohash names a cell, not a
point: the point returned is not the position that was encoded, and can be up to half a cell away from it.  The
cell shrinks with each character: in southern Québec, about 150 m north–south by 100 m east–west for 7 characters,
about 156 km by 107 km for 3 (the two points of the example below).

Performance: as for `st_geohash`, the bits are taken apart with integer arithmetic
([Benchmarks](../../benchmarks.md#reading-formats)).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "values st_pointfromgeohash('f2m673k'), st_pointfromgeohash_n('f2m673k', 3)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[-71.21818542480469,46.80931091308594]}::Point
{coordinates:[-71.015625,47.109375]}::Point
```
