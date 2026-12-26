# Geodesy

*Functions*

geodesic distance between two points and edge areas on the WGS 84 ellipsoid

## Synopsis

```
geo_geodesic(lon1, lat1, lon2, lat2 float64) -> float64
geo_edge_area(lon1, lat1, lon2, lat2 float64) -> float64
geo_edge_area_short(lon1, lat1, lon2, lat2 float64) -> float64
```

Library: `geo.spq` (with `geo-types.spq`).  PostGIS equivalents: `ST_Distance(geog, geog)` for two points, and for the edge areas the
internals of `ST_Area(geog)`.

## Description

<a id="geo_geodesic"></a>`geo_geodesic` is the geodesic distance in metres between two points on the WGS 84
ellipsoid, by Vincenty's inverse formula in ten unrolled steps.  Against GeographicLib, on 20,000 pairs from 0.1 mm
to 2,833 km, the largest difference is 10 µm.  Nearly antipodal points (about 20,000 km apart) converge less well.

<a id="geo_edge_area"></a>`geo_edge_area` is the area in m² between the geodesic from (lon1, lat1) to (lon2,
lat2) and the equator (Karney's S12, as GeographicLib).  The area of a ring is the absolute value of the sum of
the S12 of its edges; the operator [geo_area](../operators/geo_area.md) and the function
[st_area](st_measures.md#st_area) are built on it.

<a id="geo_edge_area_short"></a>`geo_edge_area_short` is the same on the authalic sphere (same area as the
ellipsoid), with the great circle instead of the geodesic: one `atan2`, under 0.1 m² of difference on edges under
0.01°, which is what `geo_area` uses for them.

For the distance from every point of a layer to the polygons of another, use the operators
[geo_edge_rows, geo_near_boxes, geo_point_distance](../operators/geo_measures.md).

## Examples

---

The distance between two points about 230 km apart, in metres:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "values geo_geodesic(-71.2080, 46.8139, -73.5673, 45.5017)"
```
```mdtest-output
233402.2463010439
```

---

The area of a square of 0.1° from the S12 of its edges, both ways:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  values [[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]
  | values {r:this, i:[0,1,2,3]}
  | unnest i:=i with r
  | values {long:geo_edge_area(r[i][0], r[i][1], r[i+1][0], r[i+1][1]), short:geo_edge_area_short(r[i][0], r[i][1], r[i+1][0], r[i+1][1])}
  | aggregate l:=sum(long), s:=sum(short)
  | values {long:abs(l), short:abs(s)}"
```
```mdtest-output
{long:8.478617970122528e+07,short:8.478617981434631e+07}
```

```mdtest-input points.json
{"id":1,"kind":"school","lon":-71.30,"lat":46.835}
{"id":2,"kind":"school","lon":-71.28,"lat":46.85}
{"id":3,"kind":"contaminated site","lon":-71.2905,"lat":46.8305}
{"id":4,"kind":"contaminated site","lon":-71.26,"lat":46.835}
```

### Common uses

*Speed at scale: [Measures](../../benchmarks.md#measures) in Benchmarks.*

**How far is each point from the Parliament Building of Québec?**  `geo_geodesic` takes plain coordinates, no geometry to build:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "from '$HOME/points.json' | values {id, kind, km:round(geo_geodesic(-71.2141, 46.8087, lon, lat)::float64 / 10) / 100} | sort km"
```
```mdtest-output
{id:4,kind:"contaminated site",km:4.56}
{id:3,kind:"contaminated site",km:6.31}
{id:2,kind:"school",km:6.81}
{id:1,kind:"school",km:7.18}
```

---

**The area of a lake from its ring**, with `geo_edge_area` on each edge (the ring of Lac Beauport, drawn as a square of 0.01°), then the same with the authalic sphere of `geo_edge_area_short`:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -s -c "
  values {e:geo_edge_area(-71.30, 46.96, -71.29, 46.96)::float64 + geo_edge_area(-71.29, 46.96, -71.29, 46.97)::float64
           + geo_edge_area(-71.29, 46.97, -71.30, 46.97)::float64 + geo_edge_area(-71.30, 46.97, -71.30, 46.96)::float64,
          s:geo_edge_area_short(-71.30, 46.96, -71.29, 46.96)::float64 + geo_edge_area_short(-71.29, 46.96, -71.29, 46.97)::float64
           + geo_edge_area_short(-71.29, 46.97, -71.30, 46.97)::float64 + geo_edge_area_short(-71.30, 46.97, -71.30, 46.96)::float64}
  | values {ha:round(abs(e) / 100) / 100, diff_m2:round(abs(abs(e) - abs(s)) * 100) / 100}"
```
```mdtest-output
{ha:84.61,diff_m2:0.}
```

The casts `::float64` tell the type checker that the results are numbers before they are added or divided.
The sphere gives the same area within a fraction of a square metre on such short edges, which is why [geo_area](../operators/geo_area.md) uses it for them.

---

![Two maps of southern Québec, Québec Lambert and Web Mercator, with the centres of the regions of Montréal, Côte-Nord and Nord-du-Québec. From Montréal to Côte-Nord, the geodesic and the straight segment of the Lambert map are within 0.9 km; on the Mercator map the straight segment passes 13 km from the geodesic, shown in an inset. Toward Nord-du-Québec, almost due north, both segments follow the geodesic](../../images/maps/geodesic-montreal-regions.svg)

<small>Data: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: generalised by the server and snapped to 500 m in Québec Lambert.</small>

**The straight line of a map is not the shortest path.**  The shortest path between two points on the ellipsoid
is the geodesic; a map draws it straight only along a meridian, or nearly so in a projection made for the region.
From the centre of Montréal to that of Côte-Nord (904 km, heading 43°), the straight segment of the Lambert map
stays within 0.9 km of the geodesic; that of Web Mercator, a line of constant heading, bows 13 km away and is
0.5 km longer on the ground.  Toward Nord-du-Québec, almost due north, both maps draw the geodesic straight.  The
lengths measured on the maps differ more than the paths: 901 km on the Lambert map, 1,363 km on the Mercator map.
The query of the first pair, on the extract of `data/`:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  from '../../../../data/sda/regions.jsonl'
  | values {g:st_transform(geometry, 32198, 4326), c:st_transform(st_centroid(geometry), 32198, 4326)}
  | where st_contains(g, st_point(-73.57, 45.50)) or st_contains(g, st_point(-66.38, 50.21))
  | sort st_y(c) | aggregate p:=collect(c) | values {a:p[0], b:p[1]}
  | values {ellipsoid_km:round(st_distance(a, b)) / 1000, sphere_km:round(st_distancesphere(a, b)) / 1000,
            geodesic_km:round(geo_geodesic(st_x(a), st_y(a), st_x(b), st_y(b))) / 1000,
            heading:round(st_azimuth(a, b) * 180 / pi()),
            lambert_map_km:round(st_distance(st_transform(a, 4326, 32198), st_transform(b, 4326, 32198))) / 1000,
            mercator_map_km:round(st_distance(st_transform(a, 4326, 3857), st_transform(b, 4326, 3857))) / 1000}"
```
```mdtest-output
{ellipsoid_km:904.409,sphere_km:903.015,geodesic_km:904.409,heading:43.,lambert_map_km:901.036,mercator_map_km:1362.758}
```

A region is the one that contains a known point (Montréal, Sept-Îles); its centre is the centroid of its outline
in Québec Lambert.  `st_distance` of two points and `geo_geodesic` are the same geodesic distance; the sphere of
`st_distancesphere` is 1.4 km short here.  The geodesic of the map is drawn by `st_project` from Montréal, in the
direction `st_azimuth` gives, every 9 km.  The map is drawn by
[`scripts/maps/geodesic-regions.sh`](../../scripts/maps/geodesic-regions.sh) (`sh
doc/book-spatial/src/scripts/maps/geodesic-regions.sh data map.svg` at the root of the repository).  For a first
reading, see [Measuring on a Curved Earth](../../geospatial/measuring.md).

## See also

- [geo_area](../operators/geo_area.md), [st_distance, st_area](st_measures.md), [distance to polygons](../operators/geo_measures.md)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
