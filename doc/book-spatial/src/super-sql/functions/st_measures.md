# st_* measures

*Functions*

areas, lengths and distances in metres, on the WGS 84 ellipsoid

| At a glance | |
|---|---|
| Input | one geometry (`st_area`, `st_length`, `st_perimeter`) or two (`st_distance`, `st_distancespheroid`, `st_dwithin`), GeoJSON or typed |
| Output | float64; `st_dwithin`: bool |
| Units | longitude and latitude: metres and square metres, on the ellipsoid; projected coordinates: the units of the projection, in the plane |
| Coordinate assumption | a coordinate beyond 360 in absolute value means projected; a small local frame that stays within 360 is read as degrees |
| Edge cases | a null geometry: the error `st: null geometry`; an empty one: 0 for the area, length and perimeter, the error `st: empty geometry` for a distance; a value that is not a geometry: the error of `geo_typed`; the area of a point or a line, the length of a polygon: 0 |
| Limitations | validity is not checked: a self-intersecting polygon can give a wrong area without an error ([Data Quality](../../geospatial/quality.md)) |
| Related | [geo_area](../operators/geo_area.md) for a layer, [geo_point_distance](../operators/geo_measures.md#geo_point_distance) for every point against every polygon, [Understanding Distances, Areas and Units](../../geospatial/units.md) |

Library: `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq` (include all four).  The examples run in the
`lib/` directory.  Geometries are GeoJSON values or typed ones, either form as an argument
(see [Types](../types.md) and [Queries on Typed Geometries](../typed-geometries.md)); the names are in
lower case only (`st_area`, not `ST_Area`): user functions of SuperSQL are case sensitive.

On longitude and latitude, measures are geodesic, in metres, like PostGIS on the `geography` type
(`ST_Area(g::geography)`), never in the plane of the coordinates and never in degrees; projected coordinates are
measured in the plane (see below).  Areas follow Karney's algorithm (as GeographicLib), lengths and
point-to-point distances Vincenty's inverse formula: on real data they agree with GeographicLib within 1e-7 (areas);
lengths and distances agree with PROJ's `geod` (GeographicLib's algorithm) within about 10 µm up to 2,800 km
(see [geo_geodesic](geo_geodesy.md)).

**Projected coordinates.**  A geometry with a coordinate beyond 360 in absolute value (metres of a projection, such
as EPSG:32198, Québec Lambert) is measured in the plane, in the units of its coordinates, without an error:
`st_area` (the shoelace formula), `st_length`, `st_perimeter`, `st_distance`, `st_distancespheroid`, `st_dwithin`,
and `st_distancesphere`, `st_closestpoint` and `st_shortestline` (st-extra.spq), as PostGIS on `geometry` in that
SRID; so are [st_azimuth and st_project](st_azimuth.md), the [linear referencing functions](st_linear_referencing.md),
[st_linelocatepoint and st_segmentize](st_lines.md), and the operators [geo_area](../operators/geo_area.md),
`geo_near_boxes` and [geo_point_distance](../operators/geo_measures.md#geo_point_distance).  The rule is per geometry, as for the [point-in-polygon predicates](st_predicates.md): one coordinate beyond
360 (negative ones count, x = -500 000 say) is enough, and for two geometries either one.  In longitude and latitude
the answers are the same as before.  Known limit: projected coordinates that all stay within 360 (a small local
frame) are taken for degrees.

A square of 1 km with a hole of 100 m, in EPSG:32198: its area, its perimeter (holes included, as PostGIS), and a
point 1 km to the east:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values {type:'Polygon',coordinates:[[[-500000.,200000.],[-499000.,200000.],[-499000.,201000.],[-500000.,201000.],[-500000.,200000.]],[[-499800.,200200.],[-499700.,200200.],[-499700.,200300.],[-499800.,200300.],[-499800.,200200.]]]} | values [st_area(this), st_perimeter(this), st_distance(this, st_point(-498000., 200500.)), st_distance(this, st_point(-499750., 200250.))]"
```
```mdtest-output
[990000.,4400.,1000.,50.]
```

`st_distance` is a scalar: it handles a point against another point, a line or a polygon, in time linear in the
number of edges.  For every point of a layer against every polygon of another, use the operators
([geo_point_distance](../operators/geo_measures.md#geo_point_distance)).

| Function | Returns |
|---|---|
| [`st_area`](#st_area) | float64 |
| [`st_length`](#st_length) | float64 |
| [`st_perimeter`](#st_perimeter) | float64 |
| [`st_distance`](#st_distance) | float64 |
| [`st_distancespheroid`](#st_distancespheroid) | float64 |
| [`st_dwithin`](#st_dwithin) | bool |

The common uses below read a small file of shapes from the Québec City area, drawn roughly: a stretch of the
Saint-Charles river, a lake, a park, and points (schools, contaminated sites, weather stations).

```mdtest-input formes.json
{"name":"Rivière Saint-Charles","g":{"type":"LineString","coordinates":[[-71.37,46.86],[-71.33,46.84],[-71.29,46.83],[-71.25,46.82],[-71.22,46.82]]}}
{"name":"Lac Saint-Charles","g":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]]]}}
{"name":"Parc national de la Jacques-Cartier","g":{"type":"Polygon","coordinates":[[[-71.55,47.05],[-71.25,47.05],[-71.25,47.45],[-71.55,47.45],[-71.55,47.05]]]}}
```
```mdtest-input points.json
{"id":1,"kind":"school","lon":-71.30,"lat":46.835}
{"id":2,"kind":"school","lon":-71.28,"lat":46.85}
{"id":3,"kind":"contaminated site","lon":-71.2905,"lat":46.8305}
{"id":4,"kind":"contaminated site","lon":-71.26,"lat":46.835}
{"id":5,"kind":"weather station","lon":-71.39,"lat":46.79}
{"id":6,"kind":"weather station","lon":-71.18,"lat":46.80}
```

## st_area

```
st_area(g geometry) -> float64
```

PostGIS: `ST_Area(geog)`.

The area of a polygon or multipolygon in m², holes subtracted; 0 for points, lines and empty geometries; for a GeometryCollection, the sum over its members.  The winding of the rings does not matter.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}), st_area({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]})]"
```
```mdtest-output
[8.478617970122528e+07,7.122038773715973e+07]
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

The area of the park in km²:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where name == 'Parc national de la Jacques-Cartier' | values {name, km2:round(st_area(g) / 1e6)}"
```
```mdtest-output
{name:"Parc national de la Jacques-Cartier",km2:1010.}
```

