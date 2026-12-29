# Measuring on a Curved Earth

**Planar or geodesic.**  A distance or an area can be computed in two ways:
- *planar*: the coordinates are taken as x and y on a flat plane, and the usual geometry of the plane applies;
- *geodesic*: the computation follows the curved surface of the ellipsoid (WGS 84, the previous page).

The extension chooses from the coordinates themselves: longitude and latitude are measured geodesically, in
metres; projected coordinates, such as the metres of Québec Lambert, are measured in the plane (the rule, and its
limit, are in the box [coordinate reference system](coordinates.md#which-system-is-a-geometry-in) of the
previous page).

The tests of position are another matter: whether a point is in a polygon, whether two polygons meet.  They are
planar even in longitude and latitude: an edge of a polygon is drawn straight between its two positions, as on the
first map of the previous page.

> [!NOTE]
> For readers who know PostGIS: the measures on longitude and latitude behave like its `geography` type, and the
> tests of position like its `geometry` type in SRID 4326.

## Distances

The distance from Québec City to Montréal, on the ellipsoid and on a sphere:

```mdtest-command dir=lib
super -s -c "import spatial
  values {ellipsoid_km:round(spatial.distance(spatial.point(-71.21, 46.81), spatial.point(-73.57, 45.50))) / 1000,
          sphere_km:round(spatial.distancesphere(spatial.point(-71.21, 46.81), spatial.point(-73.57, 45.50))) / 1000,
          geodesic_km:round(spatial.geodesic(-71.21, 46.81, -73.57, 45.50)) / 1000}"
```
```mdtest-output
{ellipsoid_km:233.299,sphere_km:232.926,geodesic_km:233.299}
```

`spatial.distance` and `spatial.geodesic` give the geodesic on the ellipsoid (Vincenty's formula); `spatial.distancesphere`
uses a sphere, simpler and 0.2 % short here.

From a point to a line or a polygon, `spatial.distance` runs to the nearest point of the edges, 0 inside a polygon.
Each edge is taken as the straight segment between its ends in longitude and latitude (the same edges as the tests
of position), and the distance to the nearest point is then measured on the ellipsoid.  An edge that followed the
geodesic instead would give a distance within 0.03 % on ordinary edges, up to 0.8 % on edges tens of kilometres long
in the north (see [spatial.distance](../super-sql/functions/st_measures.md#spatialdistance)).  Two lines or two polygons give
an error.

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
super -s -c "import spatial
  values spatial.makeenvelope(-71.3, 46.8, -71.2, 46.9)
  | values {ellipsoid_km2:round(spatial.area(this) / 1e4) / 100, lambert_km2:round(spatial.area(spatial.transform(this, 4326, 32198)) / 1e4) / 100,
            mercator_km2:round(spatial.area(spatial.transform(this, 4326, 3857)) / 1e4) / 100}"
```
```mdtest-output
{ellipsoid_km2:84.79,lambert_km2:84.51,mercator_km2:181.19}
```

On the ellipsoid, `spatial.area` (and the operator `spatial.areas`, for whole layers) sums the area under each edge taken as
a geodesic (Karney's method).  On a map the area is planar: Québec Lambert is 0.3 % short here, Web Mercator more
than twice too large, and more so to the north (the map of the previous page: Nord-du-Québec 3.2 times).

The rule: **measure in longitude and latitude, on the ellipsoid; project to draw, or to compute in a plane** (the
statistics operators take an EPSG code for that).

> [!IMPORTANT]
> **Key assumption: units.**  The unit of a result follows from the coordinates of its input: on longitude and
> latitude, **metres** and **square metres** on the ellipsoid; on projected coordinates, the **units of the
> projection**, in the plane (Web Mercator gives map metres, not ground metres); for the functions that work on
> the coordinates themselves (boxes, moves, grids), **degrees**.  Angles are in radians.  The next page gives the
> unit of each function.

See also: [Geodesy](../super-sql/functions/geo_geodesy.md) (`spatial.geodesic`, the edge areas),
[Measures](../super-sql/functions/st_measures.md) (`spatial.area`, `spatial.length`, `spatial.distance`),
[spatial.areas](../super-sql/operators/geo_area.md), [Sphere Distance](../super-sql/functions/st_closest.md),
[Azimuth and Projection](../super-sql/functions/st_azimuth.md); planar, geodesic and edge in the
[Glossary](../glossary.md#computation).

Next: [Understanding Distances, Areas and Units](units.md), the summary: which function, which system, which unit.
