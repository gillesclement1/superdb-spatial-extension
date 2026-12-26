# Measuring on a Curved Earth

**Planar or geodesic.**  A planar measure treats the coordinates as x and y in a plane; a geodesic measure works
on the ellipsoid, the shape of the Earth that GPS uses (WGS 84).  The extension measures geodesically when the
coordinates are longitude and latitude, and in the plane when they are projected (a coordinate beyond 360, metres
of Québec Lambert for instance), as PostGIS does with `geography` and `geometry`.  Its predicates, point in
polygon and the relations of polygons, are planar in longitude and latitude: they draw an edge straight between
its two positions.

## Distances

The distance from Québec City to Montréal, on the ellipsoid and on a sphere:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values {ellipsoid_km:round(st_distance(st_point(-71.21, 46.81), st_point(-73.57, 45.50))) / 1000,
          sphere_km:round(st_distancesphere(st_point(-71.21, 46.81), st_point(-73.57, 45.50))) / 1000,
          geodesic_km:round(geo_geodesic(-71.21, 46.81, -73.57, 45.50)) / 1000}"
```
```mdtest-output
{ellipsoid_km:233.299,sphere_km:232.926,geodesic_km:233.299}
```

`st_distance` and `geo_geodesic` give the geodesic on the ellipsoid (Vincenty's formula); `st_distancesphere`
uses a sphere, simpler and 0.2 % short here.

The path itself is a *geodesic*, the shortest line on the ellipsoid.  A map draws it straight only along a
meridian, or nearly so in a projection made for the region:

![Two maps of southern Québec, Québec Lambert and Web Mercator, with the centres of the regions of Montréal, Côte-Nord and Nord-du-Québec. From Montréal to Côte-Nord, the geodesic and the straight segment of the Lambert map are within 0.9 km; on the Mercator map the straight segment passes 13 km from the geodesic, shown in an inset. Toward Nord-du-Québec, almost due north, both segments follow the geodesic](../images/maps/geodesic-montreal-regions.svg)

<small>Data: Découpages administratifs (SDA), Ministère des Ressources naturelles et des Forêts (Government of Québec), via Données Québec, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Accessed 2026-12-25. Modified: generalised by the server and snapped to 500 m in Québec Lambert.</small>

From Montréal to Côte-Nord, the straight segment of Web Mercator, a line of constant heading, bows 13 km away from
the geodesic; that of Québec Lambert stays within 0.9 km.  The lengths measured on the maps differ much more than
the paths: 901 km on the Lambert map, 1,363 km on the Mercator map, for 904 km on the ground.  The query is on the
page [Geodesy](../super-sql/functions/geo_geodesy.md#common-uses).

## Areas

The area of a square of 0.1 degree at 46.8° N, on the ellipsoid and on two maps:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values st_makeenvelope(-71.3, 46.8, -71.2, 46.9)
  | values {ellipsoid_km2:round(st_area(this) / 1e4) / 100, lambert_km2:round(st_area(st_transform(this, 4326, 32198)) / 1e4) / 100,
            mercator_km2:round(st_area(st_transform(this, 4326, 3857)) / 1e4) / 100}"
```
```mdtest-output
{ellipsoid_km2:84.79,lambert_km2:84.51,mercator_km2:181.19}
```

On the ellipsoid, `st_area` (and the operator `geo_area`, for whole layers) sums the area under each edge taken as
a geodesic (Karney's method).  On a map the area is planar: Québec Lambert is 0.3 % short here, Web Mercator more
than twice too large, and more so to the north (the map of the previous page: Nord-du-Québec 3.2 times).

The rule: **measure in longitude and latitude, on the ellipsoid; project to draw, or to compute in a plane** (the
statistics operators take an EPSG code for that).

See also: [Geodesy](../super-sql/functions/geo_geodesy.md) (`geo_geodesic`, the edge areas),
[Measures](../super-sql/functions/st_measures.md) (`st_area`, `st_length`, `st_distance`),
[geo_area](../super-sql/operators/geo_area.md), [Sphere Distance](../super-sql/functions/st_closest.md),
[Azimuth and Projection](../super-sql/functions/st_azimuth.md); planar, geodesic and edge in the
[Glossary](../glossary.md#computation).

Next: [Geometries as ADM Values](adm-values.md).
