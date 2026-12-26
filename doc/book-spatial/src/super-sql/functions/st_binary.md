# WKB, Polylines, Vector Tiles

*Functions*

WKB and EWKB, encoded polylines, the geometries of vector tiles

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq`, `geo-formats.spq`.  The examples
run in the `lib/` directory.  For WKT, EWKT, GeoJSON, KML, GML, SVG and geohash, see [text formats](st_formats.md)
and [output](st_output.md); for whole tiles and FlatGeobuf files, the
[operators](../operators/geo_formats.md).

SuperSQL has no bit operations: bytes go through `hex()`, integers through division and remainder, and a
`float64` is split into its sign, exponent and mantissa by arithmetic (multiplying by a power of two is exact), so
the round trip is exact to the bit, subnormal numbers included.

| Function | Returns |
|---|---|
| [`st_asbinary`](#st_asbinary-st_asewkb-st_ashexewkb) | bytes |
| [`st_asewkb`](#st_asbinary-st_asewkb-st_ashexewkb) | bytes |
| [`st_ashexewkb`](#st_asbinary-st_asewkb-st_ashexewkb) | string |
| [`st_geomfromwkb`, `st_geomfromewkb`](#st_geomfromwkb-st_geomfromewkb) | geometry |
| [`st_asencodedpolyline`](#st_asencodedpolyline-st_linefromencodedpolyline) | string |
| [`st_linefromencodedpolyline`](#st_asencodedpolyline-st_linefromencodedpolyline) | LineString |
| [`st_tileenvelope`](#st_tileenvelope) | box |
| [`st_asmvtgeom`](#st_asmvtgeom) | geometry in tile coordinates |

## st_asbinary, st_asewkb, st_ashexewkb

```
st_asbinary(g geometry) -> bytes
st_asewkb(g geometry) -> bytes
st_ashexewkb(g geometry) -> string
```

PostGIS: `ST_AsBinary(geom)`, `ST_AsEWKB(geom)`, `ST_AsHEXEWKB(geom)`.

ISO WKB in little-endian byte order (NDR): types 1 to 7, and 1001 to 1007 when the positions carry an altitude.
EWKB adds the SRID 4326 (flag `0x20000000`, and `0x80000000` for an altitude), as PostGIS does for a geometry in
EPSG:4326; `st_ashexewkb` writes it in upper-case hex digits.  An empty point is written with NaN coordinates, and
a NaN or infinite coordinate, -0.0 and the subnormal numbers as IEEE 754 writes them, as PostGIS does.
Against SpatiaLite's `AsBinary` on 120 geometries of the six types: the same bytes.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-formats.spq -s -c "values st_asbinary(st_point(-71.2, 46.8)), st_ashexewkb(st_point(-71.2, 46.8))"
```
```mdtest-output
0x0101000000cdcccccccccc51c06666666666664740
"0101000020E6100000CDCCCCCCCCCC51C06666666666664740"
```

## st_geomfromwkb, st_geomfromewkb

```
st_geomfromwkb(wkb bytes | string) -> geometry
st_geomfromewkb(ewkb bytes | string) -> geometry
```

PostGIS: `ST_GeomFromWKB(bytea)`, `ST_GeomFromEWKB(bytea)`.

Bytes, or a string of hex digits.  Either byte order; ISO types (1000s: Z, 2000s: M, 3000s: ZM) and the EWKB flags
(Z, M, SRID: the SRID is read and dropped); a GeometryCollection of simple geometries.  The extra values (Z, M) stay
in the positions.  A ring that is not closed, or that has fewer than four positions, is an error that names the
function (`st_geomfromwkb: every ring must be closed and have 4 positions or more`), as in PostGIS.

