# geo_* distance

*Operators*

distance from the points of a layer to the polygons of another, on the WGS 84 ellipsoid

## Synopsis

```
spatial.edge_rows
spatial.near_boxes
spatial.point_distance
```
```
spatial.edge_rows       input:  {fid, geometry: MultiPolygon, ymin, ymax}     (spatial.polygons)
                    output: {fid, cy, x1, y1, x2, y2}
spatial.near_boxes      input:  {pid, lon, lat, fid, xmin, ymin, xmax, ymax}   (a point against each box)
                    output: the rows whose polygon may be the nearest
spatial.point_distance  input:  {pid, fid, lon, lat, cy, x1, y1, x2, y2}       (a point against each edge)
                    output: {pid, fid, d: float64}
```

Library: `geo.spq` (with `geo-types.spq`).  PostGIS equivalent: `ST_Distance(geog, geog)` for whole layers.

## At a Glance

| | |
|---|---|
| Units | `d` in metres: the geodesic to the nearest point of the edges, found in a local plane; 0 inside; projected coordinates: the units of the projection, in the plane |
| Coordinate assumption | each edge straight in longitude and latitude |
| Edge cases | a point inside a polygon: 0 (even-odd rule) |
| Limitations | the local plane can pick a point a little too far: up to 1.3 m within 7 km, 29 m within 130 km, on the municipal polygons of Québec |
| Related | [spatial.distance](../functions/st_measures.md#spatialdistance) for one point and one polygon, more accurate |

## Description

<a id="geo_point_distance"></a>For the distance from every point of a layer to the polygons of another, the
operators work on rows:
- `spatial.edge_rows` lists the edges of every polygon, with `cy`, the latitude of the centre of its box;
- `spatial.near_boxes` keeps, for each point, the polygons that may be the nearest, from their boxes alone.  A
  polygon touches every side of its box, so it is no farther than the nearest of the four sides' far ends (an
  upper bound), and no nearer than the box itself (a lower bound).  A polygon is dropped when its lower bound is
  more than twice the smallest upper bound among the point's polygons; the factor 2 covers the gap between the
  flat measure used here (longitudes scaled by the cosine of the latitude) and the geodesic;
