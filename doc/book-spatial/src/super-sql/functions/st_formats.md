# st_* WKT, SVG, KML, GML, geohash

*Functions*

text input and output, geohash

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` (include all five).  The examples run in the
`lib/` directory.

Numbers are written as the shortest decimal that reads back the same float64, in fixed notation, with 15
decimals at most (PostGIS 3.1 and later).  Functions with an option PostGIS passes as an extra argument have a
second name (`spatial.assvg_opts`, `spatial.askml_digits`, `spatial.asgml_digits`, `spatial.geohash_n`, `spatial.pointfromgeohash_n`):
SuperSQL functions cannot be overloaded.

| Function | Returns |
|---|---|
| [`spatial.geomfromtext`](#spatialgeomfromtext) | geometry |
| [`spatial.asewkt`](#spatialasewkt) | string |
| [`spatial.assvg`](#spatialassvg) | string |
| [`spatial.askml`](#spatialaskml) | string |
| [`spatial.asgml`](#spatialasgml) | string |
| [`spatial.geohash`](#spatialgeohash) | string |
| [`spatial.pointfromgeohash`](#spatialpointfromgeohash) | Point |

## spatial.geomfromtext

```
spatial.geomfromtext(wkt string) -> geometry
spatial.geomfromewkt(ewkt string) -> geometry
```

PostGIS: `ST_GeomFromText(text)`, `ST_GeomFromEWKT(text)`.

Point, LineString, Polygon, the Multi types, a GeometryCollection (not nested), `EMPTY`, Z, M and ZM (the extra values stay in the positions), in any case.  An EWKT prefix `SRID=n;` other than 4326, 4269 or 4617 converts the positions to longitude/latitude with [`spatial.transform`](st_transform.md) (an SRID it does not know is an error; see [Supported Projections](st_transform.md#supported-projections), to which others will be added progressively).

Performance: the text is parsed with regular expressions on the whole string, then read as a SUP value, which
takes much memory on large layers.  For large layers, load GeoJSON or
GeoParquet ([spatial.from_geoarrow](geo_from_geoarrow.md)) instead of WKT.

A ring that is not closed, or that has fewer than four positions, is an error, as in PostGIS:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geomfromtext('POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9))')"
```
```mdtest-output
error({message:"spatial.geomfromtext: every ring must be closed and have 4 positions or more",on:"POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9))"})
```

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geomfromtext('MULTIPOINT((-71.2 46.8),(-71.3 46.9))'), spatial.geomfromtext('GEOMETRYCOLLECTION(POINT(-71.2 46.8),LINESTRING(-71.2 46.8,-71.3 46.9))')"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.MultiPoint"={coordinates:["spatial.Position"],bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[[-71.2,46.8],[-71.3,46.9]]}::spatial.MultiPoint
type "spatial.LineString"={coordinates:["spatial.Position"],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.MultiLineString"={coordinates:[["spatial.Position"]],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.MultiPolygon"={coordinates:[[["spatial.Position"]]],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.Polygon"={coordinates:[["spatial.Position"]],bbox?:"spatial.BBox",foreign?:super(all)}
type "spatial.Geometry"="spatial.GeometryCollection"|"spatial.LineString"|"spatial.MultiLineString"|"spatial.MultiPoint"|"spatial.MultiPolygon"|"spatial.Point"|"spatial.Polygon"
type "spatial.GeometryCollection"={geometries:["spatial.Geometry"],bbox?:"spatial.BBox",foreign?:super(all)}
{geometries:[{coordinates:[-71.2,46.8]}::spatial.Point,{coordinates:[[-71.2,46.8],[-71.3,46.9]]}::spatial.LineString]::[Geometry]}::spatial.GeometryCollection
```

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geomfromtext('SRID=32198;POINT(-205749.442 315495.610)')"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-71.19999999471099,46.80000000167801]}::spatial.Point
```

## spatial.asewkt

```
spatial.asewkt(g geometry) -> string
```

PostGIS: `ST_AsEWKT(geom)`.

`SRID=4326;` then the WKT, in PostGIS's extended form (`MULTIPOINT(1 2,3 4)`); GeometryCollection included.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.asewkt(spatial.collect_geom(spatial.point(-71.2, 46.8), spatial.point(-71.3, 46.9)))"
```
```mdtest-output
"SRID=4326;MULTIPOINT(-71.2 46.8,-71.3 46.9)"
```

## spatial.assvg

```
spatial.assvg(g geometry) -> string
spatial.assvg_opts(g geometry, rel int64, maxdecimals int64) -> string
```

PostGIS: `ST_AsSVG(geom, rel, maxdecimaldigits)`.

SVG path data, y negated.  A point is `cx="x" cy="-y"` (relative: `x="x" y="-y"`); a line `M x -y L x -y …` (relative: `M x -y l dx -dy …`); a ring `M … Z` without its closing position.

Performance: the absolute form costs about as much as `spatial.asewkt`.  The relative form (`spatial.assvg_opts(g, 1, n)`)
indexes every position to take differences, which is slower and takes more memory.  Fine for a few geometries; prefer the absolute form for whole layers.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.assvg({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}), spatial.assvg_opts({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 1, 2)"
```
```mdtest-output
"M -71.3 -46.8 L -71.2 -46.8 -71.2 -46.9 -71.3 -46.9 Z"
"M -71.3 -46.8 l 0.05 -0.05 0.05 0.05"
```

## spatial.askml

```
spatial.askml(g geometry) -> string
spatial.askml_digits(g geometry, maxdecimals int64) -> string
```

PostGIS: `ST_AsKML(geom, maxdecimaldigits)`.

KML 2.2 geometry; Multi types and collections as `MultiGeometry`.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.askml(spatial.point(-71.2, 46.8)), spatial.askml_digits({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}, 2)"
```
```mdtest-output
"<"spatial.Point"><coordinates>-71.2,46.8</coordinates></Point>"
"<"spatial.LineString"><coordinates>-71.3,46.8 -71.25,46.85 -71.2,46.8</coordinates></LineString>"
```

## spatial.asgml

```
spatial.asgml(g geometry) -> string
spatial.asgml_digits(g geometry, maxdecimals int64) -> string
```

PostGIS: `ST_AsGML(geom)` (GML 2, short srsName).

GML 2, `srsName="EPSG:4326"` on the outer element.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.asgml(spatial.collect_geom(spatial.point(-71.2, 46.8), spatial.point(-71.3, 46.9)))"
```
```mdtest-output
"<gml:MultiPoint srsName=\"EPSG:4326\"><gml:pointMember><gml:Point><gml:coordinates>-71.2,46.8</gml:coordinates></gml:Point></gml:pointMember><gml:pointMember><gml:Point><gml:coordinates>-71.3,46.9</gml:coordinates></gml:Point></gml:pointMember></gml:MultiPoint>"
```

## spatial.geohash

```
spatial.geohash(g geometry) -> string
spatial.geohash_n(g geometry, maxchars int64) -> string
```

PostGIS: `ST_GeoHash(geom, maxchars)`.

The geohash of a point (20 characters by default), or of the centre of the box of another geometry, with as many characters as keep the box in one cell (PostGIS's rule).  Integer arithmetic and PostGIS's bisection: SuperSQL has no bitwise operator.

Performance: without bitwise operators, each character takes ten integer divisions.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geohash(spatial.point(-126, 48)), spatial.geohash_n(spatial.point(-71.2, 46.8), 7), spatial.geohash({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
"c0w3hf1s70w3hf1s70w3"
"f2m65z9"
"f2m6"
```

## spatial.pointfromgeohash

```
spatial.pointfromgeohash(h string) -> Point
spatial.pointfromgeohash_n(h string, precision int64) -> Point
```

PostGIS: `ST_PointFromGeoHash(geohash, precision)`.

The centre of the cell of the hash (or of its first `precision` characters).  A geohash names a cell, not a
point: the point returned is not the position that was encoded, and can be up to half a cell away from it.  The
cell shrinks with each character: in southern Québec, about 150 m north–south by 100 m east–west for 7 characters,
about 156 km by 107 km for 3 (the two points of the example below).

Performance: as for `spatial.geohash`, the bits are taken apart with integer arithmetic.

```mdtest-command dir=lib
super -s -c "import spatial values spatial.pointfromgeohash('f2m673k'), spatial.pointfromgeohash_n('f2m673k', 3)"
```
```mdtest-output
type "spatial.Position"=[float64]
type "spatial.BBox"=[float64]
type "spatial.Point"={coordinates:"spatial.Position",bbox?:"spatial.BBox",foreign?:super(all)}
{coordinates:[-71.21818542480469,46.80931091308594]}::spatial.Point
{coordinates:[-71.015625,47.109375]}::spatial.Point
```