**Method.**  The position of a ring in the bytes depends on the sizes of the rings before it, which is a walk:
SuperSQL has no loop, so each step of the walk reads one ring count or the header of one part, in blocks of 16
steps skipped once the walk is over, up to 1024 parts and rings; then every position is decoded at once.  Each block
adds to the plan of the query, not to each row: a query that reads WKB costs about 0.4 s more, whatever its number
of rows.  Against SpatiaLite on the same 120 geometries: the same geometries.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-formats.spq -s -c "values st_astext(st_geomfromwkb(0x0101000000cdcccccccccc51c06666666666664740)), st_astext(st_geomfromewkb('0101000020E6100000CDCCCCCCCCCC51C06666666666664740')), st_astext(st_geomfromwkb('00000000013ff00000000000004000000000000000'))"
```
```mdtest-output
"POINT(-71.2 46.8)"
"POINT(-71.2 46.8)"
"POINT(1 2)"
```

## st_asencodedpolyline, st_linefromencodedpolyline

```
st_asencodedpolyline(line LineString) -> string
st_asencodedpolyline_p(line LineString, precision int64) -> string
st_linefromencodedpolyline(text string) -> LineString
st_linefromencodedpolyline_p(text string, precision int64) -> LineString
```

PostGIS: `ST_AsEncodedPolyline(geom, nprecision = 5)`, `ST_LineFromEncodedPolyline(polyline, precision = 5)`.

Google's encoded polyline: latitude then longitude, rounded to 10^-precision (5 by default), each written as the
difference from the previous position, in blocks of 5 bits shown as printable characters.  Against a reference
implementation on 200 random lines, at precisions 5 and 6: the same text, and the same positions read back.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-formats.spq -s -c "values st_asencodedpolyline(st_geomfromtext('LINESTRING(-120.2 38.5,-120.95 40.7,-126.453 43.252)')), st_astext(st_linefromencodedpolyline('_p~iF~ps|U_ulLnnqC_mqNvxq\`@'))"
```
```mdtest-output
"_p~iF~ps|U_ulLnnqC_mqNvxq`@"
"LINESTRING(-120.2 38.5,-120.95 40.7,-126.453 43.252)"
```

## st_tileenvelope

```
st_tileenvelope(z int64, x int64, y int64) -> {xmin, ymin, xmax, ymax}
```

PostGIS: `ST_TileEnvelope(z, x, y)`.

The box of the tile `z/x/y` of the usual web scheme (y downwards from the north), in Web Mercator metres
(EPSG:3857).

## st_asmvtgeom

```
st_asmvtgeom(g geometry, box {xmin, ymin, xmax, ymax}, extent int64, buffer int64) -> geometry | null
```

PostGIS: `ST_AsMVTGeom(ST_Transform(geom, 3857), box, extent, buffer, true)`.

`g` (longitude, latitude) in the integer coordinates of the tile: projected to Web Mercator, clipped to the box widened
by `buffer` tile units, y downwards, positions rounded, repeated positions dropped, pieces that vanish dropped,
exterior rings with a positive area in tile coordinates (the winding of the specification) and holes negative.
`null` when nothing is left.  The rows then go to [geo_asmvt](../operators/geo_formats.md#geo_asmvt).

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-formats.spq -s -c "values st_asmvtgeom(st_point(-71.2, 46.8), st_tileenvelope(10, 309, 361), 4096, 256), st_asmvtgeom(st_geomfromtext('LINESTRING(-71.3 46.75,-71.1 46.85)'), st_tileenvelope(10, 309, 361), 4096, 64)"
```
```mdtest-output
type Position=[float64]
type BBox=[float64]
type Point={coordinates:Position,bbox?:BBox,foreign?:super(all)}
{coordinates:[1948.,1.]}::Point
type LineString={coordinates:[Position],bbox?:BBox,foreign?:super(all)}
{coordinates:[[783.,852.],[2036.,-64.]]}::LineString
```

Against GDAL's MVT writer on 240 features (points, lines, polygons) in the tile `8/77/90`: the same points, the same
polygon areas in tile units, and the same lines (GDAL adds intermediate positions, all within 0.65 tile units of
these).

## See also

- [Text formats](st_formats.md): WKT and EWKT input
- PostGIS [ST_AsBinary](https://postgis.net/docs/ST_AsBinary.html), [ST_GeomFromWKB](https://postgis.net/docs/ST_GeomFromWKB.html),
  [ST_AsEncodedPolyline](https://postgis.net/docs/ST_AsEncodedPolyline.html), [ST_AsMVTGeom](https://postgis.net/docs/ST_AsMVTGeom.html)