## st_length

```
st_length(g geometry) -> float64
```

PostGIS: `ST_Length(geog)`.

The geodesic length of a line or multiline in metres; 0 for points and polygons (as PostGIS on `geography`); for a GeometryCollection, the sum over its members.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_length({type:'LineString',coordinates:[[-71.3,46.8],[-71.25,46.85],[-71.2,46.8]]})"
```
```mdtest-output
13483.505248308018
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

The length of the stretch of river, in km:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where g.type == 'LineString' | values {name, km:round(st_length(g) / 10) / 100}"
```
```mdtest-output
{name:"Rivière Saint-Charles",km:12.56}
```

## st_perimeter

```
st_perimeter(g geometry) -> float64
```

PostGIS: `ST_Perimeter(geog)`.

The length of the rings of a polygon or multipolygon in metres, holes included; 0 for points and lines; for a GeometryCollection, the sum over its members.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_perimeter({type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})"
```
```mdtest-output
37487.29453661264
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

The shoreline of the lake, in km, and its ratio to the area (a long shore for its size means an irregular lake):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "from '$HOME/formes.json' | where name == 'Lac Saint-Charles' | values {name, shore_km:round(st_perimeter(g) / 10) / 100, m_per_ha:round(st_perimeter(g) / (st_area(g) / 1e4))}"
```
```mdtest-output
{name:"Lac Saint-Charles",shore_km:11.34,m_per_ha:18.}
```

## st_distance

```
st_distance(a geometry, b geometry) -> float64
```

PostGIS: `ST_Distance(geog, geog)`.

The distance in metres between a point and another point (geodesic), a MultiPoint (its nearest point), a line, or a polygon (0 inside).  Use it for one point at a time; two lines or two polygons give an error, and so do a GeometryCollection and an empty geometry.

Method: for a line or a polygon, the edges that can hold the nearest point are found on the sphere (with bounds that cover the ellipsoid), then the nearest point of each is found on the ellipsoid: from the foot of the perpendicular on the sphere, a correction in the frame of the geodesic to the point and one secant step, then the geodesic to it is measured.  On 5 000 points up to 2 100 km from the municipal polygons of Québec, the distance is within 0.01 mm of a brute-force minimum of the geodesic (PROJ `geod`) along the edges.

Cost: a few geodesics (Vincenty) for each edge that may be the nearest: one or two edges near the geometry, dozens for a point hundreds of kilometres away that faces a long boundary.

