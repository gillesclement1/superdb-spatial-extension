# geo_* distance

*Operators*

distance from the points of a layer to the polygons of another, on the WGS 84 ellipsoid

## Synopsis

```
geo_edge_rows
geo_near_boxes
geo_point_distance
```
```
geo_edge_rows       input:  {fid, geometry: MultiPolygon, ymin, ymax}     (geo_polygons)
                    output: {fid, cy, x1, y1, x2, y2}
geo_near_boxes      input:  {pid, lon, lat, fid, xmin, ymin, xmax, ymax}   (a point against each box)
                    output: the rows whose polygon may be the nearest
geo_point_distance  input:  {pid, fid, lon, lat, cy, x1, y1, x2, y2}       (a point against each edge)
                    output: {pid, fid, d: float64}
```

Library: `geo.spq` (with `geo-types.spq`).  PostGIS equivalent: `ST_Distance(geog, geog)` for whole layers.

## Description

<a id="geo_point_distance"></a>For the distance from every point of a layer to the polygons of another, the
operators work on rows:
- `geo_edge_rows` lists the edges of every polygon, with `cy`, the latitude of the centre of its box;
- `geo_near_boxes` keeps, for each point, the polygons that may be the nearest, from their boxes alone.  A
  polygon touches every side of its box, so it is no farther than the nearest of the four sides' far ends (an
  upper bound), and no nearer than the box itself (a lower bound).  A polygon is dropped when its lower bound is
  more than twice the smallest upper bound among the point's polygons; the factor 2 covers the gap between the
  flat measure used here (longitudes scaled by the cosine of the latitude) and the geodesic;
- `geo_point_distance` takes each point against every edge of a polygon, finds the nearest point of the edges in
  a local plane, and measures the geodesic to it with the function [geo_geodesic](../functions/geo_geodesy.md#geo_geodesic): 0 inside
  (even-odd rule).

For a single point and polygon, [st_distance](../functions/st_measures.md#st_distance) gives the distance as a
scalar, and a more accurate one: it finds the nearest point on the ellipsoid, where `geo_point_distance` uses a
local plane, which can pick a point a little too far.  On 5 000 points against the municipal polygons of Québec,
`geo_point_distance` exceeded the brute-force geodesic minimum by up to 1.3 m for points within 7 km, 29 m within
130 km and 2.2 km (0.17 %) at up to 2 100 km; `st_distance` by less than 0.01 mm.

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
super -I geo-types.spq -I geo.spq -o ~/p.bsup -c "geo_polygons" ~/polys.json
super -I geo-types.spq -I geo.spq -o ~/e.bsup -c "geo_edge_rows" ~/p.bsup
super -I geo-types.spq -I geo.spq -s -c "
  from '$HOME/pts.json'
  | join (from '$HOME/p.bsup' | values {fid, xmin, ymin, xmax, ymax}) as {P, B} on true
  | values {...P, ...B}
  | geo_near_boxes
  | join (from '$HOME/e.bsup') as {N, E} on N.fid = E.fid
  | values {pid:N.pid, fid:N.fid, lon:N.lon, lat:N.lat, cy:E.cy, x1:E.x1, y1:E.y1, x2:E.x2, y2:E.y2}
  | geo_point_distance
  | sort pid, d
  | values {pid, fid, d:round(d)}"
```
```mdtest-output
{pid:1,fid:1,d:3813.}
{pid:1,fid:2,d:11440.}
{pid:2,fid:1,d:0.}
```

Point 1 is between the squares, nearer the west one (both are kept by `geo_near_boxes`, the east one being
within twice the bound); point 2 is inside the west square.

`geo_point_distance` gives a row for every polygon that `geo_near_boxes` keeps, not only the nearest: keep the first
row of each `pid` after the sort, or `min(d)` by `pid`.  The 3 813 m of point 1 is the geodesic to the side at -71.2°
along its parallel, as `geod` gives it (3 813.4 m).

## See also

- [geo_geodesic, geo_edge_area](../functions/geo_geodesy.md), [st_distance](../functions/st_measures.md#st_distance), [geo_area](geo_area.md), [geo_polygons](geo_utilities.md#geo_polygons)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
