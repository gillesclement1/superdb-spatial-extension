# Understanding Distances, Areas and Units

The previous pages explain why a measure depends on the shape of the Earth and on the system of the coordinates.
This page is the practical summary: for each question, which function to use, in which system it computes, in
which unit it answers, and when the answer can mislead.  The reference pages give the details.

## The Rule in Three Lines

- **On longitude and latitude**, distances and lengths are in metres and areas in square metres, measured on the
  WGS 84 ellipsoid.
- **On projected coordinates** (a coordinate beyond 360 in absolute value), the same functions measure in the plane,
  in the units of the projection: metres for Québec Lambert, MTM and UTM (see
  [Which System Is a Geometry In?](coordinates.md#which-system-is-a-geometry-in)).
- **Functions that work on the coordinates themselves** (boxes, moves, grids) take and return the units of the
  coordinates: degrees for longitude and latitude.

## Which Function, Which Unit

For data in longitude and latitude.  On projected coordinates, the rows that say "on the ellipsoid" or "geodesic"
are computed in the plane instead, in the units of the projection, except `spatial.knn` and `spatial.intersection_area`:
`spatial.knn` (like `spatial.dbscan` and `spatial.voronoi`) refuses projected coordinates with an error, and so does
`spatial.prepare_area`, which prepares the layers of `spatial.intersection_area` (like the other operators that prepare a
layer, for `spatial.locate`, `spatial.relate` and `spatial.validate`).

| Question | Use | Computed | Unit of the answer |
|---|---|---|---|
| How far apart are two points? | [spatial.distance](../super-sql/functions/st_measures.md#spatialdistance), [spatial.geodesic](../super-sql/functions/geo_geodesy.md) | on the ellipsoid (Vincenty) | metres |
| The same, quickly, on a sphere | [spatial.distancesphere](../super-sql/functions/st_closest.md#spatialdistancesphere) | on a sphere | metres (0.2 % short between Québec City and Montréal) |
| How far is a point from a line or a polygon? | [spatial.distance](../super-sql/functions/st_measures.md#spatialdistance) | nearest point of the edges, each edge straight in longitude and latitude; geodesic to it; 0 inside | metres |
| The same, for every point of a layer against the polygons of another | [spatial.point_distance](../super-sql/operators/geo_measures.md#geo_point_distance) | nearest point found in a local plane, geodesic to it; 0 inside | metres |
| Is a point within a distance? | [spatial.dwithin](../super-sql/functions/st_measures.md#spatialdwithin) | as `spatial.distance` | the distance `d` is in metres |
| The nearest points | [spatial.knn](../super-sql/operators/geo_knn.md) | geodesic; longitude and latitude only | metres |
| How long is a line, how long is an outline? | [spatial.length](../super-sql/functions/st_measures.md), [spatial.perimeter](../super-sql/functions/st_measures.md) (holes included) | on the ellipsoid | metres |
| How large is a polygon? | [spatial.area](../super-sql/functions/st_measures.md), [spatial.areas](../super-sql/operators/geo_area.md) for a layer | on the ellipsoid (Karney) | square metres (÷ 1e6 for km²) |
| How much of a polygon lies in another? | [spatial.intersection_area](../super-sql/operators/geo_intersection_area.md) | on the ellipsoid; longitude and latitude only | square metres |
| In which direction? | [spatial.azimuth](../super-sql/functions/st_azimuth.md) | geodesic | radians, clockwise from north |
| The area within a distance of a shape | [geo_buffer](../super-sql/multi-step/geo_buffer.md) | built in Québec Lambert | the distance is in metres on the ground |
| Counts in hexagons | [spatial.hex_bin](../super-sql/operators/geo_hex.md) | grid in Québec Lambert | the size is the area of a hexagon, in km² |
| A box around a shape, a box grown by a margin | [spatial.envelope, spatial.expand](../super-sql/functions/st_bbox.md) | in the plane of the coordinates | degrees |
| Move, rotate, snap to a grid | [spatial.translate, spatial.rotate, spatial.snaptogrid](../super-sql/functions/st_affine.md) | in the plane of the coordinates | degrees (angles in radians, counter-clockwise) |
| Simplify a boundary | [geo_simplify](../super-sql/operators/geo_simplify.md) | in the plane | the tolerance is in degrees, or in metres when the operator is told so |
| The planar operators of spatial statistics | [Spatial Statistics](../super-sql/statistiques/intro.md) | in the plane of a projection given by its EPSG code | metres; codes in degrees and Web Mercator (3857) are refused |

## When the Answer Can Mislead

**A degree is not a fixed distance.**  A margin, a tolerance or a move given in degrees covers more ground north
to south than east to west, and less and less east to west toward the north.  A box grown by 0.01 degree around a
point of Québec City:

```mdtest-command dir=lib
super -s -c "import spatial
  values spatial.expand(spatial.point(-71.21, 46.81), 0.01)
  | values {width_m:round(spatial.distance(spatial.point(spatial.xmin(this), 46.81), spatial.point(spatial.xmax(this), 46.81))),
            height_m:round(spatial.distance(spatial.point(-71.21, spatial.ymin(this)), spatial.point(-71.21, spatial.ymax(this))))}"
```
```mdtest-output
{width_m:1527.,height_m:2223.}
```

The same 0.02 degree of width and of height: 1.5 km wide, 2.2 km tall.  For a margin in metres, use `spatial.dwithin`,
or project first.

Other traps:
- **Web Mercator metres are not ground metres.**  A distance or an area measured on coordinates in EPSG:3857 is
  that of the map: at 46.8° N, an area comes out more than twice too large (see
  [Measuring on a Curved Earth](measuring.md#areas)).
- **A small local frame is read as degrees.**  Projected coordinates that all stay within 360 are measured as
  longitude and latitude, without an error (see
  [Which System Is a Geometry In?](coordinates.md#which-system-is-a-geometry-in)).
- **An invalid polygon gives a wrong area without an error** (see
  [What Makes a Polygon Valid](adm-values.md#what-makes-a-polygon-valid)).
- **Two measures of "nearest" can differ slightly.**  `spatial.distance` and `spatial.point_distance` find the nearest
  point of an edge by two methods (see their pages for the gap); `spatial.voronoi` draws its cells by straight-line
  distance in Québec Lambert, where `spatial.knn` measures on the ellipsoid.  Near the limit between two candidates,
  they can choose differently.
- **Two lines or two polygons have no scalar distance.**  `spatial.distance` takes a point against a point, a line or a
  polygon; two lines or two polygons give an error.

See also: [Measuring on a Curved Earth](measuring.md), [Measures](../super-sql/functions/st_measures.md),
[Geodesy](../super-sql/functions/geo_geodesy.md), the units in the [Glossary](../glossary.md#reference-systems-and-units).

Next: [Geometries as ADM Values](adm-values.md).
