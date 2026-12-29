# Geodesy

*Functions*

geodesic distance between two points and edge areas on the WGS 84 ellipsoid

## Synopsis

```
spatial.geodesic(lon1, lat1, lon2, lat2 float64) -> float64
spatial.edge_area(lon1, lat1, lon2, lat2 float64) -> float64
spatial.edge_area_short(lon1, lat1, lon2, lat2 float64) -> float64
```

Library: `geo.spq` (with `geo-types.spq`).  PostGIS equivalents: `ST_Distance(geog, geog)` for two points, and for the edge areas the
internals of `ST_Area(geog)`.

## Description

**Which one to use.**  `spatial.geodesic` gives the distance in metres between two points given as plain numbers,
with no geometry to build: the same distance as [spatial.distance](st_measures.md#spatialdistance) of two points.
`spatial.edge_area` and `spatial.edge_area_short` are the building blocks of [spatial.area](st_measures.md#spatialarea) and of the
operator [spatial.areas](../operators/geo_area.md): call them directly only to compute an area edge by edge.  For the
distance from every point of a layer to the polygons of another, use the operators
[spatial.edge_rows, spatial.near_boxes, spatial.point_distance](../operators/geo_measures.md).

**How they are computed.**  <a id="geo_geodesic"></a>`spatial.geodesic` is the geodesic distance on the WGS 84
ellipsoid, by Vincenty's inverse formula in ten unrolled steps.  Against GeographicLib, on 20,000 pairs from 0.1 mm
to 2,833 km, the largest difference is 10 µm.  Nearly antipodal points (about 20,000 km apart) converge less well.

<a id="geo_edge_area"></a>`spatial.edge_area` is the area in m² between the geodesic from (lon1, lat1) to (lon2,
lat2) and the equator (Karney's S12, as GeographicLib).  The area of a ring is the absolute value of the sum of
the S12 of its edges.

<a id="geo_edge_area_short"></a>`spatial.edge_area_short` is the same on the authalic sphere (same area as the
ellipsoid), with the great circle instead of the geodesic: one `atan2`, under 0.1 m² of difference on edges under
0.01°, which is what `spatial.areas` uses for them.

## Examples

---

The distance between two points about 230 km apart, in metres:

```mdtest-command dir=lib
super -s -c "import spatial values spatial.geodesic(-71.2080, 46.8139, -73.5673, 45.5017)"
```
```mdtest-output
233402.2463010439
```

---

The area of a square of 0.1° from the S12 of its edges, both ways:

```mdtest-command dir=lib
super -s -c "import spatial
  values [[-71.3,46.8],[-71.2,46.8],[-71.2,46.9],[-71.3,46.9],[-71.3,46.8]]
  | values {r:this, i:[0,1,2,3]}
  | unnest i:=i with r
  | values {long:spatial.edge_area(r[i][0], r[i][1], r[i+1][0], r[i+1][1]), short:spatial.edge_area_short(r[i][0], r[i][1], r[i+1][0], r[i+1][1])}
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

**How far is each point from the Parliament Building of Québec?**  `spatial.geodesic` takes plain coordinates, no geometry to build:

```mdtest-command dir=lib
super -s -c "import spatial from '$HOME/points.json' | values {id, kind, km:round(spatial.geodesic(-71.2141, 46.8087, lon, lat)::float64 / 10) / 100} | sort km"
```
```mdtest-output
{id:4,kind:"contaminated site",km:4.56}
{id:3,kind:"contaminated site",km:6.31}
{id:2,kind:"school",km:6.81}
{id:1,kind:"school",km:7.18}
```

---

**The area of a lake from its ring**, with `spatial.edge_area` on each edge (the ring of Lac Beauport, drawn as a square of 0.01°), then the same with the authalic sphere of `spatial.edge_area_short`:

```mdtest-command dir=lib
super -s -c "import spatial
  values {e:spatial.edge_area(-71.30, 46.96, -71.29, 46.96)::float64 + spatial.edge_area(-71.29, 46.96, -71.29, 46.97)::float64
           + spatial.edge_area(-71.29, 46.97, -71.30, 46.97)::float64 + spatial.edge_area(-71.30, 46.97, -71.30, 46.96)::float64,
          s:spatial.edge_area_short(-71.30, 46.96, -71.29, 46.96)::float64 + spatial.edge_area_short(-71.29, 46.96, -71.29, 46.97)::float64
           + spatial.edge_area_short(-71.29, 46.97, -71.30, 46.97)::float64 + spatial.edge_area_short(-71.30, 46.97, -71.30, 46.96)::float64}
  | values {ha:round(abs(e) / 100) / 100, diff_m2:round(abs(abs(e) - abs(s)) * 100) / 100}"
```
```mdtest-output
{ha:84.61,diff_m2:0.}
```

The casts `::float64` tell the type checker that the results are numbers before they are added or divided.
The sphere gives the same area within a fraction of a square metre on such short edges, which is why [spatial.areas](../operators/geo_area.md) uses it for them.

---

*The map of this example, and how to read it, are in [Measuring on a Curved Earth](../../geospatial/measuring.md).*

**The geodesic and the straight line of two maps.**  From the centre of Montréal to that of Côte-Nord, the
geodesic distance, the distance on the sphere, the heading, and the length of the straight segment of the Lambert
and Web Mercator maps.  On the extract of `data/`:

```mdtest-command dir=lib
super -s -c "import spatial
  from '../../../../data/sda/regions.jsonl'
  | values {g:spatial.transform(geometry, 32198, 4326), c:spatial.transform(spatial.centroid(geometry), 32198, 4326)}
  | where spatial.contains(g, spatial.point(-73.57, 45.50)) or spatial.contains(g, spatial.point(-66.38, 50.21))
  | sort spatial.y(c) | aggregate p:=collect(c) | values {a:p[0], b:p[1]}
  | values {ellipsoid_km:round(spatial.distance(a, b)) / 1000, sphere_km:round(spatial.distancesphere(a, b)) / 1000,
            geodesic_km:round(spatial.geodesic(spatial.x(a), spatial.y(a), spatial.x(b), spatial.y(b))) / 1000,
            heading:round(spatial.azimuth(a, b) * 180 / pi()),
            lambert_map_km:round(spatial.distance(spatial.transform(a, 4326, 32198), spatial.transform(b, 4326, 32198))) / 1000,
            mercator_map_km:round(spatial.distance(spatial.transform(a, 4326, 3857), spatial.transform(b, 4326, 3857))) / 1000}"
```
```mdtest-output
{ellipsoid_km:904.409,sphere_km:903.015,geodesic_km:904.409,heading:43.,lambert_map_km:901.036,mercator_map_km:1362.758}
```

A region is the one that contains a known point (Montréal, Sept-Îles); its centre is the centroid of its outline
in Québec Lambert.  `spatial.distance` of two points and `spatial.geodesic` are the same geodesic distance; the sphere of
`spatial.distancesphere` is 1.4 km short here.  The geodesic of the map is drawn by `spatial.project` from Montréal, in the
direction `spatial.azimuth` gives, every 9 km.  The map is drawn by
[`scripts/maps/geodesic-regions.sh`](../../scripts/maps/geodesic-regions.sh) (`sh
doc/book-spatial/src/scripts/maps/geodesic-regions.sh data map.svg` at the root of the repository).

## See also

- [spatial.areas](../operators/geo_area.md), [spatial.distance, spatial.area](st_measures.md), [distance to polygons](../operators/geo_measures.md)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
