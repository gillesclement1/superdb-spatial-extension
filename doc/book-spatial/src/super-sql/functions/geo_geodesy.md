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

## See also

- [geo_area](../operators/geo_area.md), [st_distance, st_area](st_measures.md), [distance to polygons](../operators/geo_measures.md)
- C. F. F. Karney, *Algorithms for geodesics*, J. Geodesy 87 (2013)
