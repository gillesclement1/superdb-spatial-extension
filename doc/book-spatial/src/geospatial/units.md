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
are computed in the plane instead, in the units of the projection, except `geo_knn` and `geo_intersection_area`:
`geo_knn` (like `geo_dbscan` and `geo_voronoi`) refuses projected coordinates with an error, and so does
`geo_prepare_area`, which prepares the layers of `geo_intersection_area` (like the other operators that prepare a
layer, for `geo_locate`, `geo_relate` and `geo_validate`).

| Question | Use | Computed | Unit of the answer |
|---|---|---|---|
| How far apart are two points? | [st_distance](../super-sql/functions/st_measures.md#st_distance), [geo_geodesic](../super-sql/functions/geo_geodesy.md) | on the ellipsoid (Vincenty) | metres |
| The same, quickly, on a sphere | [st_distancesphere](../super-sql/functions/st_closest.md#st_distancesphere) | on a sphere | metres (0.2 % short between Québec City and Montréal) |
| How far is a point from a line or a polygon? | [st_distance](../super-sql/functions/st_measures.md#st_distance) | nearest point of the edges, each edge straight in longitude and latitude; geodesic to it; 0 inside | metres |
| The same, for every point of a layer against the polygons of another | [geo_point_distance](../super-sql/operators/geo_measures.md#geo_point_distance) | nearest point found in a local plane, geodesic to it; 0 inside | metres |
| Is a point within a distance? | [st_dwithin](../super-sql/functions/st_measures.md#st_dwithin) | as `st_distance` | the distance `d` is in metres |
| The nearest points | [geo_knn](../super-sql/operators/geo_knn.md) | geodesic; longitude and latitude only | metres |
| How long is a line, how long is an outline? | [st_length](../super-sql/functions/st_measures.md), [st_perimeter](../super-sql/functions/st_measures.md) (holes included) | on the ellipsoid | metres |
| How large is a polygon? | [st_area](../super-sql/functions/st_measures.md), [geo_area](../super-sql/operators/geo_area.md) for a layer | on the ellipsoid (Karney) | square metres (÷ 1e6 for km²) |
| How much of a polygon lies in another? | [geo_intersection_area](../super-sql/operators/geo_intersection_area.md) | on the ellipsoid; longitude and latitude only | square metres |
| In which direction? | [st_azimuth](../super-sql/functions/st_azimuth.md) | geodesic | radians, clockwise from north |
| The area within a distance of a shape | [geo_buffer](../super-sql/multi-step/geo_buffer.md) | built in Québec Lambert | the distance is in metres on the ground |
| Counts in hexagons | [geo_hex_bin](../super-sql/operators/geo_hex.md) | grid in Québec Lambert | the size is the area of a hexagon, in km² |
| A box around a shape, a box grown by a margin | [st_envelope, st_expand](../super-sql/functions/st_bbox.md) | in the plane of the coordinates | degrees |
| Move, rotate, snap to a grid | [st_translate, st_rotate, st_snaptogrid](../super-sql/functions/st_affine.md) | in the plane of the coordinates | degrees (angles in radians, counter-clockwise) |
| Simplify a boundary | [geo_simplify](../super-sql/operators/geo_simplify.md) | in the plane | the tolerance is in degrees, or in metres when the operator is told so |
| The planar operators of spatial statistics | [Spatial Statistics](../super-sql/statistiques/intro.md) | in the plane of a projection given by its EPSG code | metres; codes in degrees and Web Mercator (3857) are refused |

## When the Answer Can Mislead

**A degree is not a fixed distance.**  A margin, a tolerance or a move given in degrees covers more ground north
to south than east to west, and less and less east to west toward the north.  A box grown by 0.01 degree around a
point of Québec City:

```mdtest-command dir=lib
super -I geo-types.spq -I geo.spq -I geo-rel.spq -I st.spq -I st-extra.spq -s -c "
  values st_expand(st_point(-71.21, 46.81), 0.01)
  | values {width_m:round(st_distance(st_point(st_xmin(this), 46.81), st_point(st_xmax(this), 46.81))),
            height_m:round(st_distance(st_point(-71.21, st_ymin(this)), st_point(-71.21, st_ymax(this))))}"
```
```mdtest-output
{width_m:1527.,height_m:2223.}
```

The same 0.02 degree of width and of height: 1.5 km wide, 2.2 km tall.  For a margin in metres, use `st_dwithin`,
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
- **Two measures of "nearest" can differ slightly.**  `st_distance` and `geo_point_distance` find the nearest
  point of an edge by two methods (see their pages for the gap); `geo_voronoi` draws its cells by straight-line
  distance in Québec Lambert, where `geo_knn` measures on the ellipsoid.  Near the limit between two candidates,
  they can choose differently.
- **Two lines or two polygons have no scalar distance.**  `st_distance` takes a point against a point, a line or a
  polygon; two lines or two polygons give an error.

See also: [Measuring on a Curved Earth](measuring.md), [Measures](../super-sql/functions/st_measures.md),
[Geodesy](../super-sql/functions/geo_geodesy.md), the units in the [Glossary](../glossary.md#reference-systems-and-units).

Next: [Geometries as ADM Values](adm-values.md).
