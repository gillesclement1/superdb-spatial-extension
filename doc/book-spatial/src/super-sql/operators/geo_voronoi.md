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
if each place goes to the nearest point (a school, a charging station, a restaurant), as the crow flies.  Distances are planar, in Québec
Lambert (EPSG:32198; other projections will be added progressively to `st_transform`, see
[Supported Projections](../functions/st_transform.md#supported-projections)).  Points at the same place get the same
cell.

`<box>` = `[lon_min, lat_min, lon_max, lat_max]`: the cells are cut by the Lambert rectangle that holds this box,
so that the cells on the outside are closed.  The box and the points are in longitude and latitude: a box or a point
outside [-180, 180] × [-90, 90], such as projected coordinates in metres, is an error that names it (convert them
first with [st_transform](../functions/st_transform.md)).  `<R>` > 0 limits each cell to the square of side 2 R metres around its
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

## Common uses

![Map of Bas-Saint-Laurent: the zone nearest to each of its 8 public general hospitals, cut by the land of the region and shaded by area, from 1 911 km² (Trois-Pistoles) to 6 819 km² (Amqui)](../../images/maps/hospitals-bas-saint-laurent.svg)

<small>Data: Fichiers cartographiques M02 des installations et établissements, Ministère de la Santé, de la Prévention et des Aînés (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: names shown for public-establishment facilities only.</small><br>
<small>Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

The zone nearest to each public general hospital of Bas-Saint-Laurent, as the crow flies: the Matapédia valley
around Amqui is by far the largest (6 819 km²), more than three times that of Trois-Pistoles.  The cells are cut by
the land of the region, the region minus its part of the estuary: a difference, then an intersection with
[geo_overlay](../multi-step/geo_overlay.md).  The cells use straight-line distances in Québec Lambert; they are not service areas by road or by travel time,
which `geo_voronoi` does not compute.

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -o ~/h.bsup -c "sort name | values {name, lon, lat} | aggregate a:=collect(this)
  | unnest i:=_st_range(len(a)) with a | values {tid:i + 1, name:a[i].name, lon:a[i].lon, lat:a[i].lat}" ../../../../data/msss/bas-saint-laurent.jsonl
super db init -q ~/hlake
for t in "key geo_knn_points" "key geo_knn_counts" "tid hosp"; do super db -attach ~/hlake create -q -orderby $t; done
super db -attach ~/hlake load -q -use hosp ~/h.bsup
super db -attach ~/hlake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from hosp | values {layer:'hosp', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/hlake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-knn.spq -I geo-voronoi.spq -o ~/cells.bsup -c "
  from hosp | values {pid:tid, lon, lat} | geo_voronoi 'hosp', [-71.0, 46.5, -65.0, 49.8], 0 | values {fid:pid, geometry}"
super -o ~/reg.bsup -c "values {fid:1, geometry}" ../../../../data/sda/bas-saint-laurent-region.jsonl
super -o ~/est.bsup -c "where region == '01' and water | values {fid, geometry}" ../../../../data/sda/bas-saint-laurent.jsonl
sh ../scripts/geo-overlay.sh difference ~/reg.bsup ~/est.bsup ~/land.bsup 2> /dev/null
super -o ~/land1.bsup -c "values {fid:1, geometry}" ~/land.bsup
sh ../scripts/geo-overlay.sh intersection ~/cells.bsup ~/land1.bsup ~/zones.bsup 2> /dev/null
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -s -c "
  from '$HOME/zones.bsup' | values {...this, side:'z'} | join (from '$HOME/h.bsup') as {z, h} on z.a == h.tid
  | values {name:h.name, km2:round(st_area(z.geometry) / 1e6)} | sort -r km2"
```
```mdtest-output
{name:"HÔPITAL D'AMQUI",km2:6819.}
{name:"HÔPITAL DE NOTRE-DAME-DU-LAC",km2:3792.}
{name:"HÔPITAL DE MATANE",km2:2687.}
{name:"HÔPITAL RÉGIONAL DE RIMOUSKI",km2:2613.}
{name:"CENTRE HOSPITALIER RÉGIONAL DU GRAND-PORTAGE",km2:2611.}
{name:"CENTRE DE SANTÉ ET DE SERVICES SOCIAUX DE LA MITIS",km2:2089.}
{name:"HÔPITAL NOTRE-DAME-DE-FATIMA",km2:2081.}
{name:"CENTRE MULTISERVICES DE SANTÉ ET DE SERVICES SOCIAUX DE TROIS-PISTOLES",km2:1911.}
```

The map is drawn by [`scripts/maps/voronoi-hospitals.sh`](../../scripts/maps/voronoi-hospitals.sh) (`sh
doc/book-spatial/src/scripts/maps/voronoi-hospitals.sh data map.svg` at the root of the repository), from the extracts
that [`scripts/maps/fetch-geometry.sh`](../../scripts/maps/fetch-geometry.sh) writes to `data/`.

---

![Map of southern Québec: the 139 Delaunay triangles of the 81 weather stations of the kriging map, drawn as outlines: small triangles around Montréal and Québec City, where the stations are dense; long thin triangles across the empty north and the Gulf](../../images/maps/stations-delaunay-july.svg)

<small>Data Source: Environment and Climate Change Canada (MSC GeoMet API, climate-monthly). Contains information licenced under the Data Server End-use Licence of Environment and Climate Change Canada (https://github.com/ECCC-MSC/open-data/blob/master/docs/licence/readme_en.md). Accessed 2026-12-25. Changes: the stations with monthly means for July 2026, stations at the same place counted once. Not endorsed by Environment and Climate Change Canada.</small><br>
<small>Boundaries: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25.</small>

**geo_delaunay: triangulating the weather stations.**  The 81 stations of the map of
[geo_krige](geo_krige.md#common-uses) (monthly means of July 2026, south of 50° N) give 139 Delaunay triangles.
Small triangles around Montréal and Québec City show where the stations are dense; the long thin triangles of the
north and the Gulf, between stations hundreds of kilometres apart, say how little is measured there: the kriging map
leaves those areas blank, its standard error above 1.5 °C.  The triangles, each once, and their number by the length
of their longest side:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -o ~/st.bsup -c "where days >= 20 and lat < 50.0 | aggregate v:=avg(t), sid:=min(sid) by lon, lat | sort sid
  | aggregate a:=collect({sid, lon, lat, v}) | unnest i:=_st_range(len(a)) with a | values {tid:i + 1, lon:a[i].lon, lat:a[i].lat, v:a[i].v}" ../../../../data/eccc/stations-2026-07.jsonl
super db init -q ~/tlake
for t in "key geo_knn_points" "key geo_knn_counts" "tid st"; do super db -attach ~/tlake create -q -orderby $t; done
super db -attach ~/tlake load -q -use st ~/st.bsup
super db -attach ~/tlake -I geo-types.spq -I geo.spq -I geo-knn.spq -o /dev/null -c "from st | values {layer:'st', tid, lon, lat} | geo_prepare_knn"
super db -attach ~/tlake -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -I geo-knn.spq -I geo-voronoi.spq -o ~/tri.bsup -c "
  from st | values {pid:tid, lon, lat} | geo_delaunay 'st', [-80.0, 44.5, -57.0, 50.5]
  | values [unnest [pid, a, b] | sort this] | sort this | uniq"
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  from '$HOME/tri.bsup' | aggregate a:=collect(this) | unnest i:=_st_range(len(a)) with a | values {t:i, c:a[i]}
  | unnest c with t | values {t, tid:this.c} | values {...this, side:'t'}
  | join (from '$HOME/st.bsup') as {x, s} on x.tid == s.tid
  | sort x.t, s.tid | aggregate p:=collect([s.lon, s.lat]) by t:=x.t
  | values {km:greatest(geo_geodesic(p[0][0], p[0][1], p[1][0], p[1][1]), geo_geodesic(p[1][0], p[1][1], p[2][0], p[2][1]),
                        geo_geodesic(p[2][0], p[2][1], p[0][0], p[0][1])) / 1000.0}
  | aggregate triangles:=count() by longest_side:=km < 50.0 ? '1. under 50 km' : km < 150.0 ? '2. 50 to 150 km' : '3. 150 km or more'
  | sort longest_side"
```
```mdtest-output
{longest_side:"1. under 50 km",triangles:34}
{longest_side:"2. 50 to 150 km",triangles:72}
{longest_side:"3. 150 km or more",triangles:33}
```

A third of the triangles have a side of 150 km or more: there, an estimate between the stations rests on points far
apart.

The map is drawn by [`scripts/maps/delaunay-stations.sh`](../../scripts/maps/delaunay-stations.sh) (`sh
doc/book-spatial/src/scripts/maps/delaunay-stations.sh data map.svg` at the root of the repository), from the extract
that [`scripts/maps/fetch.sh`](../../scripts/maps/fetch.sh) writes to `data/eccc`.