Difference from PostGIS: an edge is the straight segment between its ends in longitude and latitude (PostGIS `geography`: a geodesic).  On ordinary edges the distances agree within 0.03 %; on very long edges in the north (tens of kilometres), the gap reaches 0.8 %.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values [st_distance(st_point(-71.2, 46.8), st_point(-71.3, 46.9)), st_distance(st_point(-71.25, 46.95), {type:'Polygon',coordinates:[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]})]"
```
```mdtest-output
[13481.54151419765,5558.4689215959315]
```

A point far from a long edge, here Québec City and the meridian 79.5°W between 46°N and 52°N (about the border
with Ontario):

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_distance(st_point(-71.2, 46.8), {type:'LineString',coordinates:[[-79.5,46.0],[-79.5,52.0]]})"
```
```mdtest-output
632434.9067355603
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

How far is each school from the river?  Nearest first:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT p.id, round(st_distance(st_point(p.lon, p.lat), r.g)) AS metres
  FROM '$HOME/points.json' AS p CROSS JOIN '$HOME/formes.json' AS r
  WHERE p.kind = 'school' AND r.name = 'Rivière Saint-Charles' ORDER BY metres"
```
```mdtest-output
{id:1,metres:261.}
{id:2,metres:2350.}
```

## st_distancespheroid

```
st_distancespheroid(a geometry, b geometry) -> float64
```

PostGIS: `ST_DistanceSpheroid(geom, geom)`.

The same as `st_distance`: every distance is already on the ellipsoid.

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_distancespheroid(st_point(-71.2, 46.8), st_point(-71.3, 46.9))"
```
```mdtest-output
13481.54151419765
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

The distance between the two weather stations, in km:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/points.json' | where kind == 'weather station' | collect(st_point(lon, lat))
  | values round(st_distancespheroid(this[0], this[1]) / 10) / 100"
```
```mdtest-output
16.07
```

## st_dwithin

```
st_dwithin(a geometry, b geometry, d number) -> bool
```

PostGIS: `ST_DWithin(geog, geog, d)`.

True when `st_distance(a, b) <= d` metres.

When one argument is a point and the other a line or a polygon that carries its bounding box (the member `bbox`,
added by [st_addbbox](st_bbox.md#st_addbbox)), a point farther than `d` from the box, grown by margins on the safe
side, is answered false without computing the distance; the result is the same (see
[The Stored Bounding Box](st_bbox.md#the-stored-bounding-box)).

Example:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "values st_dwithin(st_point(-71.2, 46.8), st_point(-71.3, 46.9), 15000)"
```
```mdtest-output
true
```

### Common uses

*Speed at scale: [Predicates](../../benchmarks.md#predicates) in Benchmarks.*

**Which contaminated sites are less than 100 m from a watercourse?**  A test to run for every site:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT p.id, r.name FROM '$HOME/points.json' AS p CROSS JOIN '$HOME/formes.json' AS r
  WHERE p.kind = 'contaminated site' AND r.g.type = 'LineString' AND st_dwithin(st_point(p.lon, p.lat), r.g, 100)"
```
```mdtest-output
{id:3,name:"Rivière Saint-Charles"}
```

Site 3 is about 40 m from the river, site 4 about 1.3 km.  For every site of a layer against every watercourse, compute the distances with [geo_point_distance](../operators/geo_measures.md#geo_point_distance) or draw the 100 m zones once with [geo_buffer](../multi-step/geo_buffer.md).

---

Schools within 500 m of the river, a common buffer distance:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -static -s -c "
  SELECT p.id FROM '$HOME/points.json' AS p CROSS JOIN '$HOME/formes.json' AS r
  WHERE p.kind = 'school' AND r.g.type = 'LineString' AND st_dwithin(st_point(p.lon, p.lat), r.g, 500)"
```
```mdtest-output
{id:1}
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
  SELECT id, round(st_area(g)) AS m2, round(st_length(g)) AS m FROM '$HOME/places.json' ORDER BY id"
```
```mdtest-output
{id:1,m2:84786180.,m:0.}
{id:2,m2:0.,m:13484.}
{id:3,m2:0.,m:0.}
```

Each measure gives 0 for the types it does not measure, so one query runs over mixed rows without a filter (the
square's rings are measured by `st_perimeter`, not `st_length`).  A 0 does not tell a point from an empty polygon, and
a null `g` gives the error `st: null geometry` in its row, where PostGIS returns NULL.

## See also

- [geo_area](../operators/geo_area.md), the area of a whole layer
- [st_azimuth, st_project](st_azimuth.md)
- PostGIS [Measurement Functions](https://postgis.net/docs/reference.html#Measurement_Functions)
