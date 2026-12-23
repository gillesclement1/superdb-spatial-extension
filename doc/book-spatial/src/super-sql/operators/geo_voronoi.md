# geo_voronoi, geo_delaunay

*Operators*

Voronoi tessellation: the part of the plane nearer to each point than to any other, and the Delaunay triangles

## Synopsis

```
geo_voronoi <layer>, <box>, <R>
geo_delaunay <layer>, <box>
```
```
input:  {pid: any, lon: float64, lat: float64}     (points of the layer: pid is their tid)
geo_voronoi  output: {pid, geometry: Polygon}       (one cell per point, in longitude and latitude)
geo_delaunay output: {pid, a, b}                     (a triangle pid, a, b per corner)
```

Library: `geo-voronoi.spq` (with `geo-types.spq`, `geo.spq`, `geo-rel.spq`, `st.spq`, `st-extra.spq` and
[`geo-knn.spq`](geo_knn.md)); the layer is prepared by `geo_prepare_knn`.  Equivalents in PostGIS:
`ST_VoronoiPolygons` and `ST_DelaunayTriangles`.

## Description

The cell of a point is the part of the plane nearer to it than to any other point of the layer: the zone it serves
if each place goes to the nearest point (a school, a charging station, a restaurant).  Distances are planar, in Québec
Lambert (EPSG:32198; other projections will be added progressively to `st_transform`, see
[Supported Projections](../functions/st_transform.md#supported-projections)).  Points at the same place get the same
cell.

`<box>` = `[lon_min, lat_min, lon_max, lat_max]`: the cells are cut by the Lambert rectangle that holds this box,
so that the cells on the outside are closed.  `<R>` > 0 limits each cell to the square of side 2 R metres around its
point: the zone within R, and a bound on the work where points are sparse; `<R>` = 0: no limit.

Each cell is proven exact, not approximate:
1. the vertices of a cell are the centres of the circles through the point and two neighbours that hold no other
   point; from the 16 nearest neighbours (`geo_knn`) and the mirror images of the point across the sides of the
   rectangle (and of the square of R), each bisector is clipped by all the others, and the ends of what is left are
   the vertices (O(k²) for k neighbours);
2. the cell is exact when it lies within half the distance of the 16th neighbour: no farther point can cut it;
3. otherwise (a point on the outside of a cluster, whose cell stretches far), up to 5 passes: the points inside the
   circle of a vertex, the only ones that can cut the cell, join the neighbours, 48 at a time, until none cuts it.

A cell not proven exact after 5 passes is an error, never a wrong cell.  The tests check every vertex against all
the points, and that the cells tile the rectangle without gaps or overlaps; they agree with GEOS to 10⁻⁶ of the area.

`geo_delaunay` gives the triangles of the point and two neighbours whose cells meet at a vertex inside the rectangle
(a triangle whose circumcentre lies outside is left out); each comes once per corner.

Differences from PostGIS: `ST_DelaunayTriangles` gives the whole triangulation of the points.  `geo_delaunay`
leaves out the triangles whose circumcentre lies outside the rectangle (often thin triangles along the convex hull)
and those of cells not proven exact, so its triangles can leave gaps near the edge of the layer.

## Examples

---

```mdtest-input lieux.json
{"tid":1,"nom":"Château Frontenac","lon":-71.2056,"lat":46.8118}
{"tid":2,"nom":"Parlement","lon":-71.2141,"lat":46.8087}
{"tid":3,"nom":"Gare du Palais","lon":-71.2140,"lat":46.8173}
{"tid":4,"nom":"Musée des beaux-arts","lon":-71.2245,"lat":46.8008}
{"tid":5,"nom":"Université Laval","lon":-71.2757,"lat":46.7818}
{"tid":6,"nom":"Aéroport","lon":-71.3933,"lat":46.7911}
```

Create a database and prepare the places as layer `lieux`:

```mdtest-command dir=lib
super db init -q ~/lake
for t in "key geo_knn_points" "key geo_knn_counts" "tid lieux"; do super db -attach ~/lake create -q -orderby $t; done
super db -attach ~/lake load -q -use lieux ~/lieux.json
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from lieux | values {layer:'lieux', tid, lon, lat} | geo_prepare_knn"
```
```mdtest-output
```

---

The cell of each place in a box around Québec City: its number of vertices and its area in km²:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-knn.spq -I geo-voronoi.spq -s -c "
  from lieux | values {pid:tid, lon, lat}
  | geo_voronoi 'lieux', [-71.45, 46.75, -71.15, 46.85], 0
  | values {pid, sommets:len(geometry.coordinates[0]) - 1, km2:round(st_area(geometry) / 10000.0) / 100.0} | sort pid"
```
```mdtest-output
{pid:1,sommets:5,km2:31.23}
{pid:2,sommets:3,km2:2.16}
{pid:3,sommets:6,km2:36.7}
{pid:4,sommets:5,km2:32.52}
{pid:5,sommets:5,km2:66.89}
{pid:6,sommets:4,km2:110.43}
```

The six areas add up to 279.93 km², the area of the rectangle (about 23.3 by 12.0 km in Lambert): the cells tile it.
The cells of the places on the outside, the Aéroport and the Université, end at the rectangle, so their areas depend
on the box as much as on the places.

---

The same, each cell limited to 1 km around its place (at most a square of 4 km²):

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-knn.spq -I geo-voronoi.spq -s -c "
  from lieux | values {pid:tid, lon, lat}
  | geo_voronoi 'lieux', [-71.45, 46.75, -71.15, 46.85], 1000
  | values {pid, km2:round(st_area(geometry) / 10000.0) / 100.0} | sort pid"
```
```mdtest-output
{pid:1,km2:2.28}
{pid:2,km2:1.62}
{pid:3,km2:2.58}
{pid:4,km2:3.33}
{pid:5,km2:4.01}
{pid:6,km2:4.01}
```

The Université and the Aéroport, more than 4 km from every other place, keep the whole square: 4.01 km² rather than
4, because the square is drawn in Lambert metres and the Lambert scale here is 0.9985.

---

The Delaunay triangles, each once:

```mdtest-command dir=lib
super db -attach ~/lake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-knn.spq -I geo-voronoi.spq -s -c "
  from lieux | values {pid:tid, lon, lat}
  | geo_delaunay 'lieux', [-71.45, 46.75, -71.15, 46.85]
  | values [unnest [pid, a, b] | sort this] | values {a:this[0], b:this[1], c:this[2]} | sort a, b, c | uniq"
```
```mdtest-output
{a:1,b:2,c:3}
{a:1,b:2,c:4}
{a:2,b:3,c:4}
{a:3,b:4,c:5}
```

The Aéroport (6) is in no triangle: GEOS's triangulation of the six places has a fifth one, 3–5–6, whose
circumcentre lies north of the rectangle, so it is left out (see the Differences above).
