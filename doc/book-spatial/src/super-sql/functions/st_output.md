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

The common uses below read a small file of shapes, drawn roughly: a lake with an island (a hole), a municipality of
two islands, a river and a weather station.

```mdtest-input formes.json
{"name":"Lac Saint-Charles","g":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]],[[-71.38,46.915],[-71.375,46.915],[-71.375,46.92],[-71.38,46.92],[-71.38,46.915]]]}}
{"name":"Saint-François-de-l'Île-d'Orléans","g":{"type":"MultiPolygon","coordinates":[[[[-70.85,46.97],[-70.80,46.97],[-70.80,47.01],[-70.85,47.01],[-70.85,46.97]]],[[[-70.78,47.02],[-70.77,47.02],[-70.77,47.03],[-70.78,47.03],[-70.78,47.02]]]]}}
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
{"name":"Québec/Jean-Lesage station","g":{"type":"Point","coordinates":[-71.38,46.79]}}
```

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

### Common uses

*Speed at scale: [Writing formats](../../benchmarks.md#writing-formats) in Benchmarks.*

**Show a shape in a report**, in WKT, readable and short for a point:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Point' | values {name, wkt:st_astext(g)}"
```
```mdtest-output
{name:"Québec/Jean-Lesage station",wkt:"POINT(-71.38 46.79)"}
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

### Common uses

*Speed at scale: [Writing formats](../../benchmarks.md#writing-formats) in Benchmarks.*

**Write a layer for a web map**: the geometry of each row as a GeoJSON string, to put in a Feature with its
properties:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'Point' | values {name, geometry:st_asgeojson(g)}"
```
```mdtest-output
{name:"Québec/Jean-Lesage station",geometry:"{\"type\":\"Point\",\"coordinates\":[-71.38,46.79]}"}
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

### Common uses

*Speed at scale: [Writing formats](../../benchmarks.md#writing-formats) in Benchmarks.*

**Lighter files for the web**: 5 decimals (about 1 m) are enough for a map of rivers.  A line as digitised, with all
its digits and with 5:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {type:'LineString', coordinates:[[-71.3712345678, 46.8601234567], [-71.3298765432, 46.8412345678], [-71.2901234567, 46.8298765432]]} | values {full:st_asgeojson(this), digits_5:st_asgeojson_digits(this, 5)}"
```
```mdtest-output
{full:"{\"type\":\"LineString\",\"coordinates\":[[-71.371234568,46.860123457],[-71.329876543,46.841234568],[-71.290123457,46.829876543]]}",digits_5:"{\"type\":\"LineString\",\"coordinates\":[[-71.37123,46.86012],[-71.32988,46.84123],[-71.29012,46.82988]]}"}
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