- `spatial.point_distance` takes each point against every edge of a polygon, finds the nearest point of the edges in
  a local plane, and measures the geodesic to it with the function [spatial.geodesic](../functions/geo_geodesy.md#geo_geodesic): 0 inside
  (even-odd rule).

On projected coordinates (a coordinate of the point or of the polygon beyond 360 in absolute value, see
[st_* measures](../functions/st_measures.md)), `spatial.near_boxes` and `spatial.point_distance` do not scale the plane, and
the distance is planar, in the units of the coordinates, as PostGIS on `geometry`.

For a single point and polygon, [spatial.distance](../functions/st_measures.md#spatialdistance) gives the distance as a
scalar, and a more accurate one: it finds the nearest point on the ellipsoid, where `spatial.point_distance` uses a
local plane, which can pick a point a little too far.  On 5 000 points against the municipal polygons of Québec,
`spatial.point_distance` exceeded the brute-force geodesic minimum by up to 1.3 m for points within 7 km, 29 m within
130 km and 2.2 km (0.17 %) at up to 2 100 km; `spatial.distance` by less than 0.01 mm.

Differences from PostGIS:
- an edge is the straight segment in longitude and latitude, where PostGIS `geography` follows the geodesic: the
  distances agree within 0.03 % on ordinary edges, up to 0.8 % on edges of tens of kilometres in the north.

## Examples

---

The nearest polygon of each point, and its distance, for two points and two squares (SQL for the pairs, then the
operators):

```mdtest-input polys.json
{"code":"W","geometry":{"type":"Polygon","coordinates":[[[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]]}}
{"code":"E","geometry":{"type":"Polygon","coordinates":[[[-71.0,46.8],[-70.9,46.8],[-70.9,46.9],[-71.0,46.9],[-71.0,46.8]]]}}
```
```mdtest-input pts.json
{"pid":1,"lon":-71.15,"lat":46.85}
{"pid":2,"lon":-71.25,"lat":46.85}
```

```mdtest-command dir=lib
super -o ~/p.bsup -c "import spatial spatial.polygons" ~/polys.json
super -o ~/e.bsup -c "import spatial spatial.edge_rows" ~/p.bsup
super -s -c "import spatial
  from '$HOME/pts.json'
  | join (from '$HOME/p.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B}
  | spatial.near_boxes
  | join (from '$HOME/e.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | spatial.point_distance
  | sort pid, d
  | values {pid, fid, d:round(d)}"
```
```mdtest-output
{pid:1,fid:1,d:3813.}
{pid:1,fid:2,d:11440.}
{pid:2,fid:1,d:0.}
```

Point 1 is between the squares, nearer the west one (both are kept by `spatial.near_boxes`, the east one being
within twice the bound); point 2 is inside the west square.

`spatial.point_distance` gives a row for every polygon that `spatial.near_boxes` keeps, not only the nearest: keep the first
row of each `pid` after the sort, or `min(d)` by `pid`.  The 3 813 m of point 1 is the geodesic to the side at -71.2°
along its parallel, as `geod` gives it (3 813.4 m).

## Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

Five protected areas north of Québec City, drawn as rough rectangles, and four schools:

```mdtest-input aires.json
{"fid":1,"name":"Parc national de la Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.55,47.05],[-71.1,47.05],[-71.1,47.25],[-71.55,47.25],[-71.55,47.05]]]]}}
{"fid":2,"name":"Mont-Sainte-Anne","geometry":{"type":"MultiPolygon","coordinates":[[[[-70.95,47.05],[-70.85,47.05],[-70.85,47.12],[-70.95,47.12],[-70.95,47.05]]]]}}
{"fid":3,"name":"Station touristique Duchesnay","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.68,46.86],[-71.58,46.86],[-71.58,46.89],[-71.68,46.89],[-71.68,46.86]]]]}}
{"fid":4,"name":"Parc de la Chute-Montmorency","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.16,46.88],[-71.14,46.88],[-71.14,46.895],[-71.16,46.895],[-71.16,46.88]]]]}}
{"fid":5,"name":"Parc de la Plage-Jacques-Cartier","geometry":{"type":"MultiPolygon","coordinates":[[[[-71.45,46.82],[-71.4,46.82],[-71.4,46.85],[-71.45,46.85],[-71.45,46.82]]]]}}
```
```mdtest-input ecoles.json
{"pid":1,"lon":-71.4,"lat":46.95}
{"pid":2,"lon":-71.47,"lat":46.93}
{"pid":3,"lon":-70.95,"lat":47.03}
{"pid":4,"lon":-71.22,"lat":46.81}
```

---

**How far is each school from the nearest protected area?**  The rows of `spatial.point_distance`, then the smallest per school:

```mdtest-command dir=lib
super -o ~/ap.bsup -c "import spatial values {code:name, geometry} | spatial.polygons" ~/aires.json
super -o ~/ae.bsup -c "import spatial spatial.edge_rows" ~/ap.bsup
super -s -c "import spatial
  from '$HOME/ecoles.json'
  | join (from '$HOME/ap.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B}
  | spatial.near_boxes
  | join (from '$HOME/ae.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | spatial.point_distance
  | aggregate km:=round(min(d) / 100) / 10 by pid | sort pid"
```
```mdtest-output
{pid:1,km:11.1}
{pid:2,km:9.}
{pid:3,km:2.2}
{pid:4,km:9.}
```

For "within 100 m of a watercourse", the same chain on the polygons of lakes, with `where d <= 100.0` after `spatial.point_distance`.

---

**Which area is the nearest, by name?**  `spatial.polygons` numbers the polygons in `fid` and keeps the name in `code`:

```mdtest-command dir=lib
super -s -c "import spatial
  from '$HOME/ecoles.json'
  | join (from '$HOME/ap.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B}
  | spatial.near_boxes
  | join (from '$HOME/ae.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | spatial.point_distance
  | aggregate best:=min(d) by pid, fid | sort pid, best
  | aggregate f:=collect(fid) by pid
  | join (from '$HOME/ap.bsup') as {S, A} on S.f[0] = A.fid
  | values {school:S.pid, nearest:A.code} | sort school"
```
```mdtest-output
{school:1,nearest:"Parc de la Plage-Jacques-Cartier"}
{school:2,nearest:"Parc de la Plage-Jacques-Cartier"}
{school:3,nearest:"Mont-Sainte-Anne"}
{school:4,nearest:"Parc de la Chute-Montmorency"}
```

## See also

- [spatial.geodesic, spatial.edge_area](../functions/geo_geodesy.md), [spatial.distance](../functions/st_measures.md#spatialdistance), [spatial.areas](geo_area.md), [spatial.polygons](geo_utilities.md#geo_polygons)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
