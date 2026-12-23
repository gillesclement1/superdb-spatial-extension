# geo_area

*Operator*

geodesic area of polygons, in square metres

## Synopsis

```
geo_area
```
```
input:  {pid: any, geometry: Polygon | MultiPolygon}
output: {pid: any, a: float64}
```

Library: `geo.spq` (with `geo-types.spq`).  PostGIS equivalent: `ST_Area(geog geography)`.

## Description

The `geo_area` operator computes the area of each polygon on the WGS 84
ellipsoid, in square metres.  Its input is a stream of rows with a key `pid`
and a `geometry` (`Polygon` or `MultiPolygon`, GeoJSON or typed).  It outputs one row
`{pid, a}` per `pid`: rows that share a `pid` give one row, the sum of their areas.

As in PostGIS, the area is that of the surface enclosed by the outer rings,
less that of the holes, measured on the ellipsoid rather than in the plane of
the coordinates.  The value matches `ST_Area` of a `geography` with the
default `use_spheroid = true`.

Differences from PostGIS:
- `geo_area` is an operator on a stream of rows, not a function of one value.
  To keep the other fields of a row, join the output back on `pid` (see the
  examples).
- The orientation of the rings does not matter: the first ring of each
  polygon counts positively, the others negatively.
- Each edge, taken as a geodesic (while [geo_locate](geo_locate.md) and the predicates take it straight in
  longitude and latitude), contributes its geodesic trapezoid to the area (Karney's S12),
  computed in SuperSQL.  Edges of 0.01° or more use Vincenty's inverse
  formula for the azimuths; shorter edges use an equal-area (authalic)
  sphere.  On layers of real polygons, the results agree with a native implementation based on
  GeographicLib within a relative 1e-7.
- A null or empty geometry gives no output row (PostGIS returns 0 or null).  A value that is not a valid
  geometry gives the row `{pid, a}` with the error of `geo_typed`, `{message, on}`, in `a`, and another kind
  (a LineString, ...) the error "geo_area: a Polygon or a MultiPolygon is expected" (2.0; 1.x dropped the row).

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
super -I geo-types.spq -I geo.spq -s -c "geo_area | values {pid, km2:a / 1e6}" ~/polys.json
```
```mdtest-output
{pid:1,km2:84.78617970122528}
{pid:2,km2:71.22038773715973}
```

The two rows differ by 13.57 km², the area of the 0.04° hole alone: the hole is subtracted from the outer ring.  The
rings are not checked: a "hole" drawn outside its outer ring is subtracted all the same, so validate the polygons first
([geo_validate](geo_validate.md)).

---

SQL, with the operator in a subquery:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  SELECT pid, round(a / 10000.0) AS hectares
  FROM (FROM '$HOME/polys.json' | geo_area)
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
super -I geo-types.spq -I geo.spq -static -s -c "
  SELECT p.name AS name, round(q.a / 10000.0) AS hectares
  FROM '$HOME/polys.json' AS p
  JOIN (FROM '$HOME/polys.json' | geo_area) AS q ON p.pid = q.pid
  ORDER BY name"
```
```mdtest-output
{name:"square",hectares:8479.}
{name:"square with a hole",hectares:7122.}
```

The join is one to one only if `pid` is unique: `geo_area` gives one row per `pid`, so two input rows with the same `pid`
come out as one row holding the sum of their areas.  A row whose geometry is null or empty has no area row and drops
out of this `JOIN`; a `LEFT JOIN` keeps it with a null.

## See also

- PostGIS [ST_Area](https://postgis.net/docs/ST_Area.html)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
