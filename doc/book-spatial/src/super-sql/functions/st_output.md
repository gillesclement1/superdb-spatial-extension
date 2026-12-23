# st_* output as text

*Functions*

geometries as WKT or GeoJSON text

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`st_area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

These functions write geometries; to read WKT, WKB and other formats, see [st_formats](st_formats.md) and
[GeoParquet input](../operators/geo_geoarrow.md).

| Function | Returns |
|---|---|
| [`st_astext`](#st_astext) | string |
| [`st_asgeojson`](#st_asgeojson) | string |
| [`st_asgeojson_digits`](#st_asgeojson_digits) | string |

## st_astext

```
st_astext(g geometry) -> string
```

PostGIS: `ST_AsText(geom)`.

The Well-Known Text of the geometry, in the compact form of PostGIS: no space after commas, `MULTIPOINT((x y),(x y))`, the type followed by `EMPTY` for an empty geometry (`POINT EMPTY`, `POLYGON EMPTY`, …), `GEOMETRYCOLLECTION(...)` for a collection (not nested).  Each number is written as the shortest decimal that reads back as the same `float64`.  A third coordinate is dropped, where PostGIS writes `POINT Z (…)`.

Difference from PostGIS: PostGIS writes at most 15 significant digits; the two are identical for coordinates of 7 decimals.  Read back by another WKT reader, the text gives exactly the source geometries.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_astext({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})"
```
```mdtest-output
"POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9,-71.3 46.9,-71.3 46.8),(-71.27 46.83,-71.27 46.87,-71.23 46.87,-71.23 46.83,-71.27 46.83))"
```

## st_asgeojson

```
st_asgeojson(g geometry) -> string
```

PostGIS: `ST_AsGeoJSON(geom)`.

The GeoJSON text of the geometry, without spaces, numbers rounded to at most 9 decimals (the default of PostGIS); a third coordinate is dropped, where PostGIS keeps it; a GeometryCollection as `{"type":"GeometryCollection","geometries":[…]}`.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_asgeojson(st_point(-71.123456789123, 46.8))"
```
```mdtest-output
"{\"type\":\"Point\",\"coordinates\":[-71.123456789,46.8]}"
```

## st_asgeojson_digits

```
st_asgeojson_digits(g geometry, digits int) -> string
```

PostGIS: `ST_AsGeoJSON(geom, maxdecimaldigits)`.

As `st_asgeojson`, with at most `digits` decimals.

Difference from PostGIS: a separate name: SuperSQL functions have a fixed number of arguments.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_asgeojson_digits(st_point(-71.123456789123, 46.8), 3)"
```
```mdtest-output
"{\"type\":\"Point\",\"coordinates\":[-71.123,46.8]}"
```

## In SQL

The same functions in a SQL query, on this file:

```mdtest-input places.json
{"id":1,"name":"square","g":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"id":2,"name":"road","g":{"type":"LineString","coordinates":[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]}}
{"id":3,"name":"stop","g":{"type":"Point","coordinates":[-71.25,46.85]}}
```

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT id, st_astext(g) AS wkt FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,wkt:"POLYGON((-71.3 46.8,-71.2 46.8,-71.2 46.9,-71.3 46.9,-71.3 46.8))"}
{id:2,wkt:"LINESTRING(-71.3 46.8,-71.25 46.85,-71.2 46.8)"}
{id:3,wkt:"POINT(-71.25 46.85)"}
```

Each coordinate comes back as written in the file, because it is the shortest decimal of its `float64`.  The text is
two-dimensional: a third coordinate is dropped without warning (`POINT(-71.2 46.8)` for `[-71.2,46.8,120.5]`), by
`st_asgeojson` as well.

## See also

- PostGIS [Geometry Output](https://postgis.net/docs/reference.html#Geometry_Outputs)
