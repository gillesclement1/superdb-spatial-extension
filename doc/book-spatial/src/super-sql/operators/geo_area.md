# spatial.areas

*Operator*

geodesic area of polygons, in square metres

## Synopsis

```
spatial.areas
```
```
input:  {pid: any, geometry: Polygon | MultiPolygon}
output: {pid: any, a: float64}
```

Library: `geo.spq` (with `geo-types.spq`).  PostGIS equivalent: `ST_Area(geog geography)`.

## At a Glance

| | |
|---|---|
| Units | square metres, on the WGS 84 ellipsoid; projected coordinates: square units of the projection, in the plane |
| Edge cases | rows that share a `pid`: one row, the sum; a null or empty geometry: no row; not a valid geometry, or another kind: the row, with the error in `a` |
| Limitations | validity is not checked: a self-intersecting polygon can give a wrong area without an error |
| Related | [spatial.area](../functions/st_measures.md#spatialarea) for one geometry, [spatial.intersection_area](geo_intersection_area.md) for the area shared by two layers |

## Description

The `spatial.areas` operator computes the area of each polygon on the WGS 84
ellipsoid, in square metres.  Its input is a stream of rows with a key `pid`
and a `geometry` (`Polygon` or `MultiPolygon`, GeoJSON or typed).  It outputs one row
`{pid, a}` per `pid`: rows that share a `pid` give one row, the sum of their areas.

As in PostGIS, the area is that of the surface enclosed by the outer rings,
less that of the holes, measured on the ellipsoid rather than in the plane of
the coordinates.  The value matches `ST_Area` of a `geography` with the
default `use_spheroid = true`.  A geometry with a coordinate beyond 360 in absolute value (projected coordinates,
metres of EPSG:32198 say) is measured in the plane, in the units of its coordinates, as `spatial.area` and PostGIS on
`geometry` (see [st_* measures](../functions/st_measures.md)).

Differences from PostGIS:
- `spatial.areas` is an operator on a stream of rows, not a function of one value.
  To keep the other fields of a row, join the output back on `pid` (see the
  examples).
- The orientation of the rings does not matter: the first ring of each
  polygon counts positively, the others negatively.
- Each edge, taken as a geodesic (while [spatial.locate](geo_locate.md) and the predicates take it straight in
  longitude and latitude), contributes its geodesic trapezoid to the area (Karney's S12),
  computed in SuperSQL.  Edges of 0.01° or more use Vincenty's inverse
  formula for the azimuths; shorter edges use an equal-area (authalic)
  sphere.  On layers of real polygons, the results agree with a native implementation based on
  GeographicLib within a relative 1e-7.
- A null or empty geometry gives no output row (PostGIS returns 0 or null).  A value that is not a valid
  geometry gives the row `{pid, a}` with the error of `spatial.typed`, `{message, on}`, in `a`, and another kind
  (a LineString, ...) the error "spatial.areas: a Polygon or a MultiPolygon is expected" (2.0; 1.x dropped the row).

## Examples

---

The input file holds a square of 0.1° by 0.1° at latitude 46.8°, and the same
square with a hole:

```mdtest-input polys.json
{"pid":1,"name":"square","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"pid":2,"name":"square with a hole","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]],[[-71.27,46.83],[-71.27,46.87],[-71.23,46.87],[-71.23,46.83],[-71.27,46.83]]]}}
```

Pipe syntax:

```mdtest-command dir=lib
super -s -c "import spatial spatial.areas | values {pid, km2:a / 1e6}" ~/polys.json
```
```mdtest-output
{pid:1,km2:84.78617970122528}
{pid:2,km2:71.22038773715973}
```

The two rows differ by 13.57 km², the area of the 0.04° hole alone: the hole is subtracted from the outer ring.  The
rings are not checked: a "hole" drawn outside its outer ring is subtracted all the same, so validate the polygons first
([spatial.validate](geo_validate.md)).

---

SQL, with the operator in a subquery:

```mdtest-command dir=lib
super -s -c "import spatial
  SELECT pid, round(a / 10000.0) AS hectares
  FROM (FROM '$HOME/polys.json' | spatial.areas)
  ORDER BY pid"
```
```mdtest-output
{pid:1,hectares:8479.}
{pid:2,hectares:7122.}
```

---

The output joined back to its input, to keep the other fields (`-static`
lets SQL resolve the columns of a JSON file):

```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT p.name AS name, round(q.a / 10000.0) AS hectares
  FROM '$HOME/polys.json' AS p
  JOIN (FROM '$HOME/polys.json' | spatial.areas) AS q ON p.pid = q.pid
  ORDER BY name"
```
```mdtest-output
{name:"square",hectares:8479.}
{name:"square with a hole",hectares:7122.}
```

The join is one to one only if `pid` is unique: `spatial.areas` gives one row per `pid`, so two input rows with the same `pid`
come out as one row holding the sum of their areas.  A row whose geometry is null or empty has no area row and drops
out of this `JOIN`; a `LEFT JOIN` keeps it with a null.

## Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

---

**Which lakes are the largest?**  Three lakes north of Québec City, drawn as rough polygons, ranked by area in
hectares:

```mdtest-input lacs.json
{"pid":"Lac Saint-Charles","geometry":{"type":"Polygon","coordinates":[[[-71.39,46.90],[-71.37,46.90],[-71.36,46.93],[-71.38,46.94],[-71.39,46.90]]]}}
{"pid":"Lac Beauport","geometry":{"type":"Polygon","coordinates":[[[-71.30,46.96],[-71.29,46.96],[-71.29,46.97],[-71.30,46.97],[-71.30,46.96]]]}}
{"pid":"Lac Delage","geometry":{"type":"Polygon","coordinates":[[[-71.40,46.955],[-71.395,46.955],[-71.395,46.96],[-71.40,46.96],[-71.40,46.955]]]}}
```
```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/lacs.json' | spatial.areas | values {lake:pid, ha:round(a / 1e4)} | sort -r ha"
```
```mdtest-output
{lake:"Lac Saint-Charles",ha:635.}
{lake:"Lac Beauport",ha:85.}
{lake:"Lac Delage",ha:21.}
```

---

**Population density of municipalities.**  Join the area back to the population, by `pid`, and divide:

```mdtest-input municipalites.json
{"pid":"Lac-Beauport","pop":8000,"geometry":{"type":"Polygon","coordinates":[[[-71.35,46.93],[-71.22,46.93],[-71.22,47.03],[-71.35,47.03],[-71.35,46.93]]]}}
{"pid":"Stoneham-et-Tewkesbury","pop":9000,"geometry":{"type":"Polygon","coordinates":[[[-71.5,46.98],[-71.25,46.98],[-71.25,47.3],[-71.5,47.3],[-71.5,46.98]]]}}
```
```mdtest-command dir=lib
super -static -s -c "import spatial
  SELECT m.pid AS municipality, round(q.a / 1e6) AS km2, round(m.pop / (q.a / 1e6)) AS per_km2
  FROM '$HOME/municipalites.json' AS m
  JOIN (FROM '$HOME/municipalites.json' | spatial.areas) AS q ON m.pid = q.pid
  ORDER BY per_km2 DESC"
```
```mdtest-output
{municipality:"Lac-Beauport",km2:110.,per_km2:73.}
{municipality:"Stoneham-et-Tewkesbury",km2:675.,per_km2:13.}
```

The populations and shapes are made up for the example; with real limits the same query gives the density of each
municipality.

---

**Total area of a layer.**  Rows that share a `pid` are summed: give every lake the same `pid` to get the area of
water in one row (the same holds for the many parts of the agricultural zone of a municipality).

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/lacs.json' | values {pid:'all lakes', geometry} | spatial.areas | values {pid, ha:round(a / 1e4)}"
```
```mdtest-output
{pid:"all lakes",ha:741.}
```

---

**Measure on the ellipsoid, not on a map.**  Nord-du-Québec, from the extract of `data/` stored in Québec Lambert,
given once in longitude and latitude and once as it is stored:

```mdtest-command dir=lib
super -s -c "import spatial
  from '../../../../data/sda/regions.jsonl'
  | where spatial.contains(spatial.transform(geometry, 32198, 4326), spatial.point(-75.0, 52.0))
  | values {pid:'lon, lat', geometry:spatial.transform(geometry, 32198, 4326)}, {pid:'Lambert', geometry}
  | spatial.areas | values {pid, km2:round(a / 1e6)}"
```
```mdtest-output
{pid:"Lambert",km2:852080.}
{pid:"lon, lat",km2:860017.}
```

The first is the area on the WGS 84 ellipsoid; the second the planar area of the map, 0.9 % short, as `spatial.areas`
measures projected coordinates in their own units.  Web Mercator would give 2,776,958 km²: see the map of
[Coordinates and Reference Systems](../../geospatial/coordinates.md).

## See also

- PostGIS [ST_Area](https://postgis.net/docs/ST_Area.html)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
